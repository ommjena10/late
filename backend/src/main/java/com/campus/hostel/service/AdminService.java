package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.*;
import com.campus.hostel.dto.AdminDtos;
import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.dto.HostelDtos;
import com.campus.hostel.repository.*;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.security.JwtKeyService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AdminService {

    private final UserRepository userRepository;
    private final RoleRepository roleRepository;
    private final UserRoleRepository userRoleRepository;
    private final UserPermissionRepository userPermissionRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final StudentRepository studentRepository;
    private final StudentCoordinatorRepository coordinatorRepository;
    private final WardenAssignmentRepository wardenAssignmentRepository;
    private final GuardProfileRepository guardProfileRepository;
    private final PermissionRequestRepository permissionRepository;
    private final LateEntryRequestRepository lateEntryRepository;
    private final GateEventRepository gateEventRepository;
    private final SystemSettingsRepository settingsRepository;
    private final AccessControlService accessControlService;
    private final SettingsService settingsService;
    private final JwtKeyService jwtKeyService;
    private final BarcodeService barcodeService;
    private final HostelService hostelService;
    private final NotificationService notificationService;
    private final AuditService auditService;
    private final UserMapper userMapper;

    @Transactional(readOnly = true)
    public List<AdminDtos.RegistrationDto> listRegistrations(User actor, ApprovalStatus status) {
        if (actor.getPrimaryRole() != RoleName.SUPER_ADMIN
                && actor.getPrimaryRole() != RoleName.STUDENT_AFFAIRS
                && !accessControlService.hasPermission(actor, AppPermissionType.APPROVE_REGISTRATIONS)) {
            throw ApiException.forbidden("Not authorized to view registrations");
        }
        ApprovalStatus targetStatus = status != null ? status : ApprovalStatus.PENDING;
        return userRepository.findByApprovalStatusOrderByCreatedAtDesc(targetStatus).stream()
                .map(this::toRegistrationDto)
                .toList();
    }

    @Transactional
    public AdminDtos.RegistrationDto decideRegistration(User actor, UUID userId, boolean approve) {
        accessControlService.requirePermission(actor, AppPermissionType.APPROVE_REGISTRATIONS);
        if (actor.getId().equals(userId)) {
            throw ApiException.forbidden("You cannot approve or reject your own registration");
        }

        User target = userRepository.findByIdWithHostel(userId)
                .orElseThrow(() -> ApiException.notFound("Registration not found"));
        if (target.getApprovalStatus() != ApprovalStatus.PENDING) {
            throw ApiException.conflict("Registration has already been decided");
        }

        Instant now = Instant.now();
        target.setApprovedById(actor.getId());
        target.setApprovedAt(now);
        target.setUpdatedAt(now);

        if (!approve) {
            target.setApprovalStatus(ApprovalStatus.REJECTED);
            target.setActive(false);
            userRepository.save(target);
            auditService.log(actor, "Rejected registration of " + target.getName(),
                    "User", target.getId().toString(), null, "PENDING", "REJECTED",
                    target.getPrimaryHostel() != null ? target.getPrimaryHostel().getId() : null);
            return toRegistrationDto(target);
        }

        target.setApprovalStatus(ApprovalStatus.APPROVED);
        target.setActive(true);
        userRepository.save(target);

        Hostel hostel = target.getPrimaryHostel();
        if (target.getPrimaryRole() == RoleName.STUDENT) {
            Student student = studentRepository.findByRegistrationNumberIgnoreCase(target.getCode())
                    .orElseGet(() -> studentRepository.save(Student.builder()
                            .user(target)
                            .registrationNumber(target.getCode())
                            .name(target.getName())
                            .email(target.getEmail())
                            .phone(target.getPhone())
                            .residenceType(ResidenceType.HOSTELLER)
                            .hostel(hostel)
                            .roomNumber(target.getRequestedRoomNo())
                            .blockLabel(hostel != null ? hostel.getBlockLabel() : "")
                            .department(target.getRequestedBranch())
                            .yearSemester(target.getRequestedYearSem())
                            .movementStatus(MovementStatus.INSIDE_HOSTEL)
                            .active(true)
                            .build()));
            if (student.getUser() == null) {
                student.setUser(target);
                studentRepository.save(student);
            }
            hostelService.allocateRoomNumberIfAvailable(student, hostel, target.getRequestedRoomNo(), actor);
            barcodeService.getOrIssueActiveToken(student);
        } else if (target.getPrimaryRole() == RoleName.STUDENT_COORDINATOR && hostel != null) {
            if (coordinatorRepository.findByUserId(target.getId()).isEmpty()) {
                coordinatorRepository.save(StudentCoordinator.builder()
                        .user(target)
                        .hostel(hostel)
                        .clubName(target.getClubName() != null && !target.getClubName().isBlank() ? target.getClubName() : "General")
                        .active(true)
                        .build());
            }
        }

        String shortRole = target.getPrimaryRole() == RoleName.STUDENT_COORDINATOR ? "Coordinator" : "Student";
        auditService.log(actor, "Approved registration of " + target.getName() + " as " + shortRole,
                "User", target.getId().toString(), null, "PENDING", "APPROVED",
                hostel != null ? hostel.getId() : null);
        return toRegistrationDto(target);
    }

    @Transactional(readOnly = true)
    public PagedResponse<AuthDtos.UserSummaryDto> searchUsers(User actor, RoleName role, String q, Pageable pageable) {
        accessControlService.requireSuperAdmin(actor);
        String cleanQ = q == null ? "" : q.trim();
        Page<User> page = userRepository.searchUsers(role, cleanQ, pageable);
        return PagedResponse.from(page, userMapper::toSummary);
    }

    @Transactional
    public AuthDtos.UserSummaryDto assignRole(User actor, UUID targetId, RoleName newRole) {
        accessControlService.requireSuperAdmin(actor);
        User target = userRepository.findByIdWithHostel(targetId)
                .orElseThrow(() -> ApiException.notFound("User not found"));
        String before = target.getPrimaryRole().name();
        target.setPrimaryRole(newRole);
        target.setUpdatedAt(Instant.now());
        userRepository.save(target);

        userRoleRepository.deleteByUserId(target.getId());
        roleRepository.findByName(newRole).ifPresent(r ->
                userRoleRepository.save(UserRole.builder().user(target).role(r).build()));

        if (newRole == RoleName.HOSTEL_WARDEN && target.getPrimaryHostel() != null) {
            if (wardenAssignmentRepository.findActiveByUserId(target.getId()).isEmpty()) {
                wardenAssignmentRepository.save(WardenAssignment.builder()
                        .user(target)
                        .hostel(target.getPrimaryHostel())
                        .primary(true)
                        .active(true)
                        .build());
            }
        } else if (newRole == RoleName.GATE_GUARD && target.getPrimaryHostel() != null) {
            if (guardProfileRepository.findByUserId(target.getId()).isEmpty()) {
                guardProfileRepository.save(GuardProfile.builder()
                        .user(target)
                        .hostel(target.getPrimaryHostel())
                        .gateName("Main Gate")
                        .active(true)
                        .build());
            }
        }

        auditService.log(actor, "Assigned " + newRole.name() + " role to " + target.getName(),
                "User", target.getId().toString(), null, before, newRole.name(),
                target.getPrimaryHostel() != null ? target.getPrimaryHostel().getId() : null);

        return userMapper.toSummary(target);
    }

    @Transactional
    public AuthDtos.UserSummaryDto updatePermission(User actor, UUID targetId, AppPermissionType perm, boolean granted) {
        accessControlService.requireSuperAdmin(actor);
        User target = userRepository.findByIdWithHostel(targetId)
                .orElseThrow(() -> ApiException.notFound("User not found"));

        if (granted) {
            if (userPermissionRepository.findByUserIdAndPermissionCode(target.getId(), perm).isEmpty()) {
                userPermissionRepository.save(UserPermission.builder()
                        .user(target)
                        .permissionCode(perm)
                        .build());
            }
        } else {
            userPermissionRepository.deleteByUserIdAndPermissionCode(target.getId(), perm);
        }

        auditService.log(actor, (granted ? "Granted " : "Removed ") + perm.name() + " for " + target.getName(),
                "UserPermission", target.getId().toString(), null, null, String.valueOf(granted), null);

        return userMapper.toSummary(target);
    }

    @Transactional
    public AuthDtos.UserSummaryDto updateActive(User actor, UUID targetId, boolean active) {
        accessControlService.requireSuperAdmin(actor);
        if (actor.getId().equals(targetId) && !active) {
            throw ApiException.badRequest("Super Admin cannot deactivate themselves");
        }
        User target = userRepository.findByIdWithHostel(targetId)
                .orElseThrow(() -> ApiException.notFound("User not found"));
        boolean before = target.isActive();
        target.setActive(active);
        target.setUpdatedAt(Instant.now());
        userRepository.save(target);

        if (!active) {
            refreshTokenRepository.revokeAllForUser(target.getId(), Instant.now());
        }

        auditService.log(actor, (active ? "Activated " : "Deactivated ") + target.getName(),
                "User", target.getId().toString(), null, String.valueOf(before), String.valueOf(active), null);

        return userMapper.toSummary(target);
    }

    @Transactional
    public AdminDtos.JwtStatusDto rotateJwtKey(User actor) {
        accessControlService.requireSuperAdmin(actor);
        JwtSigningKey key = jwtKeyService.rotateKey();
        auditService.log(actor, "Rotated JWT signing key to v" + key.getKeyVersion(),
                "JwtSigningKey", key.getKeyId(), null, null, key.getKeyId(), null);
        return new AdminDtos.JwtStatusDto(key.getKeyId(), key.getKeyVersion(), key.getCreatedAt());
    }

    @Transactional(readOnly = true)
    public AdminDtos.JwtStatusDto jwtStatus(User actor) {
        accessControlService.requireSuperAdmin(actor);
        JwtSigningKey key = jwtKeyService.getActiveKey();
        return new AdminDtos.JwtStatusDto(key.getKeyId(), key.getKeyVersion(), key.getCreatedAt());
    }

    @Transactional(readOnly = true)
    public AdminDtos.SystemSettingsDto getSettings() {
        return toSettingsDto(settingsService.getSettings());
    }

    @Transactional
    public AdminDtos.SystemSettingsDto updateSettings(User actor, AdminDtos.UpdateSettingsRequest req) {
        accessControlService.requirePermission(actor, AppPermissionType.MANAGE_SETTINGS);
        SystemSettings settings = settingsService.getSettings();
        if (req.lateEntryMonthlyLimit() != null) settings.setLateEntryMonthlyLimit(req.lateEntryMonthlyLimit());
        if (req.curfewHour() != null) settings.setCurfewHour(req.curfewHour());
        if (req.curfewMinute() != null) settings.setCurfewMinute(req.curfewMinute());
        if (req.graceMinutes() != null) settings.setGraceMinutes(req.graceMinutes());
        if (req.pushNotificationsEnabled() != null) settings.setPushNotificationsEnabled(req.pushNotificationsEnabled());
        if (req.maintenanceMode() != null) settings.setMaintenanceMode(req.maintenanceMode());
        settings.setUpdatedById(actor.getId());
        settings.setUpdatedAt(Instant.now());
        settingsRepository.save(settings);

        auditService.log(actor,
                "Updated settings: late-entry limit " + settings.getLateEntryMonthlyLimit() +
                        ", curfew " + String.format("%02d:%02d", settings.getCurfewHour(), settings.getCurfewMinute()),
                "SystemSettings", "1", null, null, null, null);

        return toSettingsDto(settings);
    }

    @Transactional(readOnly = true)
    public AdminDtos.ReportsOverviewDto reportsOverview(User actor) {
        accessControlService.requirePermission(actor, AppPermissionType.VIEW_REPORTS);
        LocalDate now = LocalDate.now();
        LocalDate monthStart = now.withDayOfMonth(1);
        LocalDate monthEnd = now.withDayOfMonth(now.lengthOfMonth());
        Instant dayStart = now.atStartOfDay(ZoneOffset.UTC).toInstant();
        Instant dayEnd = now.plusDays(1).atStartOfDay(ZoneOffset.UTC).toInstant();

        long permPending = permissionRepository.countByStatus(RequestStatus.PENDING);
        long permApproved = permissionRepository.countByStatus(RequestStatus.APPROVED);
        long permRejected = permissionRepository.countByStatus(RequestStatus.REJECTED);
        long lateMonthTotal = lateEntryRepository.countByRequestDateBetween(monthStart, monthEnd);
        long lateMonthApproved = lateEntryRepository.countByStatusAndRequestDateBetween(RequestStatus.APPROVED, monthStart, monthEnd);
        long lateMonthPending = lateEntryRepository.countByStatusAndRequestDateBetween(RequestStatus.PENDING, monthStart, monthEnd);
        long scansToday = gateEventRepository.countByScannedAtBetween(dayStart, dayEnd);
        long pendingRegs = userRepository.countByApprovalStatus(ApprovalStatus.PENDING);

        List<HostelDtos.HostelDto> hostels = hostelService.listAllHostels();
        List<AdminDtos.NotificationDto> alerts = notificationService.listAlertsForUser(actor);

        return new AdminDtos.ReportsOverviewDto(
                permPending, permApproved, permRejected,
                lateMonthTotal, lateMonthApproved, lateMonthPending,
                scansToday, pendingRegs, hostels, alerts
        );
    }

    @Transactional(readOnly = true)
    public String exportReportsCsv(User actor) {
        AdminDtos.ReportsOverviewDto overview = reportsOverview(actor);
        StringBuilder sb = new StringBuilder("Hostel,Block,Warden,Students,Inside,Outside,PendingRequests\n");
        for (HostelDtos.HostelDto h : overview.hostels()) {
            sb.append('"').append(h.name().replace("\"", "\"\"")).append('"').append(',')
              .append('"').append(h.blockLabel().replace("\"", "\"\"")).append('"').append(',')
              .append('"').append(h.wardenName().replace("\"", "\"\"")).append('"').append(',')
              .append(h.studentCount()).append(',')
              .append(h.insideCount()).append(',')
              .append(h.outsideCount()).append(',')
              .append(h.pendingRequests()).append('\n');
        }
        return sb.toString();
    }

    private AdminDtos.RegistrationDto toRegistrationDto(User u) {
        return new AdminDtos.RegistrationDto(
                u.getId(),
                u.getPrimaryRole(),
                u.getName(),
                u.getCode(),
                u.getPrimaryHostel() != null ? u.getPrimaryHostel().getId() : null,
                u.getPrimaryHostel() != null ? u.getPrimaryHostel().getName() : "",
                u.getRequestedRoomNo() != null ? u.getRequestedRoomNo() : "",
                u.getRequestedBranch() != null ? u.getRequestedBranch() : "",
                u.getRequestedYearSem() != null ? u.getRequestedYearSem() : "",
                u.getContact(),
                u.getClubName() != null ? u.getClubName() : "",
                u.getApprovalStatus(),
                u.getCreatedAt(),
                u.getApprovedAt()
        );
    }

    private AdminDtos.SystemSettingsDto toSettingsDto(SystemSettings s) {
        return new AdminDtos.SystemSettingsDto(
                s.getLateEntryMonthlyLimit(),
                s.getCurfewHour(),
                s.getCurfewMinute(),
                s.getGraceMinutes(),
                s.isPushNotificationsEnabled(),
                s.isMaintenanceMode()
        );
    }
}
