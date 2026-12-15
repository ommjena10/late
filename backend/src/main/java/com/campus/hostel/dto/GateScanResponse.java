package com.campus.hostel.dto;

import com.campus.hostel.entity.GateLog;
import com.campus.hostel.entity.LatePermission;
import com.campus.hostel.entity.Student;

import java.time.OffsetDateTime;
import java.time.ZonedDateTime;
import java.util.UUID;

public record GateScanResponse(
        UUID logId,
        boolean lateEntryRecorded,
        boolean allowed,
        String status,
        String regdNo,
        String name,
        String phoneNo,
        String hostelNo,
        String roomNo,
        int lateStrikeCount,
        String permissionReason,
        String blockReason,
        OffsetDateTime entryTime
) {
    public static GateScanResponse notLate(Student student, ZonedDateTime nowIst) {
        return new GateScanResponse(
                null,
                false,
                true,
                "NOT_LATE",
                student.getRegdNo(),
                student.getName(),
                student.getPhoneNo(),
                student.getHostelNo(),
                student.getRoomNo(),
                student.getLateStrikeCount(),
                null,
                null,
                nowIst.toOffsetDateTime()
        );
    }

    public static GateScanResponse from(Student student, GateLog log, LatePermission permission) {
        boolean isAllowed = log.getStatus() != com.campus.hostel.entity.EntryStatus.BLOCKED;
        return new GateScanResponse(
                log.getId(),
                true,
                isAllowed,
                log.getStatus().name(),
                student.getRegdNo(),
                student.getName(),
                student.getPhoneNo(),
                student.getHostelNo(),
                student.getRoomNo(),
                student.getLateStrikeCount(),
                permission != null ? permission.getReason() : null,
                student.isBlocked() ? student.getBlockReason() : null,
                log.getEntryTime()
        );
    }
}
