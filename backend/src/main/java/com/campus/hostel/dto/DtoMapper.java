package com.campus.hostel.dto;

import com.campus.hostel.entity.*;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.UUID;

public final class DtoMapper {

    private DtoMapper() {
    }

    public record UserSummary(
            UUID id,
            String name,
            String email,
            Role role,
            String assignedHostelNo,
            String regdNo,
            boolean active,
            OffsetDateTime createdAt
    ) {
        public static UserSummary from(AppUser user) {
            return new UserSummary(
                    user.getId(),
                    user.getName(),
                    user.getEmail(),
                    user.getRole(),
                    user.getAssignedHostelNo(),
                    user.getRegdNo(),
                    user.isActive(),
                    user.getCreatedAt()
            );
        }
    }

    public record PermissionResponse(
            UUID id,
            String studentRegdNo,
            String studentName,
            String hostelNo,
            String roomNo,
            LocalDate validDate,
            LocalTime validUntil,
            String reason,
            PermissionStatus status,
            boolean used,
            String reviewerNote,
            String grantedByName,
            OffsetDateTime createdAt
    ) {
        public static PermissionResponse from(LatePermission p) {
            return new PermissionResponse(
                    p.getId(),
                    p.getStudent().getRegdNo(),
                    p.getStudent().getName(),
                    p.getStudent().getHostelNo(),
                    p.getStudent().getRoomNo(),
                    p.getValidDate(),
                    p.getValidUntil(),
                    p.getReason(),
                    p.getStatus(),
                    p.isUsed(),
                    p.getReviewerNote(),
                    p.getGrantedBy() != null ? p.getGrantedBy().getName() : null,
                    p.getCreatedAt()
            );
        }
    }

    public record GateLogResponse(
            UUID id,
            String regdNo,
            String studentName,
            String phoneNo,
            String hostelNo,
            String roomNo,
            int lateStrikeCount,
            EntryStatus status,
            String guardRemark,
            String permissionReason,
            boolean wardenReviewed,
            String wardenNote,
            OffsetDateTime entryTime
    ) {
        public static GateLogResponse from(GateLog log) {
            Student s = log.getStudent();
            return new GateLogResponse(
                    log.getId(),
                    s.getRegdNo(),
                    s.getName(),
                    s.getPhoneNo(),
                    s.getHostelNo(),
                    s.getRoomNo(),
                    s.getLateStrikeCount(),
                    log.getStatus(),
                    log.getGuardRemark(),
                    log.getPermission() != null ? log.getPermission().getReason() : null,
                    log.isWardenReviewed(),
                    log.getWardenNote(),
                    log.getEntryTime()
            );
        }
    }
}
