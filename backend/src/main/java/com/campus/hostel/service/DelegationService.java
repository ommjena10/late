package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.*;
import com.campus.hostel.dto.AttendanceDtos;
import com.campus.hostel.dto.DelegationDtos;
import com.campus.hostel.dto.GateDtos;
import com.campus.hostel.dto.RequestDtos;
import com.campus.hostel.dto.StudentDtos;
import com.campus.hostel.repository.*;
import com.campus.hostel.security.AccessControlService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.*;

@Service
@RequiredArgsConstructor
public class DelegationService {

    private final WardenDelegationRepository delegationRepository;
    private final CrossHostelAccessRepository crossHostelRepository;
    private final WardenAssignmentRepository wardenAssignmentRepository;
    private final UserRepository userRepository;
    private final HostelRepository hostelRepository;
    private final StudentRepository studentRepository;
    private final GateEventRepository gateEventRepository;
    private final PermissionRequestRepository permissionRepository;
    private final LateEntryRequestRepository lateEntryRepository;
    private final AccessControlService accessControlService;
    private final StudentService studentService;
    private final AttendanceService attendanceService;
    private final NotificationService notificationService;
    private final AuditService auditService;

    @Transactional(readOnly = true)
    public List<DelegationDtos.CoverSuggestionDto> suggestCovers(User absentWarden, LocalDate from, LocalDate to) {
        LocalDate start = from != null ? from : LocalDate.now();
        LocalDate end = to != null ? to : start;
        if (end.isBefore(start)) {
            throw ApiException.badRequest("End date cannot be before start date");
        }
        List<WardenDelegation> overlapping = delegationRepository.findApprovedOverlapping(start, end);
        Set<UUID> busyWardens = new HashSet<>();
        busyWardens.add(absentWarden.getId());
        for (WardenDelegation d : overlapping) {
            busyWardens.add(d.getPrimaryWarden().getId());
            busyWardens.add(d.getActingWarden().getId());
        }

        int homeBlock = blockIndex(absentWarden.getPrimaryHostel() != null
                ? absentWarden.getPrimaryHostel().getBlockLabel()
                : "Block A");

        List<User> wardens = userRepository.findByPrimaryRoleAndActiveTrueOrderByNameAsc(RoleName.HOSTEL_WARDEN);
        return wardens.stream()
                .filter(w -> !busyWardens.contains(w.getId()) && w.getPrimaryHostel() != null)
                .map(w -> {
                    Hostel h = w.getPrimaryHostel();
                    int dist = Math.abs(blockIndex(h.getBlockLabel()) - homeBlock);
                    long pending = permissionRepository.countByHostelIdAndStatus(h.getId(), RequestStatus.PENDING)
                            + lateEntryRepository.countByHostelIdAndStatus(h.getId(), RequestStatus.PENDING);
                    return new DelegationDtos.CoverSuggestionDto(
                            w.getId(),
                            w.getCode(),
                            w.getName(),
                            h.getId(),
                            h.getName(),
                            h.getBlockLabel(),
                            dist,
                            pending
                    );
                })
                .sorted(Comparator
                        .comparingInt(DelegationDtos.CoverSuggestionDto::blockDistance)
                        .thenComparingLong(DelegationDtos.CoverSuggestionDto::pendingRequests)
                        .thenComparing(DelegationDtos.CoverSuggestionDto::name))
                .toList();
    }

