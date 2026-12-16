package com.campus.hostel.security;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.entity.UserPermission;
import com.campus.hostel.domain.entity.WardenDelegation;
import com.campus.hostel.domain.enums.AppPermissionType;
import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.domain.enums.CrossHostelStatus;
import com.campus.hostel.domain.enums.RoleName;
import com.campus.hostel.repository.*;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.*;

@Service
@RequiredArgsConstructor
public class AccessControlService {

    private static final Set<AppPermissionType> ADMIN_DEFAULTS = EnumSet.of(
            AppPermissionType.APPROVE_REGISTRATIONS,
            AppPermissionType.UPLOAD_STUDENTS,
            AppPermissionType.APPROVE_LATE_ENTRIES,
            AppPermissionType.VIEW_REPORTS
    );

    private final UserPermissionRepository userPermissionRepository;
    private final WardenDelegationRepository delegationRepository;
    private final CrossHostelAccessRepository crossHostelRepository;
    private final UserRepository userRepository;

    @Transactional(readOnly = true)
    public User requireCurrentUserEntity() {
        UUID userId = SecurityUtils.currentUserId();
        return userRepository.findByIdWithHostel(userId)
                .orElseThrow(() -> ApiException.unauthorized("User not found"));
    }

    @Transactional(readOnly = true)
    public Set<AppPermissionType> effectivePermissions(User user) {
        if (!user.isActive() || user.getSoftDeletedAt() != null) {
            return EnumSet.noneOf(AppPermissionType.class);
        }
        if (user.getPrimaryRole() == RoleName.SUPER_ADMIN) {
            return EnumSet.allOf(AppPermissionType.class);
        }
        EnumSet<AppPermissionType> perms = EnumSet.noneOf(AppPermissionType.class);
        if (user.getPrimaryRole() == RoleName.STUDENT_AFFAIRS) {
            perms.addAll(ADMIN_DEFAULTS);
        }
        for (UserPermission up : userPermissionRepository.findByUserId(user.getId())) {
            perms.add(up.getPermissionCode());
        }
        return perms;
    }

    @Transactional(readOnly = true)
    public boolean hasPermission(User user, AppPermissionType perm) {
        return effectivePermissions(user).contains(perm);
    }

    public void requirePermission(User user, AppPermissionType perm) {
        if (!hasPermission(user, perm)) {
            throw ApiException.forbidden("Missing required permission: " + perm.name());
        }
    }

    public void requireSuperAdmin(User user) {
        if (user.getPrimaryRole() != RoleName.SUPER_ADMIN) {
            throw ApiException.forbidden("Super Admin access required");
        }
    }

    /**
     * Hostels a warden manages on the given date:
     * - their own primary hostel (unless currently absent via an approved delegation)
     * - plus any hostel where they are actively acting as a cover warden on that date.
     */
    @Transactional(readOnly = true)
    public List<Long> managedHostelIds(User user, LocalDate onDate) {
        if (user.getPrimaryRole() != RoleName.HOSTEL_WARDEN) {
            return user.getPrimaryHostel() != null
                    ? List.of(user.getPrimaryHostel().getId())
                    : List.of();
        }
        List<WardenDelegation> activeDelegations = delegationRepository.findActiveOnDate(onDate);
        boolean isAbsent = activeDelegations.stream()
                .anyMatch(d -> d.getPrimaryWarden().getId().equals(user.getId()));

        List<Long> managed = new ArrayList<>();
        if (!isAbsent && user.getPrimaryHostel() != null) {
            managed.add(user.getPrimaryHostel().getId());
        }
        for (WardenDelegation d : activeDelegations) {
            if (d.getActingWarden().getId().equals(user.getId()) && !managed.contains(d.getHostel().getId())) {
                managed.add(d.getHostel().getId());
            }
        }
        return managed;
    }

    @Transactional(readOnly = true)
    public boolean canManageHostel(User user, Long hostelId, LocalDate onDate) {
        if (user.getPrimaryRole() == RoleName.SUPER_ADMIN) {
            return true;
        }
        if (user.getPrimaryRole() != RoleName.HOSTEL_WARDEN) {
            return false;
        }
        return managedHostelIds(user, onDate).contains(hostelId);
    }

    @Transactional(readOnly = true)
    public boolean canAccessHostelScope(User user, Long hostelId, CrossHostelScope scope) {
        RoleName role = user.getPrimaryRole();
        if (role == RoleName.SUPER_ADMIN || role == RoleName.STUDENT_AFFAIRS) {
            return true;
        }
        if (role == RoleName.HOSTEL_WARDEN) {
            if (canManageHostel(user, hostelId, LocalDate.now())) {
                return true;
            }
            return crossHostelRepository.existsByRequesterIdAndTargetHostelIdAndScopeAndStatusAndExpiresAtAfter(
                    user.getId(), hostelId, scope, CrossHostelStatus.APPROVED, Instant.now());
        }
        return user.getPrimaryHostel() != null && user.getPrimaryHostel().getId().equals(hostelId);
    }

    public record HostelScope(boolean allHostels, List<Long> hostelIds) {}

    @Transactional(readOnly = true)
    public HostelScope resolveHostelScope(User actor, Long requestedHostelId, CrossHostelScope scope) {
        RoleName role = actor.getPrimaryRole();
        if (role == RoleName.SUPER_ADMIN || role == RoleName.STUDENT_AFFAIRS) {
            return requestedHostelId == null
                    ? new HostelScope(true, List.of(-1L))
                    : new HostelScope(false, List.of(requestedHostelId));
        }
        if (role == RoleName.HOSTEL_WARDEN) {
            if (requestedHostelId == null) {
                List<Long> managed = managedHostelIds(actor, LocalDate.now());
                if (managed.isEmpty()) {
                    throw ApiException.forbidden("You are not currently managing any hostel");
                }
                return new HostelScope(false, managed);
            }
            if (!canAccessHostelScope(actor, requestedHostelId, scope)) {
                throw ApiException.forbidden("Hostel access denied");
            }
            return new HostelScope(false, List.of(requestedHostelId));
        }
        if (actor.getPrimaryHostel() == null) {
            throw ApiException.forbidden("No hostel assigned");
        }
        if (requestedHostelId != null && !actor.getPrimaryHostel().getId().equals(requestedHostelId)) {
            throw ApiException.forbidden("Hostel access denied");
        }
        return new HostelScope(false, List.of(actor.getPrimaryHostel().getId()));
    }

    @Transactional(readOnly = true)
    public boolean canAccessHostel(Long hostelId, String scopeName) {
        User actor = requireCurrentUserEntity();
        CrossHostelScope scope = CrossHostelScope.valueOf(scopeName);
        return canAccessHostelScope(actor, hostelId, scope);
    }

    @Transactional(readOnly = true)
    public Optional<WardenDelegation> findActiveDelegationForActor(User actor, Long hostelId) {
        if (actor == null || hostelId == null) {
            return Optional.empty();
        }
        return delegationRepository.findActiveOnDate(LocalDate.now()).stream()
                .filter(d -> d.getHostel().getId().equals(hostelId)
                        && d.getActingWarden().getId().equals(actor.getId()))
                .findFirst();
    }

    @Transactional(readOnly = true)
    public boolean hasAnyCrossHostelAccess(User warden, Long targetHostelId) {
        if (canManageHostel(warden, targetHostelId, LocalDate.now())) {
            return true;
        }
        return crossHostelRepository.existsByRequesterIdAndTargetHostelIdAndStatusAndExpiresAtAfter(
                warden.getId(), targetHostelId, CrossHostelStatus.APPROVED, Instant.now());
    }
}
