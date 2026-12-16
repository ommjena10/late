package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.common.CursorCodec;
import com.campus.hostel.common.CursorPageResponse;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.config.AppProperties;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.*;
import com.campus.hostel.dto.GateDtos;
import com.campus.hostel.repository.*;
import com.campus.hostel.security.AccessControlService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.*;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import java.util.concurrent.ConcurrentHashMap;

@Service
@RequiredArgsConstructor
public class GateService {

    private final ConcurrentHashMap<String, Instant> rapidScanLockMap = new ConcurrentHashMap<>();

    private final GateEventRepository gateEventRepository;
    private final StudentRepository studentRepository;
    private final PermissionRequestRepository permissionRepository;
    private final LateEntryRequestRepository lateEntryRepository;
    private final WardenAssignmentRepository wardenAssignmentRepository;
    private final BarcodeService barcodeService;
    private final SettingsService settingsService;
    private final AccessControlService accessControlService;
    private final NotificationService notificationService;
    private final AuditService auditService;
    private final AppProperties appProperties;

    @Transactional
    public GateDtos.GateEventDto scan(User guard, GateDtos.GateScanRequest req) {
        if (guard.getPrimaryRole() != RoleName.GATE_GUARD && guard.getPrimaryRole() != RoleName.SUPER_ADMIN) {
            throw ApiException.forbidden("Only Gate Guards can record gate scans");
        }

        if (req.idempotencyKey() != null && !req.idempotencyKey().isBlank()) {
            Optional<GateEvent> existing = gateEventRepository.findByIdempotencyKey(req.idempotencyKey().trim());
            if (existing.isPresent()) {
                return toEventDto(existing.get());
            }
        }

        Student resolved = resolveStudent(req);
        // Pessimistic lock on student to serialize concurrent gate scans for the same student
        Student student = studentRepository.findByIdForUpdate(resolved.getId())
                .orElseThrow(() -> ApiException.notFound("Student not found"));

        Hostel hostel = student.getHostel();
        if (hostel == null) {
            throw ApiException.badRequest("Student is not assigned to a hostel");
        }
        if (guard.getPrimaryRole() == RoleName.GATE_GUARD
                && guard.getPrimaryHostel() != null
                && !guard.getPrimaryHostel().getId().equals(hostel.getId())) {
            throw ApiException.forbidden("Student belongs to " + hostel.getName() + ", not your assigned gate");
        }
        if (req.gateHostelId() != null && !req.gateHostelId().equals(hostel.getId())) {
            throw ApiException.forbidden("Student belongs to " + hostel.getName() + ", not gate hostel " + req.gateHostelId());
        }

        Instant now = Instant.now();
        boolean rapidBurstDuplicate = false;
        String lockKey = student.getId().toString();
        Instant prevBurst = rapidScanLockMap.get(lockKey);
        int burstSeconds = Math.max(1, appProperties.getGate().getRapidBurstSeconds());
        if (prevBurst != null && Duration.between(prevBurst, now).toSeconds() < burstSeconds) {
            rapidBurstDuplicate = true;
        }
        rapidScanLockMap.put(lockKey, now);

        ZoneId zone = ZoneId.of(hostel.getTimezone() != null ? hostel.getTimezone() : "Asia/Kolkata");
        LocalDate today = LocalDate.ofInstant(now, zone);
        LocalTime localNow = LocalTime.ofInstant(now, zone);

        // Determine last valid event for inside/outside inference
        Optional<GateEvent> lastValidOpt = gateEventRepository.findFirstByStudentIdAndDecisionInOrderByScannedAtDesc(
                student.getId(), List.of(GateDecision.ALLOWED, GateDecision.WARNING));
        boolean currentlyOutside = lastValidOpt.map(e -> e.getAction() == GateAction.EXIT)
                .orElse(student.getMovementStatus() == MovementStatus.OUTSIDE_HOSTEL);

        GateAction action = req.action();
        boolean isCorrection = false;
        if (action == null) {
            action = currentlyOutside ? GateAction.ENTRY : GateAction.EXIT;
        } else {
            GateAction inferred = currentlyOutside ? GateAction.ENTRY : GateAction.EXIT;
            if (action != inferred && req.correctionReason() != null && !req.correctionReason().isBlank()) {
                isCorrection = true;
            }
        }

        Optional<GateEvent> veryLastScan = gateEventRepository.findFirstByStudentIdOrderByScannedAtDesc(student.getId());
        String blockReason = null;
        EntryStatus entryStatus = EntryStatus.NORMAL;
        GateDecision decision = GateDecision.ALLOWED;
        PermissionRequest matchedPerm = null;
        LateEntryRequest matchedLate = null;

        if (!student.isActive() || (student.getUser() != null && !student.getUser().isActive())) {
            blockReason = "Student account is inactive";
            entryStatus = EntryStatus.BLOCKED;
            decision = GateDecision.BLOCKED;
        } else if (student.getResidenceType() == ResidenceType.DAY_SCHOLAR) {
            blockReason = "Day scholar cannot enter hostel premises";
            entryStatus = EntryStatus.REJECTED_DAY_SCHOLAR;
            decision = GateDecision.BLOCKED;
        } else if (rapidBurstDuplicate || (veryLastScan.isPresent()
                && Duration.between(veryLastScan.get().getScannedAt(), now).toMinutes() < appProperties.getGate().getDuplicateCooldownMinutes())) {
            blockReason = "Duplicate scan ignored";
            entryStatus = EntryStatus.BLOCKED;
            decision = GateDecision.BLOCKED;
        } else if (!isCorrection && action == GateAction.ENTRY && !currentlyOutside) {
            blockReason = "Already inside the hostel";
            entryStatus = EntryStatus.BLOCKED;
            decision = GateDecision.BLOCKED;
        } else if (!isCorrection && action == GateAction.EXIT && currentlyOutside) {
            blockReason = "Already outside the hostel";
            entryStatus = EntryStatus.BLOCKED;
            decision = GateDecision.BLOCKED;
        } else if (action == GateAction.EXIT) {
            List<PermissionRequest> perms = permissionRepository.findActiveApprovedForDate(student.getId(), today);
            if (perms.isEmpty()) {
                blockReason = "No approved outing pass for today";
                entryStatus = EntryStatus.BLOCKED;
                decision = GateDecision.BLOCKED;
            } else {
                matchedPerm = perms.get(0);
                decision = GateDecision.ALLOWED;
            }
        } else {
            // ENTRY
            boolean afterCurfew = isAfterCurfew(localNow, hostel);
            if (afterCurfew) {
                List<LateEntryRequest> approvedLate = lateEntryRepository.findApprovedForStudentOnDate(student.getId(), today);
                if (approvedLate.isEmpty()) {
                    blockReason = "After curfew and no approved late entry today";
                    entryStatus = EntryStatus.UNAPPROVED_LATE;
                    decision = GateDecision.BLOCKED;
                } else {
                    matchedLate = approvedLate.get(0);
                    entryStatus = EntryStatus.APPROVED_LATE;
                    decision = GateDecision.WARNING; // Orange special permission highlight
                }
            }
        }

        GateEvent saved = gateEventRepository.save(GateEvent.builder()
                .student(student)
                .hostel(hostel)
                .guardUser(guard)
                .guardName(guard.getName())
                .action(action)
                .decision(decision)
                .entryStatus(entryStatus)
                .reason(blockReason != null ? blockReason : (entryStatus == EntryStatus.APPROVED_LATE ? "Approved late entry" : null))
                .manualCorrection(isCorrection)
                .correctionReason(isCorrection ? req.correctionReason().trim() : null)
                .permission(matchedPerm)
                .lateEntryRequest(matchedLate)
                .idempotencyKey(req.idempotencyKey() != null && !req.idempotencyKey().isBlank() ? req.idempotencyKey().trim() : null)
                .scannedAt(now)
                .build());

        // Update student movement status & late-entry lifecycle
        if (decision != GateDecision.BLOCKED) {
            if (action == GateAction.EXIT) {
                student.setMovementStatus(matchedPerm != null && matchedPerm.getRequestType() == PermissionType.LEAVE
                        ? MovementStatus.ON_APPROVED_LEAVE
                        : MovementStatus.OUTSIDE_HOSTEL);
            } else {
                student.setMovementStatus(MovementStatus.INSIDE_HOSTEL);
                if (matchedLate != null && matchedLate.getStatus() == RequestStatus.APPROVED) {
                    matchedLate.setStatus(RequestStatus.COMPLETED);
                    lateEntryRepository.save(matchedLate);
                }
            }
            student.setUpdatedAt(now);
            studentRepository.save(student);
        } else if (entryStatus == EntryStatus.UNAPPROVED_LATE || entryStatus == EntryStatus.REJECTED_DAY_SCHOLAR) {
            String alertTitle = entryStatus == EntryStatus.REJECTED_DAY_SCHOLAR
                    ? "Rejected Day Scholar Gate Attempt"
                    : "Unapproved Late Entry Attempt";
            String alertBody = student.getName() + " (" + student.getRegistrationNumber() + "): " + blockReason;
            notificationService.sendAsync(null, "office:" + hostel.getName(), hostel, alertTitle, alertBody, NotificationKind.ALERT);
            wardenAssignmentRepository.findPrimaryActiveByHostelId(hostel.getId()).ifPresent(wa ->
                    notificationService.sendAsync(wa.getUser(), "user:" + wa.getUser().getId(), hostel, alertTitle, alertBody, NotificationKind.ALERT));
        }

        String verb = action == GateAction.ENTRY ? "Entry" : "Exit";
        auditService.log(guard,
                verb + " " + (decision == GateDecision.BLOCKED ? "blocked (" + blockReason + ")" : "allowed") + ": " + student.getName(),
                "GateEvent", saved.getId().toString(),
                isCorrection ? req.correctionReason() : blockReason,
                null, decision.name(), hostel.getId());

        return toEventDto(saved);
    }

