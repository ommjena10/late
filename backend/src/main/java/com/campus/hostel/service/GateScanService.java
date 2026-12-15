package com.campus.hostel.service;

import com.campus.hostel.dto.GateScanResponse;
import com.campus.hostel.entity.*;
import com.campus.hostel.repository.GateLogRepository;
import com.campus.hostel.repository.HostelRepository;
import com.campus.hostel.repository.LatePermissionRepository;
import com.campus.hostel.repository.StudentRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.ZoneId;
import java.time.ZonedDateTime;
import java.util.Optional;

@Service
@RequiredArgsConstructor
public class GateScanService {

    private final StudentRepository studentRepo;
    private final HostelRepository hostelRepo;
    private final LatePermissionRepository permissionRepo;
    private final GateLogRepository gateLogRepo;

    private static final ZoneId IST = ZoneId.of("Asia/Kolkata");
    private static final LocalTime DEFAULT_CURFEW = LocalTime.of(21, 5); // 9:05 PM IST

    @Transactional
    public GateScanResponse processScan(String regdNo, String guardRemark, AppUser guard) {
        String normalizedRegd = regdNo.trim().toUpperCase();
        Student student = studentRepo.findById(normalizedRegd)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Student not found: " + normalizedRegd));

        ZonedDateTime nowIst = ZonedDateTime.now(IST);
        LocalTime currentTime = nowIst.toLocalTime();
        LocalTime cutoff = hostelRepo.findByHostelNoIgnoreCase(student.getHostelNo())
                .map(Hostel::getCurfewTime)
                .orElse(DEFAULT_CURFEW);

        // Only late entries after curfew (9:05 PM IST) are recorded
        if (!currentTime.isAfter(cutoff)) {
            return GateScanResponse.notLate(student, nowIst);
        }

        if (student.isBlocked()) {
            GateLog blockedLog = GateLog.builder()
                    .student(student)
                    .scannedBy(guard)
                    .entryTime(nowIst.toOffsetDateTime())
                    .status(EntryStatus.BLOCKED)
                    .guardRemark(guardRemark != null ? guardRemark : student.getBlockReason())
                    .wardenReviewed(false)
                    .build();
            gateLogRepo.save(blockedLog);
            return GateScanResponse.from(student, blockedLog, null);
        }

        LocalDate today = nowIst.toLocalDate();
        Optional<LatePermission> activePermission = permissionRepo
                .findFirstByStudent_RegdNoAndValidDateAndStatusAndUsedFalseAndValidUntilGreaterThanEqualOrderByCreatedAtDesc(
                        student.getRegdNo(),
                        today,
                        PermissionStatus.APPROVED,
                        currentTime
                );

        EntryStatus status;
        LatePermission matchedPermission = null;

        if (activePermission.isPresent()) {
            status = EntryStatus.APPROVED_LATE;
            matchedPermission = activePermission.get();
            matchedPermission.setUsed(true);
            permissionRepo.save(matchedPermission);
        } else {
            status = EntryStatus.UNAPPROVED_LATE;
            student.setLateStrikeCount(student.getLateStrikeCount() + 1);
            studentRepo.save(student);
        }

        GateLog log = GateLog.builder()
                .student(student)
                .scannedBy(guard)
                .permission(matchedPermission)
                .entryTime(nowIst.toOffsetDateTime())
                .status(status)
                .guardRemark(guardRemark)
                .wardenReviewed(status != EntryStatus.UNAPPROVED_LATE)
                .build();

        gateLogRepo.save(log);
        return GateScanResponse.from(student, log, matchedPermission);
    }
}
