package com.campus.hostel.service;

import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.*;
import com.campus.hostel.repository.*;
import com.campus.hostel.service.events.ImportFileReadyEvent;
import jakarta.persistence.EntityManager;
import jakarta.persistence.PersistenceContext;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Async;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.PlatformTransactionManager;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;
import org.springframework.transaction.support.TransactionTemplate;

import java.io.BufferedReader;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.*;

/**
 * Streams uploaded CSV files line-by-line in 500-row chunks so bulk imports
 * remain memory-safe even on large files (10k+ students).
 */
@Component
@RequiredArgsConstructor
@Slf4j
public class ImportBatchWorker {

    static final int BATCH_SIZE = 500;

    private final ImportJobRepository importJobRepository;
    private final ImportJobErrorRepository importJobErrorRepository;
    private final HostelRepository hostelRepository;
    private final UserRepository userRepository;
    private final RoleRepository roleRepository;
    private final UserRoleRepository userRoleRepository;
    private final StudentRepository studentRepository;
    private final PasswordEncoder passwordEncoder;
    private final BarcodeService barcodeService;
    private final HostelService hostelService;
    private final NotificationService notificationService;
    private final AuditService auditService;
    private final PlatformTransactionManager transactionManager;

    @PersistenceContext
    private EntityManager entityManager;

    @Async("taskExecutor")
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onImportFileReady(ImportFileReadyEvent event) {
        processStreaming(event.jobId(), event.actorId(), Path.of(event.tempFilePath()));
    }

    public void processStreaming(UUID jobId, UUID actorId, Path tempFile) {
        TransactionTemplate tx = new TransactionTemplate(transactionManager);
        try {
            Map<String, Hostel> hostelsByKey = new HashMap<>();
            for (Hostel h : hostelRepository.findAll()) {
                hostelsByKey.put(h.getName().toLowerCase(), h);
                hostelsByKey.put(h.getHostelCode().toLowerCase(), h);
                hostelsByKey.put(String.valueOf(h.getId()), h);
            }

            RoleEntity studentRole = roleRepository.findByName(RoleName.STUDENT).orElse(null);
            Set<String> seenCodesInFile = new HashSet<>();
            Map<String, Integer> consumedRoomCapacity = new HashMap<>();

            int[] counters = {0, 0, 0}; // processed, success, failed
            List<ImportService.ParsedRow> validChunk = new ArrayList<>(BATCH_SIZE);
            List<ImportService.RowError> errorChunk = new ArrayList<>();

            tx.executeWithoutResult(status -> {
                importJobRepository.findById(jobId).ifPresent(j -> {
                    j.setStatus(ImportJobStatus.PROCESSING);
                    importJobRepository.save(j);
                });
            });

            try (BufferedReader reader = Files.newBufferedReader(tempFile, StandardCharsets.UTF_8)) {
                ImportService.HeaderResolution header = ImportService.readHeader(reader);
                if (header.fatalError() != null) {
                    errorChunk.add(header.fatalError());
                    counters[0] = Math.max(1, counters[0]);
                    counters[2]++;
                    flushChunk(tx, jobId, actorId, studentRole, validChunk, errorChunk, counters, true);
                    return;
                }

                int lineNum = header.headerLineNumber();
                String line;
                while ((line = reader.readLine()) != null) {
                    lineNum++;
                    List<String> cells = ImportService.splitCsvLine(line);
                    if (cells.stream().allMatch(String::isEmpty)) continue;

                    ImportService.RowValidationResult res = ImportService.validateRow(
                            lineNum, line, cells, header.colIndex(), hostelsByKey,
                            seenCodesInFile, userRepository, studentRepository,
                            hostelService, consumedRoomCapacity);

                    if (res.error() != null) {
                        errorChunk.add(res.error());
                        counters[2]++;
                    } else if (res.parsed() != null) {
                        validChunk.add(res.parsed());
                    }
                    counters[0]++;

                    if (validChunk.size() + errorChunk.size() >= BATCH_SIZE) {
                        flushChunk(tx, jobId, actorId, studentRole, validChunk, errorChunk, counters, false);
                    }
                }
            }

            flushChunk(tx, jobId, actorId, studentRole, validChunk, errorChunk, counters, true);
            finalizeJob(tx, jobId, actorId, counters);
        } catch (Exception ex) {
            log.error("CSV streaming import failed for job={}", jobId, ex);
            tx.executeWithoutResult(status -> importJobRepository.findById(jobId).ifPresent(j -> {
                j.setStatus(ImportJobStatus.FAILED);
                j.setCompletedAt(Instant.now());
                importJobRepository.save(j);
            }));
        } finally {
            try {
                Files.deleteIfExists(tempFile);
            } catch (IOException ignored) {
                // Best-effort cleanup of temp file.
            }
        }
    }

