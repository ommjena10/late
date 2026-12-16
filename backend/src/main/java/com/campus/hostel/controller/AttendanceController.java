package com.campus.hostel.controller;

import com.campus.hostel.domain.entity.User;
import com.campus.hostel.dto.AttendanceDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.AttendanceService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/api/v1/attendance")
@RequiredArgsConstructor
public class AttendanceController {

    private final AttendanceService attendanceService;
    private final AccessControlService accessControlService;

    @PostMapping("/sessions")
    public ResponseEntity<AttendanceDtos.AttendanceSessionResponse> createOrGetSession(
            @Valid @RequestBody AttendanceDtos.CreateSessionRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(attendanceService.getOrCreateSession(
                actor, request.hostelId(), request.hostelName(), request.date()));
    }

    @PostMapping("/records")
    public ResponseEntity<Map<String, Integer>> saveRecords(
            @Valid @RequestBody AttendanceDtos.SaveAttendanceRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        int saved = attendanceService.saveRecords(actor, request);
        return ResponseEntity.ok(Map.of("saved", saved));
    }

    @GetMapping("/hostel")
    public ResponseEntity<AttendanceDtos.AttendanceSessionResponse> getForHostel(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(required = false) String hostelName,
            @RequestParam(required = false) LocalDate date) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(attendanceService.getOrCreateSession(actor, hostelId, hostelName, date));
    }

    @GetMapping("/reports")
    public ResponseEntity<List<AttendanceDtos.AttendanceReportRowDto>> reports(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(defaultValue = "room") String view,
            @RequestParam(required = false) LocalDate from,
            @RequestParam(required = false) LocalDate to) {
        User actor = accessControlService.requireCurrentUserEntity();
        LocalDate end = to != null ? to : LocalDate.now();
        LocalDate start = from != null ? from : end.minusDays(6);
        return ResponseEntity.ok(attendanceService.report(actor, hostelId, view, start, end));
    }

    @GetMapping("/reports/export")
    public ResponseEntity<String> exportReport(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(defaultValue = "room") String view,
            @RequestParam(required = false) LocalDate from,
            @RequestParam(required = false) LocalDate to) {
        User actor = accessControlService.requireCurrentUserEntity();
        LocalDate end = to != null ? to : LocalDate.now();
        LocalDate start = from != null ? from : end.minusDays(6);
        String csv = attendanceService.exportReportCsv(actor, hostelId, view, start, end);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=attendance-report.csv")
                .contentType(MediaType.parseMediaType("text/csv"))
                .body(csv);
    }

    public record BulkUploadJson(Long hostelId, String hostelName, LocalDate date, List<AttendanceDtos.AttendanceMarkItem> rows) {}

    @PostMapping("/bulk-upload")
    public ResponseEntity<AttendanceDtos.AttendanceBulkUploadResponse> bulkUpload(
            @RequestBody BulkUploadJson request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(attendanceService.bulkUpload(
                actor, request.hostelId(), request.hostelName(), request.date(), request.rows()));
    }
}