    private record EventFilterScope(boolean allHostels, List<Long> hostelIds, UUID studentId) {}

    private EventFilterScope resolveEventFilter(User actor, Long hostelId) {
        if (actor.getPrimaryRole() == RoleName.STUDENT) {
            Student me = studentRepository.findByUserIdWithHostel(actor.getId())
                    .orElseThrow(() -> ApiException.notFound("Student profile not found"));
            return new EventFilterScope(true, List.of(-1L), me.getId());
        }
        AccessControlService.HostelScope scope = accessControlService.resolveHostelScope(actor, hostelId, CrossHostelScope.GATE_LOGS);
        return new EventFilterScope(scope.allHostels(), scope.hostelIds(), null);
    }

    @Transactional(readOnly = true)
    public PagedResponse<GateDtos.GateEventDto> listEvents(
            User actor, Long hostelId, GateDecision decision, GateAction action, String q, Pageable pageable) {
        EventFilterScope scope = resolveEventFilter(actor, hostelId);
        String cleanQ = q == null ? "" : q.trim();
        Page<GateEvent> page = gateEventRepository.searchEvents(
                scope.allHostels(), scope.hostelIds(), scope.studentId(), decision, action, cleanQ, pageable);
        return PagedResponse.from(page, GateService::toEventDto);
    }

