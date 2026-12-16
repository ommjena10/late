package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.*;
import com.campus.hostel.dto.ImportDtos;
import com.campus.hostel.repository.*;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.events.ImportFileReadyEvent;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.io.*;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.time.Instant;
import java.util.*;
import java.util.regex.Pattern;

@Service
@RequiredArgsConstructor
public class ImportService {

    public static final String CSV_TEMPLATE =
            "name,registration_number,email,phone,hostel_id,floor,room_number,year,branch,section\n" +
            "Naina Gupta,24CS901,naina@college.edu,9876543201,Sunrise Hostel,3,305,1st / 2,CSE,A\n";

    private static final Pattern EMAIL_PATTERN = Pattern.compile("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$");
    private static final Pattern PHONE_PATTERN = Pattern.compile("^\\+?\\d{10,13}$");
    private static final int SYNC_ROW_THRESHOLD = 50;

    private static final Map<String, String> HEADER_ALIASES = Map.ofEntries(
            Map.entry("student_name", "name"),
            Map.entry("full_name", "name"),
            Map.entry("reg_no", "registration_number"),
            Map.entry("registration_no", "registration_number"),
            Map.entry("registration", "registration_number"),
            Map.entry("roll_no", "registration_number"),
            Map.entry("email_or_phone", "contact"),
            Map.entry("email_phone", "contact"),
            Map.entry("email_phone_number", "contact"),
            Map.entry("phone_number", "phone"),
            Map.entry("contact_number", "contact"),
            Map.entry("hostel_name", "hostel"),
            Map.entry("hostel_id", "hostel"),
            Map.entry("room_number", "room"),
            Map.entry("room_no", "room"),
            Map.entry("department", "branch"),
            Map.entry("branch_department", "branch"),
            Map.entry("year", "year_semester"),
            Map.entry("semester", "year_semester"),
            Map.entry("year_sem", "year_semester"),
            Map.entry("year_and_semester", "year_semester")
    );

    private final ImportJobRepository importJobRepository;
    private final ImportJobErrorRepository importJobErrorRepository;
    private final HostelRepository hostelRepository;
    private final UserRepository userRepository;
    private final StudentRepository studentRepository;
    private final HostelService hostelService;
    private final AccessControlService accessControlService;
    private final ImportBatchWorker importBatchWorker;
    private final ApplicationEventPublisher eventPublisher;

    record ParsedRow(
            int rowNumber,
            String rawLine,
            String name,
            String code,
            String email,
            String phone,
            String contact,
            Hostel hostel,
            String room,
            String branch,
            String yearSem,
            String section
    ) {}

    record RowError(int rowNumber, String message, String rawLine) {}

    record HeaderResolution(int headerLineNumber, Map<String, Integer> colIndex, RowError fatalError) {}

    record RowValidationResult(ParsedRow parsed, RowError error) {}

    @Transactional(readOnly = true)
    public ImportDtos.ImportPreviewResponse previewStudentsCsv(User actor, InputStream csvStream) {
        accessControlService.requirePermission(actor, AppPermissionType.UPLOAD_STUDENTS);
        Map<String, Hostel> hostelsByKey = loadHostelLookup();
        Set<String> seen = new HashSet<>();
        Map<String, Integer> consumedRoomCapacity = new HashMap<>();
        int totalRows = 0;
        int validCount = 0;
        List<ImportDtos.ImportIssueDto> issues = new ArrayList<>();

        try (BufferedReader reader = new BufferedReader(new InputStreamReader(csvStream, StandardCharsets.UTF_8))) {
            HeaderResolution header = readHeader(reader);
            if (header.fatalError() != null) {
                RowError e = header.fatalError();
                issues.add(new ImportDtos.ImportIssueDto(e.rowNumber(), e.message(), e.rawLine()));
                return new ImportDtos.ImportPreviewResponse(0, 0, issues.size(), issues);
            }
            int lineNum = header.headerLineNumber();
            String line;
            while ((line = reader.readLine()) != null) {
                lineNum++;
                List<String> cells = splitCsvLine(line);
                if (cells.stream().allMatch(String::isEmpty)) continue;
                totalRows++;
                RowValidationResult res = validateRow(
                        lineNum, line, cells, header.colIndex(), hostelsByKey,
                        seen, userRepository, studentRepository, hostelService, consumedRoomCapacity);
                if (res.error() != null) {
                    issues.add(new ImportDtos.ImportIssueDto(res.error().rowNumber(), res.error().message(), res.error().rawLine()));
                } else {
                    validCount++;
                }
            }
        } catch (IOException ex) {
            throw ApiException.badRequest("Could not read CSV file: " + ex.getMessage());
        }
        return new ImportDtos.ImportPreviewResponse(totalRows, validCount, issues.size(), issues);
    }