    @Transactional
    public DelegationDtos.DelegationDto createDelegation(User actor, DelegationDtos.CreateDelegationRequest req) {
        User primaryWarden = req.primaryWardenId() != null
                ? userRepository.findByIdWithHostel(req.primaryWardenId()).orElseThrow(() -> ApiException.notFound("Primary warden not found"))
                : actor;
        User actingWarden = userRepository.findByIdWithHostel(req.actingWardenId())
                .orElseThrow(() -> ApiException.notFound("Acting warden not found"));

        if (primaryWarden.getId().equals(actingWarden.getId())) {
            throw ApiException.badRequest("Acting warden cannot be the same as primary warden");
        }
        if (actingWarden.getPrimaryRole() != RoleName.HOSTEL_WARDEN) {
            throw ApiException.badRequest("Replacement must be an active Hostel Warden");
        }
        if (req.endDate().isBefore(req.startDate())) {
            throw ApiException.badRequest("End date cannot be before start date");
        }

        Hostel hostel = req.hostelId() != null
                ? hostelRepository.findById(req.hostelId()).orElseThrow(() -> ApiException.notFound("Hostel not found"))
                : primaryWarden.getPrimaryHostel();
        if (hostel == null) {
            throw ApiException.badRequest("Hostel is required");
        }

        if (actor.getPrimaryRole() == RoleName.HOSTEL_WARDEN && !actor.getId().equals(primaryWarden.getId())) {
            throw ApiException.forbidden("Wardens can only initiate delegation for themselves");
        }

        boolean immediateApprove = !req.requireApproval();
        DelegationStatus status = immediateApprove ? DelegationStatus.APPROVED : DelegationStatus.PENDING;

        WardenDelegation saved = delegationRepository.save(WardenDelegation.builder()
                .hostel(hostel)
                .primaryWarden(primaryWarden)
                .actingWarden(actingWarden)
                .startDate(req.startDate())
                .endDate(req.endDate())
                .reason(req.reason() != null ? req.reason().trim() : "Temporary warden cover")
                .status(status)
                .requestedBy(actor)
                .approvedBy(immediateApprove ? actor : null)
                .approvedAt(immediateApprove ? Instant.now() : null)
                .createdAt(Instant.now())
                .build());

        if (immediateApprove) {
            notificationService.sendAsync(
                    actingWarden,
                    "user:" + actingWarden.getId(),
                    hostel,
                    "Acting warden assignment",
                    "You are covering " + hostel.getName() + " from " + req.startDate() + " to " + req.endDate() + ".",
                    NotificationKind.INFO
            );
        } else {
            notificationService.sendAsync(
                    null,
                    "approvers",
                    hostel,
                    "Warden replacement request",
                    primaryWarden.getName() + " requested " + actingWarden.getName() + " to cover " + hostel.getName() + ".",
                    NotificationKind.INFO
            );
        }

        auditService.log(actor,
                primaryWarden.getName() + " is absent; " + actingWarden.getName() + " covers " + hostel.getName(),
                "WardenDelegation", saved.getId().toString(), saved.getReason(), null, status.name(), hostel.getId());

        return toDelegationDto(saved);
    }

    @Transactional
    public DelegationDtos.DelegationDto approveDelegation(User actor, UUID delegationId, boolean approve) {
        if (actor.getPrimaryRole() != RoleName.SUPER_ADMIN && actor.getPrimaryRole() != RoleName.STUDENT_AFFAIRS) {
            throw ApiException.forbidden("Only Faculty or Super Admin can approve warden delegations");
        }
        WardenDelegation d = delegationRepository.findById(delegationId)
                .orElseThrow(() -> ApiException.notFound("Delegation not found"));
        if (d.getStatus() != DelegationStatus.PENDING) {
            throw ApiException.conflict("Delegation is already decided");
        }
        d.setStatus(approve ? DelegationStatus.APPROVED : DelegationStatus.REJECTED);
        d.setApprovedBy(actor);
        d.setApprovedAt(Instant.now());
        delegationRepository.save(d);

        if (approve) {
            notificationService.sendAsync(
                    d.getActingWarden(),
                    "user:" + d.getActingWarden().getId(),
                    d.getHostel(),
                    "Replacement approved",
                    "You are approved as acting warden for " + d.getHostel().getName() + " (" + d.getStartDate() + " to " + d.getEndDate() + ").",
                    NotificationKind.APPROVAL
            );
        }

        auditService.log(actor, (approve ? "Approved" : "Rejected") + " warden delegation for " + d.getHostel().getName(),
                "WardenDelegation", d.getId().toString(), null, "PENDING", d.getStatus().name(), d.getHostel().getId());

        return toDelegationDto(d);
    }

    @Transactional(readOnly = true)
    public List<DelegationDtos.DelegationDto> listDelegations(User actor) {
        List<WardenDelegation> list = (actor.getPrimaryRole() == RoleName.SUPER_ADMIN || actor.getPrimaryRole() == RoleName.STUDENT_AFFAIRS)
                ? delegationRepository.findAllWithDetails()
                : delegationRepository.findRelatedToUser(actor.getId());
        return list.stream().map(DelegationService::toDelegationDto).toList();
    }