    @Transactional(readOnly = true)
    public CursorPageResponse<GateDtos.GateEventDto> listEventsCursor(
            User actor, Long hostelId, GateDecision decision, GateAction action, String q, String cursor, int size) {
        EventFilterScope scope = resolveEventFilter(actor, hostelId);
        String cleanQ = q == null ? "" : q.trim();
        int safeSize = Math.min(Math.max(size, 1), 200);
        CursorCodec.InstantUuidCursor decoded = CursorCodec.decodeInstantUuid(cursor);
        boolean hasCursor = decoded != null;
        Instant cursorTs = hasCursor ? decoded.timestamp() : Instant.EPOCH;
        UUID cursorId = hasCursor ? decoded.id() : new UUID(0L, 0L);

        List<GateEvent> rows = gateEventRepository.findCursorEvents(
                scope.allHostels(), scope.hostelIds(), scope.studentId(),
                decision, action, cleanQ, hasCursor, cursorTs, cursorId,
                PageRequest.of(0, safeSize + 1));

        boolean hasNext = rows.size() > safeSize;
        List<GateEvent> slice = hasNext ? rows.subList(0, safeSize) : rows;
        String nextCursor = hasNext && !slice.isEmpty()
                ? CursorCodec.encode(slice.get(slice.size() - 1).getScannedAt(), slice.get(slice.size() - 1).getId())
                : null;
        return new CursorPageResponse<>(slice.stream().map(GateService::toEventDto).toList(), nextCursor, hasNext);
    }

    private Student resolveStudent(GateDtos.GateScanRequest req) {
        if (req.barcodeToken() != null && !req.barcodeToken().isBlank()) {
            Optional<Student> byOpaque = barcodeService.verifyOpaqueToken(req.barcodeToken());
            if (byOpaque.isPresent()) {
                return byOpaque.get();
            }
            // Fallback lookup by registration code if guard scanned a plain student ID barcode
            return studentRepository.findByRegistrationNumberIgnoreCase(req.barcodeToken().trim())
                    .orElseThrow(() -> ApiException.notFound("Unknown barcode token"));
        }
        if (req.studentId() != null) {
            return studentRepository.findById(req.studentId())
                    .orElseThrow(() -> ApiException.notFound("Student not found"));
        }
        if (req.studentCode() != null && !req.studentCode().isBlank()) {
            return studentRepository.findByRegistrationNumberIgnoreCase(req.studentCode().trim())
                    .orElseThrow(() -> ApiException.notFound("Unknown student registration number"));
        }
        throw ApiException.badRequest("Provide barcodeToken, studentCode, or studentId");
    }

    private boolean isAfterCurfew(LocalTime localNow, Hostel hostel) {
        SystemSettings settings = settingsService.getSettings();
        LocalTime curfew = LocalTime.of(settings.getCurfewHour(), settings.getCurfewMinute())
                .plusMinutes(settings.getGraceMinutes());
        // Check against late evening curfew vs early morning quiet hours (e.g. 00:00-05:30)
        return localNow.isAfter(curfew) || localNow.isBefore(LocalTime.of(5, 30));
    }

    public static GateDtos.GateEventDto toEventDto(GateEvent g) {
        boolean allowed = g.getDecision() != GateDecision.BLOCKED;
        String color = switch (g.getDecision()) {
            case ALLOWED -> "GREEN";
            case BLOCKED -> "RED";
            case WARNING -> "ORANGE";
        };
        return new GateDtos.GateEventDto(
                g.getId(),
                g.getStudent().getId(),
                g.getStudent().getRegistrationNumber(),
                g.getStudent().getName(),
                g.getHostel().getId(),
                g.getHostel().getName(),
                g.getStudent().getRoomNumber() != null ? g.getStudent().getRoomNumber() : "",
                g.getAction(),
                g.getAction() == GateAction.ENTRY,
                g.getDecision(),
                g.getEntryStatus(),
                allowed,
                color,
                g.getReason(),
                g.isManualCorrection(),
                g.getCorrectionReason(),
                g.getGuardName(),
                g.getScannedAt()
        );
    }
}