    @Transactional
    public ImportDtos.ImportJobDto createImportJob(User actor, String fileName, String idempotencyKey,
                                                   InputStream csvStream, boolean forceAsync) {
        accessControlService.requirePermission(actor, AppPermissionType.UPLOAD_STUDENTS);

        if (idempotencyKey != null && !idempotencyKey.isBlank()) {
            Optional<ImportJob> existing = importJobRepository.findByIdempotencyKey(idempotencyKey.trim());
            if (existing.isPresent()) {
                return toDto(existing.get());
            }
        }

        // Write raw upload to disk in a single streaming pass so large CSVs never sit in heap
        Path tempFile;
        int dataRows = 0;
        try {
            tempFile = Files.createTempFile("hms-import-", ".csv");
            try (BufferedReader reader = new BufferedReader(new InputStreamReader(csvStream, StandardCharsets.UTF_8));
                 BufferedWriter writer = Files.newBufferedWriter(tempFile, StandardCharsets.UTF_8)) {
                boolean sawHeader = false;
                String line;
                while ((line = reader.readLine()) != null) {
                    writer.write(line);
                    writer.newLine();
                    if (!line.trim().isEmpty()) {
                        if (!sawHeader) {
                            sawHeader = true;
                        } else {
                            dataRows++;
                        }
                    }
                }
            }
        } catch (IOException ex) {
            throw ApiException.badRequest("Could not store uploaded CSV stream: " + ex.getMessage());
        }

        ImportJob job = importJobRepository.save(ImportJob.builder()
                .jobType(ImportJobType.STUDENTS)
                .uploadedBy(actor)
                .fileName(fileName != null && !fileName.isBlank() ? fileName.trim() : "students.csv")
                .status(ImportJobStatus.PROCESSING)
                .totalRows(dataRows)
                .processedRows(0)
                .successCount(0)
                .failureCount(0)
                .idempotencyKey(idempotencyKey != null && !idempotencyKey.isBlank() ? idempotencyKey.trim() : null)
                .createdAt(Instant.now())
                .build());

        if (forceAsync || dataRows > SYNC_ROW_THRESHOLD) {
            eventPublisher.publishEvent(new ImportFileReadyEvent(job.getId(), actor.getId(), tempFile.toString()));
            return toDto(job);
        }

        importBatchWorker.processStreaming(job.getId(), actor.getId(), tempFile);
        return toDto(importJobRepository.findById(job.getId()).orElse(job));
    }

    @Transactional(readOnly = true)
    public ImportDtos.ImportJobDto getJob(User actor, UUID jobId) {
        accessControlService.requirePermission(actor, AppPermissionType.UPLOAD_STUDENTS);
        ImportJob job = importJobRepository.findById(jobId)
                .orElseThrow(() -> ApiException.notFound("Import job not found"));
        return toDto(job);
    }

    @Transactional(readOnly = true)
    public PagedResponse<ImportDtos.ImportJobDto> listJobs(User actor, Pageable pageable) {
        accessControlService.requirePermission(actor, AppPermissionType.UPLOAD_STUDENTS);
        Page<ImportJob> page = importJobRepository.findAllByOrderByCreatedAtDesc(pageable);
        return PagedResponse.from(page, this::toDto);
    }

