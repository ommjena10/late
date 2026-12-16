package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.MovementStatus;
import com.campus.hostel.domain.enums.ResidenceType;

import java.time.Instant;
import java.util.UUID;

public final class StudentDtos {
    private StudentDtos() {}

    public record StudentDto(
            UUID id,
            UUID userId,
            String registrationNumber,
            String name,
            Long hostelId,
            String hostelName,
            String blockLabel,
            String roomNumber,
            String department,
            String yearSemester,
            String section,
            String contact,
            ResidenceType residenceType,
            MovementStatus movementStatus,
            boolean outside,
            int lateStrikeCount,
            boolean flagged,
            String flagReason,
            boolean active,
            int lateEntriesUsedThisMonth,
            int lateEntriesLimit,
            int lateEntriesRemaining,
            String expectedLateTimeToday,
            AttendanceDtos.AttendanceTotalsDto attendance7Days
    ) {}

    public record BarcodePassDto(
            UUID studentId,
            String registrationNumber,
            String studentName,
            String hostelName,
            String roomNumber,
            String token,
            String signature,
            String qrPayload,
            Instant issuedAt
    ) {}
}
