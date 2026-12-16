package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.domain.enums.CrossHostelStatus;
import com.campus.hostel.domain.enums.DelegationStatus;
import jakarta.validation.constraints.Max;
import jakarta.validation.constraints.Min;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public final class DelegationDtos {
    private DelegationDtos() {}

    public record CreateDelegationRequest(
            UUID primaryWardenId,
            @NotNull(message = "Acting warden is required")
            UUID actingWardenId,
            Long hostelId,
            @NotNull(message = "Start date is required")
            LocalDate startDate,
            @NotNull(message = "End date is required")
            LocalDate endDate,
            String reason,
            boolean requireApproval
    ) {}

    public record DelegationDto(
            UUID id,
            Long hostelId,
            String hostelName,
            UUID primaryWardenId,
            String primaryWardenName,
            UUID actingWardenId,
            String actingWardenName,
            LocalDate startDate,
            LocalDate endDate,
            String reason,
            DelegationStatus status,
            Instant createdAt
    ) {}

    public record CoverSuggestionDto(
            UUID userId,
            String code,
            String name,
            Long hostelId,
            String hostelName,
            String blockLabel,
            int blockDistance,
            long pendingRequests
    ) {}

    public record CreateCrossHostelRequest(
            Long targetHostelId,
            String targetHostelName,
            @NotNull(message = "Requested scope is required")
            CrossHostelScope scope,
            @Min(1) @Max(30) int days,
            @NotBlank(message = "Reason is required")
            String reason
    ) {}

    public record CrossHostelAccessDto(
            UUID id,
            UUID requesterId,
            String requesterName,
            String requesterHostel,
            Long targetHostelId,
            String targetHostelName,
            CrossHostelScope scope,
            int days,
            String reason,
            CrossHostelStatus status,
            boolean active,
            Instant expiresAt,
            Instant createdAt
    ) {}

    public record CrossHostelDataDto(
            CrossHostelAccessDto request,
            List<StudentDtos.StudentDto> roster,
            List<GateDtos.GateEventDto> gateLogs,
            List<RequestDtos.UnifiedRequestDto> leaves,
            List<AttendanceDtos.AttendanceReportRowDto> attendanceSummary
    ) {}
}
