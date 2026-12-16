package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.AppPermissionType;
import com.campus.hostel.domain.enums.ApprovalStatus;
import com.campus.hostel.domain.enums.NotificationKind;
import com.campus.hostel.domain.enums.RoleName;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class AdminDtos {
    private AdminDtos() {}

    public record RegistrationDto(
            UUID id,
            RoleName role,
            String name,
            String code,
            Long hostelId,
            String hostelName,
            String room,
            String branch,
            String yearSem,
            String contact,
            String clubName,
            ApprovalStatus status,
            Instant submittedAt,
            Instant decidedAt
    ) {}

    public record AssignRoleRequest(@NotNull RoleName role) {}

    public record UpdatePermissionRequest(@NotNull AppPermissionType permission, boolean granted) {}

    public record UpdateActiveRequest(boolean active) {}

    public record SystemSettingsDto(
            int lateEntryMonthlyLimit,
            int curfewHour,
            int curfewMinute,
            int graceMinutes,
            boolean pushNotificationsEnabled,
            boolean maintenanceMode
    ) {}

    public record UpdateSettingsRequest(
            @Min(1) @Max(15) Integer lateEntryMonthlyLimit,
            @Min(0) @Max(23) Integer curfewHour,
            @Min(0) @Max(59) Integer curfewMinute,
            @Min(0) @Max(60) Integer graceMinutes,
            Boolean pushNotificationsEnabled,
            Boolean maintenanceMode
    ) {}

    public record JwtStatusDto(
            String activeKeyId,
            int keyVersion,
            Instant createdAt
    ) {}

    public record AuditLogDto(
            Long id,
            String actorName,
            String actorEmail,
            UUID onBehalfOfId,
            String onBehalfOfName,
            String action,
            String entityType,
            String entityId,
            String reason,
            String beforeValue,
            String afterValue,
            Instant createdAt
    ) {}

    public record NotificationDto(
            UUID id,
            String recipientKey,
            String title,
            String body,
            NotificationKind kind,
            boolean read,
            Instant createdAt
    ) {}

    public record EmergencyAlertRequest(
            @NotBlank String title,
            @NotBlank String message,
            Long hostelId
    ) {}

    public record ReportsOverviewDto(
            long permissionsPending,
            long permissionsApproved,
            long permissionsRejected,
            long lateEntriesThisMonth,
            long lateEntriesApproved,
            long lateEntriesPending,
            long totalGateScansToday,
            long pendingRegistrations,
            List<HostelDtos.HostelDto> hostels,
            List<NotificationDto> alerts
    ) {}
}