    @Transactional(readOnly = true)
    public String exportFailedRowsCsv(User actor, UUID jobId) {
        accessControlService.requirePermission(actor, AppPermissionType.UPLOAD_STUDENTS);
        List<ImportJobError> errors = importJobErrorRepository.findByImportJobIdOrderByRowNumberAsc(jobId);
        StringBuilder sb = new StringBuilder("RowNumber,ErrorMessage,RawPayload\n");
        for (ImportJobError err : errors) {
            sb.append(err.getRowNumber()).append(',')
              .append('"').append(err.getErrorMessage().replace("\"", "\"\"")).append('"').append(',')
              .append('"').append((err.getRawPayload() != null ? err.getRawPayload() : "").replace("\"", "\"\"")).append('"')
              .append('\n');
        }
        return sb.toString();
    }

    @Transactional
    public ImportDtos.ImportJobDto retryJob(User actor, UUID jobId) {
        accessControlService.requirePermission(actor, AppPermissionType.UPLOAD_STUDENTS);
        ImportJob job = importJobRepository.findById(jobId)
                .orElseThrow(() -> ApiException.notFound("Import job not found"));
        return toDto(job);
    }

    private Map<String, Hostel> loadHostelLookup() {
        Map<String, Hostel> hostelsByKey = new HashMap<>();
        for (Hostel h : hostelRepository.findAll()) {
            hostelsByKey.put(h.getName().toLowerCase(), h);
            hostelsByKey.put(h.getHostelCode().toLowerCase(), h);
            hostelsByKey.put(String.valueOf(h.getId()), h);
        }
        return hostelsByKey;
    }

    static HeaderResolution readHeader(BufferedReader reader) throws IOException {
        String headerLine = null;
        int lineNum = 0;
        String line;
        while ((line = reader.readLine()) != null) {
            lineNum++;
            if (!line.trim().isEmpty()) {
                headerLine = line;
                break;
            }
        }
        if (headerLine == null) {
            return new HeaderResolution(lineNum, Map.of(), new RowError(1, "The file is empty", ""));
        }

        List<String> headerCells = splitCsvLine(headerLine);
        Map<String, Integer> colIndex = new HashMap<>();
        for (int i = 0; i < headerCells.size(); i++) {
            String canonical = canonicalHeader(headerCells.get(i));
            if (!canonical.isEmpty()) colIndex.put(canonical, i);
        }

        List<String> missing = new ArrayList<>();
        if (!colIndex.containsKey("name")) missing.add("name");
        if (!colIndex.containsKey("registration_number")) missing.add("registration_number");
        if (!colIndex.containsKey("hostel")) missing.add("hostel");
        if (!colIndex.containsKey("room")) missing.add("room");
        if (!colIndex.containsKey("contact") && !colIndex.containsKey("email") && !colIndex.containsKey("phone")) {
            missing.add("contact/email/phone");
        }
        if (!missing.isEmpty()) {
            return new HeaderResolution(lineNum, colIndex,
                    new RowError(lineNum, "Missing column(s): " + String.join(", ", missing), headerLine));
        }
        return new HeaderResolution(lineNum, colIndex, null);
    }