    @Transactional
    public DelegationDtos.CrossHostelAccessDto submitCrossHostelRequest(User actor, DelegationDtos.CreateCrossHostelRequest req) {
        if (actor.getPrimaryRole() != RoleName.HOSTEL_WARDEN) {
            throw ApiException.forbidden("Only Hostel Wardens can submit cross-hostel data requests");
        }
        Hostel target = req.targetHostelId() != null
                ? hostelRepository.findById(req.targetHostelId()).orElseThrow(() -> ApiException.notFound("Target hostel not found"))
                : hostelRepository.findByNameIgnoreCase(req.targetHostelName() != null ? req.targetHostelName().trim() : "")
                        .orElseThrow(() -> ApiException.notFound("Target hostel not found"));

        if (actor.getPrimaryHostel() != null && actor.getPrimaryHostel().getId().equals(target.getId())) {
            throw ApiException.badRequest("You already belong to this hostel");
        }

        CrossHostelAccess saved = crossHostelRepository.save(CrossHostelAccess.builder()
                .requester(actor)
                .targetHostel(target)
                .scope(req.scope())
                .durationDays(req.days())
                .reason(req.reason().trim())
                .status(CrossHostelStatus.PENDING)
                .createdAt(Instant.now())
                .build());

        wardenAssignmentRepository.findPrimaryActiveByHostelId(target.getId()).ifPresent(wa ->
                notificationService.sendAsync(
                        wa.getUser(),
                        "user:" + wa.getUser().getId(),
                        target,
                        "Cross-hostel access request",
                        actor.getName() + " requested " + req.scope().name().toLowerCase() + " from " + target.getName() + " for " + req.days() + " day(s).",
                        NotificationKind.INFO
                ));

        auditService.log(actor,
                "Requested " + req.scope().name().toLowerCase() + " from " + target.getName() + " for " + req.days() + " day(s)",
                "CrossHostelAccess", saved.getId().toString(), saved.getReason(), null, "PENDING", target.getId());

        return toCrossHostelDto(saved);
    }

    @Transactional
    public DelegationDtos.CrossHostelAccessDto decideCrossHostel(User actor, UUID id, boolean approve) {
        CrossHostelAccess access = crossHostelRepository.findByIdWithDetails(id)
                .orElseThrow(() -> ApiException.notFound("Cross-hostel access request not found"));
        if (access.getStatus() != CrossHostelStatus.PENDING) {
            throw ApiException.conflict("Cross-hostel access request has already been decided");
        }

        boolean authorized = actor.getPrimaryRole() == RoleName.SUPER_ADMIN
                || actor.getPrimaryRole() == RoleName.STUDENT_AFFAIRS
                || accessControlService.canManageHostel(actor, access.getTargetHostel().getId(), LocalDate.now());
        if (!authorized) {
            throw ApiException.forbidden("Only an active warden managing the target hostel or Faculty can decide this request");
        }

        Instant now = Instant.now();
        access.setStatus(approve ? CrossHostelStatus.APPROVED : CrossHostelStatus.REJECTED);
        access.setDecidedBy(actor);
        if (approve) {
            access.setApprovedAt(now);
            access.setExpiresAt(now.plus(access.getDurationDays(), ChronoUnit.DAYS));
        }
        crossHostelRepository.save(access);

        notificationService.sendAsync(
                access.getRequester(),
                "user:" + access.getRequester().getId(),
                access.getTargetHostel(),
                "Cross-hostel access " + (approve ? "approved" : "rejected"),
                "Your request for " + access.getTargetHostel().getName() + " was " + (approve ? "approved" : "rejected") + ".",
                approve ? NotificationKind.APPROVAL : NotificationKind.REJECTION
        );

        auditService.log(actor,
                (approve ? "Approved " : "Rejected ") + access.getScope().name().toLowerCase() + " request from " +
                        access.getRequester().getName() + " for " + access.getTargetHostel().getName(),
                "CrossHostelAccess", access.getId().toString(), null, "PENDING", access.getStatus().name(), access.getTargetHostel().getId());

        return toCrossHostelDto(access);
    }

    @Transactional(readOnly = true)
    public List<DelegationDtos.CrossHostelAccessDto> listCrossHostel(User actor) {
        if (actor.getPrimaryRole() == RoleName.SUPER_ADMIN || actor.getPrimaryRole() == RoleName.STUDENT_AFFAIRS) {
            return crossHostelRepository.findAllWithDetails().stream().map(DelegationService::toCrossHostelDto).toList();
        }
        List<Long> managed = accessControlService.managedHostelIds(actor, LocalDate.now());
        if (managed.isEmpty()) {
            managed = List.of(-1L);
        }
        return crossHostelRepository.findForUserAndManagedHostels(actor.getId(), managed).stream()
                .map(DelegationService::toCrossHostelDto)
                .toList();
    }

