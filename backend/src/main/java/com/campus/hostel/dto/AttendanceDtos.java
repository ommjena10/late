package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.AttendanceStatus;
import jakarta.validation.constraints.NotEmpty;
import jakarta.validation.constraints.NotNull;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

public final class AttendanceDtos {
    private AttendanceDtos() {}

    public record AttendanceMarkItem(
            UUID studentId,
            String registrationNumber,
            @NotNull AttendanceStatus status,
            String remarks
    ) {}

    public record SaveAttendanceRequest(
            Long hostelId,
            String hostelName,
            @NotNull LocalDate date,
            @NotEmpty List<AttendanceMarkItem> marks,
            String correctionReason
    ) {}

    public record CreateSessionRequest(
            Long hostelId,
            String hostelName,
            @NotNull LocalDate date
    ) {}

    public record AttendanceRecordDto(
            UUID id,
            UUID studentId,
            String registrationNumber,
            String studentName,
            String roomNumber,
            LocalDate date,
            AttendanceStatus status,
            String remarks,
            Instant updatedAt
    ) {}

    public record AttendanceSessionResponse(
            Long hostelId,
            String hostelName,
            LocalDate date,
            boolean finalized,
            Map<UUID, AttendanceStatus> marksByStudentId,
            List<AttendanceRecordDto> records
    ) {}

    public record AttendanceTotalsDto(
            int present,
            int absent,
            int onLeave,
            int marked,
            double percent
    ) {}

    public record AttendanceReportRowDto(
            String key,
            String label,
            AttendanceTotalsDto totals
    ) {}

    public record AttendanceBulkUploadResponse(
            int imported,
            int failed,
            List<ImportDtos.ImportIssueDto> issues
    ) {}
}