    private void flushChunk(TransactionTemplate tx,
                            UUID jobId,
                            UUID actorId,
                            RoleEntity studentRole,
                            List<ImportService.ParsedRow> validChunk,
                            List<ImportService.RowError> errorChunk,
                            int[] counters,
                            boolean updateCountsOnly) {
        if (validChunk.isEmpty() && errorChunk.isEmpty() && !updateCountsOnly) return;

        List<ImportService.ParsedRow> rowsToInsert = new ArrayList<>(validChunk);
        List<ImportService.RowError> errorsToSave = new ArrayList<>(errorChunk);
        validChunk.clear();
        errorChunk.clear();

        tx.executeWithoutResult(status -> {
            ImportJob job = importJobRepository.findById(jobId).orElse(null);
            User actor = userRepository.findById(actorId).orElse(null);
            if (job == null || actor == null) return;

            for (ImportService.RowError err : errorsToSave) {
                importJobErrorRepository.save(ImportJobError.builder()
                        .importJob(job)
                        .rowNumber(err.rowNumber())
                        .rawPayload(err.rawLine())
                        .errorMessage(err.message())
                        .build());
            }

            for (ImportService.ParsedRow row : rowsToInsert) {
                if (userRepository.existsByCodeIgnoreCase(row.code())
                        || studentRepository.existsByRegistrationNumberIgnoreCase(row.code())) {
                    counters[2]++;
                    importJobErrorRepository.save(ImportJobError.builder()
                            .importJob(job)
                            .rowNumber(row.rowNumber())
                            .rawPayload(row.rawLine())
                            .errorMessage("Registration " + row.code() + " already exists")
                            .build());
                    continue;
                }

                User user = userRepository.save(User.builder()
                        .code(row.code())
                        .name(row.name())
                        .email(row.email())
                        .phone(row.phone())
                        .contact(row.contact())
                        .passwordHash(passwordEncoder.encode("Password@123"))
                        .primaryRole(RoleName.STUDENT)
                        .primaryHostel(row.hostel())
                        .requestedRoomNo(row.room())
                        .requestedBranch(row.branch())
                        .requestedYearSem(row.yearSem())
                        .approvalStatus(ApprovalStatus.APPROVED)
                        .approvedById(actor.getId())
                        .approvedAt(Instant.now())
                        .active(true)
                        .build());
                if (studentRole != null) {
                    userRoleRepository.save(UserRole.builder().user(user).role(studentRole).build());
                }
                Student student = studentRepository.save(Student.builder()
                        .user(user)
                        .registrationNumber(row.code())
                        .name(row.name())
                        .email(row.email())
                        .phone(row.phone())
                        .residenceType(ResidenceType.HOSTELLER)
                        .hostel(row.hostel())
                        .roomNumber(row.room())
                        .blockLabel(row.hostel().getBlockLabel())
                        .department(row.branch())
                        .yearSemester(row.yearSem())
                        .section(row.section())
                        .movementStatus(MovementStatus.INSIDE_HOSTEL)
                        .active(true)
                        .build());
                hostelService.allocateRoomStrict(student, row.hostel(), row.room(), actor);
                barcodeService.getOrIssueActiveToken(student);
                counters[1]++;
            }

            job.setProcessedRows(counters[0]);
            job.setSuccessCount(counters[1]);
            job.setFailureCount(counters[2]);
            importJobRepository.save(job);
            entityManager.flush();
            entityManager.clear();
        });
    }

    private void finalizeJob(TransactionTemplate tx, UUID jobId, UUID actorId, int[] counters) {
        tx.executeWithoutResult(status -> {
            ImportJob job = importJobRepository.findById(jobId).orElse(null);
            User actor = userRepository.findById(actorId).orElse(null);
            if (job == null) return;

            job.setProcessedRows(counters[0]);
            job.setSuccessCount(counters[1]);
            job.setFailureCount(counters[2]);
            job.setStatus(counters[2] > 0 ? ImportJobStatus.COMPLETED_WITH_ERRORS : ImportJobStatus.COMPLETED);
            job.setCompletedAt(Instant.now());
            importJobRepository.save(job);

            if (actor != null) {
                notificationService.sendAsync(
                        actor,
                        "user:" + actor.getId(),
                        null,
                        "CSV import completed",
                        "Imported " + counters[1] + " student(s) from " + job.getFileName() + " (" + counters[2] + " failed).",
                        counters[2] > 0 ? NotificationKind.ALERT : NotificationKind.INFO
                );
                auditService.log(actor, "Bulk imported " + counters[1] + " student(s); " + counters[2] + " failed",
                        "ImportJob", job.getId().toString(), null, null, job.getStatus().name(), null);
            }
        });
    }
}
