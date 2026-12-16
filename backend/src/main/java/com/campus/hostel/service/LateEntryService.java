package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.*;
import com.campus.hostel.dto.RequestDtos;
import com.campus.hostel.repository.*;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.events.NotificationDispatchEvent;
import lombok.RequiredArgsConstructor;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.format.DateTimeFormatter;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class LateEntryService {

    private static final DateTimeFormatter LABEL_FMT = DateTimeFormatter.ofPattern("h:mm a");

    private final LateEntryRequestRepository lateEntryRepository;
    private final LateEntryUsageRepository usageRepository;
    private final StudentRepository studentRepository;
    private final GateEventRepository gateEventRepository;
    private final WardenAssignmentRepository wardenAssignmentRepository;
    private final WardenDelegationRepository delegationRepository;
    private final AccessControlService accessControlService;
    private final SettingsService settingsService;
    private final NotificationService notificationService;
    private final AuditService auditService;
    private final ApplicationEventPublisher eventPublisher;

    @Transactional(readOnly = true)
    public int usedCountInMonth(UUID studentId, int year, int month) {
        return usageRepository.findByStudentIdAndUsageYearAndUsageMonth(studentId, year, month)
                .map(LateEntryUsage::getApprovedCount)
                .orElse(0);
    }

    @Transactional(readOnly = true)
    public RequestDtos.LateEntryQuotaDto getMyQuota(User actor, Integer year, Integer month) {
        Student student = studentRepository.findByUserIdWithHostel(actor.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        LocalDate now = LocalDate.now();
        int y = year != null ? year : now.getYear();
        int m = month != null ? month : now.getMonthValue();
        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();
        LateEntryUsage usage = usageRepository.findByStudentIdAndUsageYearAndUsageMonth(student.getId(), y, m)
                .orElse(null);
        int approved = usage != null ? usage.getApprovedCount() : 0;
        int overrides = usage != null ? usage.getOverrideCount() : 0;
        return new RequestDtos.LateEntryQuotaDto(y, m, approved, overrides, limit, Math.max(0, limit - approved));
    }

    @Transactional
    public RequestDtos.UnifiedRequestDto submit(User actor, RequestDtos.CreateLateEntryRequest req) {
        if (actor.getPrimaryRole() != RoleName.STUDENT) {
            throw ApiException.forbidden("Only students can submit late-entry requests");
        }
        Student student = studentRepository.findByUserIdWithHostel(actor.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        if (student.getHostel() == null) {
            throw ApiException.badRequest("Student is not assigned to a hostel");
        }
        LocalDate today = LocalDate.now();
        if (req.requestDate().isBefore(today)) {
            throw ApiException.badRequest("The start date cannot be in the past");
        }

        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();
        int used = usedCountInMonth(student.getId(), req.requestDate().getYear(), req.requestDate().getMonthValue());
        if (used >= limit && !req.emergencyOverride()) {
            throw ApiException.badRequest("You have used all " + limit + " approved late entries for this month");
        }
        if (req.emergencyOverride() && (req.overrideReason() == null || req.overrideReason().trim().length() < 8)) {
            throw ApiException.badRequest("Emergency override requires a detailed reason");
        }

        String label = (req.expectedReturnLabel() != null && !req.expectedReturnLabel().isBlank())
                ? req.expectedReturnLabel().trim()
                : req.expectedReturnTime().format(LABEL_FMT);

        LateEntryRequest saved = lateEntryRepository.save(LateEntryRequest.builder()
                .student(student)
                .hostel(student.getHostel())
                .requestDate(req.requestDate())
                .expectedReturnTime(req.expectedReturnTime())
                .expectedReturnLabel(label)
                .reason(req.reason().trim())
                .status(RequestStatus.PENDING)
                .emergencyOverride(req.emergencyOverride())
                .overrideReason(req.overrideReason() != null ? req.overrideReason().trim() : null)
                .quotaConsumed(false)
                .createdAt(Instant.now())
                .build());

        notificationService.sendAsync(
                null,
                "approvers",
                student.getHostel(),
                "Late entry request",
                student.getName() + " (" + student.getRegistrationNumber() + ", room " +
                        (student.getRoomNumber() != null ? student.getRoomNumber() : "-") + ") expects to return at " + label + ".",
                NotificationKind.INFO
        );

        auditService.log(actor, "Submitted late entry request", "LateEntryRequest", saved.getId().toString(),
                saved.getReason(), null, "PENDING", student.getHostel().getId());

        return toUnifiedDto(saved, used, limit, false);
    }

    @Transactional(readOnly = true)
    public List<RequestDtos.UnifiedRequestDto> myRequests(User actor) {
        Student student = studentRepository.findByUserIdWithHostel(actor.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();
        return lateEntryRepository.findByStudentIdWithDetails(student.getId()).stream()
                .map(l -> {
                    int used = usedCountInMonth(student.getId(), l.getRequestDate().getYear(), l.getRequestDate().getMonthValue());
                    return toUnifiedDto(l, used, limit, hasArrivedOnDate(student.getId(), l.getRequestDate(), l.getHostel().getTimezone()));
                })
                .toList();
    }

    @Transactional(readOnly = true)
    public PagedResponse<RequestDtos.UnifiedRequestDto> listScoped(User actor, Long hostelId, RequestStatus status, Pageable pageable) {
        AccessControlService.HostelScope scope = accessControlService.resolveHostelScope(actor, hostelId, CrossHostelScope.LEAVES);
        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();
        Page<LateEntryRequest> page = lateEntryRepository.findPagedByHostelsAndStatus(scope.allHostels(), scope.hostelIds(), status, pageable);
        return PagedResponse.from(page, l -> {
            int used = usedCountInMonth(l.getStudent().getId(), l.getRequestDate().getYear(), l.getRequestDate().getMonthValue());
            boolean arrived = hasArrivedOnDate(l.getStudent().getId(), l.getRequestDate(), l.getHostel().getTimezone());
            return toUnifiedDto(l, used, limit, arrived);
        });
    }

    @Transactional(readOnly = true)
    public List<RequestDtos.UnifiedRequestDto> todayApproved(User actor, Long hostelId) {
        AccessControlService.HostelScope scope = accessControlService.resolveHostelScope(actor, hostelId, CrossHostelScope.LEAVES);
        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();
        LocalDate today = LocalDate.now();
        return lateEntryRepository.findTodayApproved(scope.allHostels(), scope.hostelIds(), today).stream()
                .map(l -> {
                    int used = usedCountInMonth(l.getStudent().getId(), today.getYear(), today.getMonthValue());
                    boolean arrived = hasArrivedOnDate(l.getStudent().getId(), today, l.getHostel().getTimezone());
                    return toUnifiedDto(l, used, limit, arrived);
                })
                .toList();
    }

    @Transactional
    public RequestDtos.UnifiedRequestDto approve(User actor, UUID requestId, RequestDtos.DecisionRequest decision) {
        accessControlService.requirePermission(actor, AppPermissionType.APPROVE_LATE_ENTRIES);
        if (actor.getPrimaryRole() != RoleName.STUDENT_AFFAIRS && actor.getPrimaryRole() != RoleName.SUPER_ADMIN) {
            throw ApiException.forbidden("Only Faculty / Student Affairs or Super Admin can approve late entries");
        }

        LateEntryRequest req = lateEntryRepository.findByIdWithDetails(requestId)
                .orElseThrow(() -> ApiException.notFound("Late-entry request not found"));
        if (req.getStatus() != RequestStatus.PENDING) {
            throw ApiException.conflict("Late-entry request has already been decided");
        }

        int year = req.getRequestDate().getYear();
        int month = req.getRequestDate().getMonthValue();
        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();

        // Serialize concurrent approvals for the same student before reading/creating monthly quota record
        Student student = studentRepository.findByIdForUpdate(req.getStudent().getId())
                .orElseThrow(() -> ApiException.notFound("Student not found"));

        LateEntryUsage usage = usageRepository.findForUpdate(student.getId(), year, month)
                .orElseGet(() -> usageRepository.save(LateEntryUsage.builder()
                        .student(student)
                        .usageYear(year)
                        .usageMonth(month)
                        .approvedCount(0)
                        .overrideCount(0)
                        .updatedAt(Instant.now())
                        .build()));

        boolean isOverride = req.isEmergencyOverride() || (decision != null && decision.emergencyOverride());
        String overrideReason = (decision != null && decision.overrideReason() != null && !decision.overrideReason().isBlank())
                ? decision.overrideReason().trim()
                : req.getOverrideReason();

        if (usage.getApprovedCount() >= limit) {
            if (!isOverride) {
                throw ApiException.conflict("Monthly quota of " + limit + " approved late entries exceeded; emergency override with reason required");
            }
            if (overrideReason == null || overrideReason.length() < 5) {
                throw ApiException.badRequest("Emergency override requires a mandatory reason");
            }
            usage.setOverrideCount(usage.getOverrideCount() + 1);
            req.setEmergencyOverride(true);
            req.setOverrideReason(overrideReason);
            req.setQuotaConsumed(false);
        } else {
            usage.setApprovedCount(usage.getApprovedCount() + 1);
            req.setQuotaConsumed(true);
        }
        usage.setUpdatedAt(Instant.now());
        usageRepository.save(usage);

        String note = decision != null && decision.note() != null ? decision.note().trim() : "";
        req.setStatus(RequestStatus.APPROVED);
        req.setReviewedBy(actor);
        req.setReviewerName(actor.getName());
        req.setReviewerNote(note);
        req.setReviewedAt(Instant.now());
        lateEntryRepository.save(req);

        if (req.getRequestDate().equals(LocalDate.now()) && student.getMovementStatus() == MovementStatus.OUTSIDE_HOSTEL) {
            student.setMovementStatus(MovementStatus.EXPECTED_LATE_RETURN);
            student.setUpdatedAt(Instant.now());
            studentRepository.save(student);
        }

        // Notify student, Hostel Main Office, Warden, active Cover Warden, and Gate Guards after commit
        String suffix = note.isEmpty() ? "" : " Note: " + note;
        Hostel hostel = req.getHostel();
        if (student.getUser() != null) {
            eventPublisher.publishEvent(new NotificationDispatchEvent(
                    student.getUser().getId(),
                    "user:" + student.getUser().getId(),
                    hostel.getId(),
                    "Late Entry approved",
                    "Your late entry request was approved." + suffix,
                    NotificationKind.APPROVAL
            ));
        }

        String alertBody = student.getName() + " (" + student.getRegistrationNumber() + ", room " +
                (student.getRoomNumber() != null ? student.getRoomNumber() : "-") + ") is expected back at " + req.getExpectedReturnLabel() + ".";
        eventPublisher.publishEvent(new NotificationDispatchEvent(
                null, "office:" + hostel.getName(), hostel.getId(), "Late entry approved", alertBody, NotificationKind.ALERT));
        eventPublisher.publishEvent(new NotificationDispatchEvent(
                null, "guards:" + hostel.getName(), hostel.getId(), "Expected late entry", alertBody, NotificationKind.INFO));

        wardenAssignmentRepository.findPrimaryActiveByHostelId(hostel.getId()).ifPresent(wa ->
                eventPublisher.publishEvent(new NotificationDispatchEvent(
                        wa.getUser().getId(), "user:" + wa.getUser().getId(), hostel.getId(),
                        "Late entry approved", alertBody, NotificationKind.ALERT)));

        delegationRepository.findActiveOnDate(LocalDate.now()).stream()
                .filter(d -> d.getHostel().getId().equals(hostel.getId()))
                .forEach(d -> eventPublisher.publishEvent(new NotificationDispatchEvent(
                        d.getActingWarden().getId(),
                        "user:" + d.getActingWarden().getId(),
                        hostel.getId(),
                        "Late entry approved",
                        alertBody,
                        NotificationKind.ALERT)));

        auditService.log(actor,
                "Approved late entry for " + student.getName() + (req.isEmergencyOverride() ? " (Emergency Override)" : ""),
                "LateEntryRequest", req.getId().toString(),
                req.isEmergencyOverride() ? overrideReason : note,
                "PENDING", "APPROVED", hostel.getId());

        return toUnifiedDto(req, usage.getApprovedCount(), limit, false);
    }

    @Transactional
    public RequestDtos.UnifiedRequestDto reject(User actor, UUID requestId, String note) {
        accessControlService.requirePermission(actor, AppPermissionType.APPROVE_LATE_ENTRIES);
        if (actor.getPrimaryRole() != RoleName.STUDENT_AFFAIRS && actor.getPrimaryRole() != RoleName.SUPER_ADMIN) {
            throw ApiException.forbidden("Only Faculty / Student Affairs or Super Admin can reject late entries");
        }

        LateEntryRequest req = lateEntryRepository.findByIdWithDetails(requestId)
                .orElseThrow(() -> ApiException.notFound("Late-entry request not found"));
        if (req.getStatus() != RequestStatus.PENDING) {
            throw ApiException.conflict("Late-entry request has already been decided");
        }

        String cleanNote = note != null ? note.trim() : "";
        req.setStatus(RequestStatus.REJECTED);
        req.setReviewedBy(actor);
        req.setReviewerName(actor.getName());
        req.setReviewerNote(cleanNote);
        req.setReviewedAt(Instant.now());
        lateEntryRepository.save(req);

        Student student = req.getStudent();
        if (student.getUser() != null) {
            String suffix = cleanNote.isEmpty() ? "" : " Note: " + cleanNote;
            notificationService.sendAsync(
                    student.getUser(),
                    "user:" + student.getUser().getId(),
                    req.getHostel(),
                    "Late Entry rejected",
                    "Your late entry request was rejected." + suffix,
                    NotificationKind.REJECTION
            );
        }

        auditService.log(actor, "Rejected late entry for " + student.getName(),
                "LateEntryRequest", req.getId().toString(), cleanNote, "PENDING", "REJECTED", req.getHostel().getId());

        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();
        int used = usedCountInMonth(student.getId(), req.getRequestDate().getYear(), req.getRequestDate().getMonthValue());
        return toUnifiedDto(req, used, limit, false);
    }

    @Transactional
    public RequestDtos.UnifiedRequestDto cancel(User actor, UUID requestId) {
        LateEntryRequest req = lateEntryRepository.findByIdWithDetails(requestId)
                .orElseThrow(() -> ApiException.notFound("Late-entry request not found"));
        boolean isOwner = req.getStudent().getUser() != null && req.getStudent().getUser().getId().equals(actor.getId());
        boolean isAuthorizedStaff = accessControlService.hasPermission(actor, AppPermissionType.APPROVE_LATE_ENTRIES)
                || actor.getPrimaryRole() == RoleName.SUPER_ADMIN;

        if (!isOwner && !isAuthorizedStaff) {
            throw ApiException.forbidden("Cannot cancel this late-entry request");
        }
        if (req.getStatus() != RequestStatus.PENDING && req.getStatus() != RequestStatus.APPROVED) {
            throw ApiException.conflict("Only pending or approved requests can be cancelled");
        }

        String prevStatus = req.getStatus().name();
        boolean quotaRestored = false;
        ZoneId zone = ZoneId.of(req.getHostel().getTimezone());
        Instant expectedCutoff = req.getRequestDate().atTime(req.getExpectedReturnTime()).atZone(zone).toInstant();

        // Policy (README 3.3): Restore quota only when cancelled before expected return time by an authorized user
        if (req.getStatus() == RequestStatus.APPROVED && req.isQuotaConsumed() && isAuthorizedStaff
                && Instant.now().isBefore(expectedCutoff)) {
            usageRepository.findForUpdate(req.getStudent().getId(), req.getRequestDate().getYear(), req.getRequestDate().getMonthValue())
                    .ifPresent(u -> {
                        if (u.getApprovedCount() > 0) {
                            u.setApprovedCount(u.getApprovedCount() - 1);
                            u.setUpdatedAt(Instant.now());
                            usageRepository.save(u);
                        }
                    });
            req.setQuotaConsumed(false);
            quotaRestored = true;
        }

        req.setStatus(RequestStatus.CANCELLED);
        req.setCancelledAt(Instant.now());
        lateEntryRepository.save(req);

        auditService.log(actor,
                "Cancelled late entry" + (quotaRestored ? " (quota restored)" : ""),
                "LateEntryRequest", req.getId().toString(), null, prevStatus, "CANCELLED", req.getHostel().getId());

        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();
        int used = usedCountInMonth(req.getStudent().getId(), req.getRequestDate().getYear(), req.getRequestDate().getMonthValue());
        return toUnifiedDto(req, used, limit, false);
    }

    private boolean hasArrivedOnDate(UUID studentId, LocalDate date, String timezone) {
        ZoneId zone = ZoneId.of(timezone != null ? timezone : "Asia/Kolkata");
        Instant start = date.atStartOfDay(zone).toInstant();
        Instant end = date.plusDays(1).atStartOfDay(zone).toInstant();
        return gateEventRepository.existsByStudentIdAndActionAndDecisionInAndScannedAtBetween(
                studentId, GateAction.ENTRY, List.of(GateDecision.ALLOWED, GateDecision.WARNING), start, end);
    }

    public static RequestDtos.UnifiedRequestDto toUnifiedDto(LateEntryRequest l, int usedThisMonth, int monthlyLimit, boolean arrivedToday) {
        return new RequestDtos.UnifiedRequestDto(
                l.getId(),
                "LATE_ENTRY",
                "LATE_ENTRY",
                l.getStudent().getId(),
                l.getStudent().getUser() != null ? l.getStudent().getUser().getId() : null,
                l.getStudent().getRegistrationNumber(),
                l.getStudent().getName(),
                l.getHostel().getId(),
                l.getHostel().getName(),
                l.getHostel().getBlockLabel(),
                l.getStudent().getRoomNumber() != null ? l.getStudent().getRoomNumber() : "",
                l.getStudent().getDepartment() != null ? l.getStudent().getDepartment() : "",
                l.getStudent().getYearSemester() != null ? l.getStudent().getYearSemester() : "",
                l.getRequestDate(),
                l.getRequestDate(),
                l.getExpectedReturnLabel() != null ? l.getExpectedReturnLabel() : l.getExpectedReturnTime().toString(),
                l.getReason(),
                l.getStatus(),
                l.isEmergencyOverride(),
                l.getReviewerName() != null ? l.getReviewerName() : "",
                l.getReviewerNote() != null ? l.getReviewerNote() : "",
                usedThisMonth,
                monthlyLimit,
                arrivedToday,
                l.getCreatedAt(),
                l.getReviewedAt()
        );
    }
}
