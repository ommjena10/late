package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.PermissionType;
import com.campus.hostel.domain.enums.RequestStatus;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.util.UUID;

public final class RequestDtos {
    private RequestDtos() {}

    public record CreatePermissionRequest(
            @NotNull(message = "Request type is required")
            PermissionType type,
            @NotNull(message = "From date is required")
            LocalDate fromDate,
            @NotNull(message = "To date is required")
            LocalDate toDate,
            LocalTime departureTime,
            LocalTime expectedReturnTime,
            @NotBlank(message = "Reason is required")
            @Size(min = 8, message = "Please write the reason (at least 8 characters)")
            String reason
    ) {}

    public record CreateLateEntryRequest(
            @NotNull(message = "Request date is required")
            LocalDate requestDate,
            @NotNull(message = "Expected arrival time is required")
            LocalTime expectedReturnTime,
            String expectedReturnLabel,
            @NotBlank(message = "Reason is required")
            @Size(min = 8, message = "Please write the reason (at least 8 characters)")
            String reason,
            boolean emergencyOverride,
            String overrideReason
    ) {}

    public record DecisionRequest(
            String note,
            boolean emergencyOverride,
            String overrideReason
    ) {}

    public record UnifiedRequestDto(
            UUID id,
            String category,
            String requestType,
            UUID studentId,
            UUID studentUserId,
            String studentCode,
            String studentName,
            Long hostelId,
            String hostelName,
            String blockLabel,
            String roomNumber,
            String branch,
            String yearSem,
            LocalDate fromDate,
            LocalDate toDate,
            String arrivalTime,
            String reason,
            RequestStatus status,
            boolean emergencyOverride,
            String decidedBy,
            String decisionNote,
            int usedThisMonth,
            int monthlyLimit,
            boolean arrivedToday,
            Instant createdAt,
            Instant reviewedAt
    ) {}

    public record LateEntryQuotaDto(
            int year,
            int month,
            int approvedCount,
            int overrideCount,
            int limit,
            int remaining
    ) {}
}