    @Transactional
    public DelegationDtos.CrossHostelDataDto fetchScopedData(User actor, UUID accessId) {
        CrossHostelAccess access = crossHostelRepository.findByIdWithDetails(accessId)
                .orElseThrow(() -> ApiException.notFound("Cross-hostel access grant not found"));
        if (!access.getRequester().getId().equals(actor.getId()) && actor.getPrimaryRole() != RoleName.SUPER_ADMIN) {
            throw ApiException.forbidden("This access grant belongs to another warden");
        }
        if (access.getStatus() != CrossHostelStatus.APPROVED || access.getExpiresAt() == null || !access.getExpiresAt().isAfter(Instant.now())) {
            throw ApiException.forbidden("Cross-hostel access has expired or is not approved");
        }

        Long targetHostelId = access.getTargetHostel().getId();
        List<StudentDtos.StudentDto> roster = List.of();
        List<GateDtos.GateEventDto> gateLogs = List.of();
        List<RequestDtos.UnifiedRequestDto> leaves = List.of();
        List<AttendanceDtos.AttendanceReportRowDto> attendance = List.of();

        switch (access.getScope()) {
            case ROSTER -> roster = studentRepository
                    .findByHostelIdAndActiveTrueAndSoftDeletedAtIsNullOrderByNameAsc(targetHostelId)
                    .stream().map(s -> studentService.toDto(s, false)).toList();
            case GATE_LOGS -> gateLogs = gateEventRepository
                    .searchEvents(false, List.of(targetHostelId), null, null, null, "", PageRequest.of(0, 50))
                    .getContent().stream().map(GateService::toEventDto).toList();
            case LEAVES -> {
                List<RequestDtos.UnifiedRequestDto> list = new ArrayList<>();
                permissionRepository.findByHostelAndStatus(targetHostelId, null).forEach(p -> list.add(PermissionService.toUnifiedDto(p)));
                lateEntryRepository.findByHostelAndOptionalStatus(targetHostelId, null).forEach(l -> list.add(LateEntryService.toUnifiedDto(l, 0, 5, false)));
                list.sort((a, b) -> b.createdAt().compareTo(a.createdAt()));
                leaves = list;
            }
            case ATTENDANCE, DASHBOARD_SUMMARY -> attendance = attendanceService.report(
                    actor, targetHostelId, "room", LocalDate.now().minusDays(6), LocalDate.now());
        }

        // Log every cross-hostel data read event (README 4.2)
        auditService.log(actor,
                "Accessed cross-hostel " + access.getScope().name().toLowerCase() + " for " + access.getTargetHostel().getName(),
                "CrossHostelAccess", access.getId().toString(), null, null, "READ", targetHostelId);

        return new DelegationDtos.CrossHostelDataDto(toCrossHostelDto(access), roster, gateLogs, leaves, attendance);
    }

    private int blockIndex(String blockLabel) {
        if (blockLabel == null || blockLabel.isBlank()) return 0;
        char last = Character.toUpperCase(blockLabel.trim().charAt(blockLabel.trim().length() - 1));
        return Math.max(0, last - 'A');
    }

    public static DelegationDtos.DelegationDto toDelegationDto(WardenDelegation d) {
        return new DelegationDtos.DelegationDto(
                d.getId(),
                d.getHostel().getId(),
                d.getHostel().getName(),
                d.getPrimaryWarden().getId(),
                d.getPrimaryWarden().getName(),
                d.getActingWarden().getId(),
                d.getActingWarden().getName(),
                d.getStartDate(),
                d.getEndDate(),
                d.getReason(),
                d.getStatus(),
                d.getCreatedAt()
        );
    }

    public static DelegationDtos.CrossHostelAccessDto toCrossHostelDto(CrossHostelAccess c) {
        boolean active = c.getStatus() == CrossHostelStatus.APPROVED
                && c.getExpiresAt() != null
                && c.getExpiresAt().isAfter(Instant.now());
        return new DelegationDtos.CrossHostelAccessDto(
                c.getId(),
                c.getRequester().getId(),
                c.getRequester().getName(),
                c.getRequester().getPrimaryHostel() != null ? c.getRequester().getPrimaryHostel().getName() : "",
                c.getTargetHostel().getId(),
                c.getTargetHostel().getName(),
                c.getScope(),
                c.getDurationDays(),
                c.getReason(),
                c.getStatus(),
                active,
                c.getExpiresAt(),
                c.getCreatedAt()
        );
    }
}