    static RowValidationResult validateRow(
            int lineNum,
            String rawLine,
            List<String> cells,
            Map<String, Integer> colIndex,
            Map<String, Hostel> hostelsByKey,
            Set<String> seenInFile,
            UserRepository userRepository,
            StudentRepository studentRepository,
            HostelService hostelService,
            Map<String, Integer> consumedRoomCapacity) {

        String name = readCell(cells, colIndex, "name");
        String code = readCell(cells, colIndex, "registration_number").toUpperCase();
        String email = readCell(cells, colIndex, "email");
        String phone = readCell(cells, colIndex, "phone");
        String contact = readCell(cells, colIndex, "contact");
        if (contact.isEmpty()) {
            contact = !email.isEmpty() ? email : phone;
        } else {
            if (email.isEmpty() && EMAIL_PATTERN.matcher(contact).matches()) email = contact;
            if (phone.isEmpty() && PHONE_PATTERN.matcher(contact.replace(" ", "")).matches()) phone = contact;
        }

        String hostelKey = readCell(cells, colIndex, "hostel");
        String room = readCell(cells, colIndex, "room");
        String branch = readCell(cells, colIndex, "branch");
        String yearSem = readCell(cells, colIndex, "year_semester");
        String section = readCell(cells, colIndex, "section");

        List<String> problems = new ArrayList<>();
        if (name.length() < 3) problems.add("name is missing");
        if (code.isEmpty()) {
            problems.add("registration number is missing");
        } else if (!seenInFile.add(code)) {
            problems.add("duplicate registration number in file");
        } else if (userRepository.existsByCodeIgnoreCase(code) || studentRepository.existsByRegistrationNumberIgnoreCase(code)) {
            problems.add("registration number already exists");
        }

        Hostel hostel = hostelsByKey.get(hostelKey.toLowerCase());
        if (hostel == null) {
            problems.add(hostelKey.isEmpty() ? "hostel is missing" : "unknown hostel \"" + hostelKey + "\"");
        }
        if (room.isEmpty()) {
            problems.add("room number is missing");
        } else if (hostel != null) {
            String capKey = hostel.getId() + "|" + room.toUpperCase();
            int usedInBatch = consumedRoomCapacity.getOrDefault(capKey, 0);
            int remaining = hostelService.remainingCapacityForRoom(hostel, room) - usedInBatch;
            if (remaining <= 0) {
                problems.add("Room " + room + " in " + hostel.getName() + " is at full capacity");
            }
        }
        if (!isValidContact(contact)) problems.add("email or phone is invalid");

        if (!problems.isEmpty()) {
            return new RowValidationResult(null, new RowError(lineNum, String.join("; ", problems), rawLine));
        }

        String capKey = hostel.getId() + "|" + room.toUpperCase();
        consumedRoomCapacity.merge(capKey, 1, Integer::sum);

        return new RowValidationResult(
                new ParsedRow(
                        lineNum, rawLine, name, code,
                        email.isEmpty() ? null : email,
                        phone.isEmpty() ? null : phone,
                        contact, hostel, room, branch, yearSem, section),
                null
        );
    }

    private static String canonicalHeader(String raw) {
        String key = raw.trim().toLowerCase()
                .replaceAll("[^a-z0-9]+", "_")
                .replaceAll("^_+|_+$", "");
        return HEADER_ALIASES.getOrDefault(key, key);
    }

    private static String readCell(List<String> cells, Map<String, Integer> colIndex, String key) {
        Integer idx = colIndex.get(key);
        if (idx == null || idx >= cells.size()) return "";
        return cells.get(idx).trim();
    }

    private static boolean isValidContact(String value) {
        String v = value.trim();
        return EMAIL_PATTERN.matcher(v).matches() || PHONE_PATTERN.matcher(v.replace(" ", "")).matches();
    }

    public static List<String> splitCsvLine(String line) {
        List<String> cells = new ArrayList<>();
        StringBuilder sb = new StringBuilder();
        boolean inQuotes = false;
        for (int i = 0; i < line.length(); i++) {
            char ch = line.charAt(i);
            if (inQuotes) {
                if (ch == '"') {
                    if (i + 1 < line.length() && line.charAt(i + 1) == '"') {
                        sb.append('"');
                        i++;
                    } else {
                        inQuotes = false;
                    }
                } else {
                    sb.append(ch);
                }
            } else if (ch == '"') {
                inQuotes = true;
            } else if (ch == ',') {
                cells.add(sb.toString().trim());
                sb.setLength(0);
            } else {
                sb.append(ch);
            }
        }
        cells.add(sb.toString().trim());
        return cells;
    }

    private ImportDtos.ImportJobDto toDto(ImportJob j) {
        double progress = j.getTotalRows() == 0 ? 1.0 : (double) j.getProcessedRows() / j.getTotalRows();
        List<ImportDtos.ImportIssueDto> issues = importJobErrorRepository.findByImportJobIdOrderByRowNumberAsc(j.getId())
                .stream()
                .limit(200)
                .map(e -> new ImportDtos.ImportIssueDto(e.getRowNumber(), e.getErrorMessage(), e.getRawPayload()))
                .toList();
        return new ImportDtos.ImportJobDto(
                j.getId(), j.getJobType(), j.getFileName(), j.getStatus(),
                j.getTotalRows(), j.getProcessedRows(), j.getSuccessCount(), j.getFailureCount(),
                progress, j.getCreatedAt(), j.getCompletedAt(), issues
        );
    }
}
