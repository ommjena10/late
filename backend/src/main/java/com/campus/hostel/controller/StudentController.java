package com.campus.hostel.controller;

import com.campus.hostel.common.CursorPageResponse;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.dto.AttendanceDtos;
import com.campus.hostel.dto.StudentDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.StudentService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/students")
@RequiredArgsConstructor
public class StudentController {

    private final StudentService studentService;
    private final AccessControlService accessControlService;

    @GetMapping("/me")
    public ResponseEntity<StudentDtos.StudentDto> me() {
        User user = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(studentService.getMyProfile(user));
    }

    @GetMapping("/me/barcode")
    public ResponseEntity<StudentDtos.BarcodePassDto> myBarcode() {
        User user = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(studentService.getMyBarcode(user));
    }

    @GetMapping("/me/attendance")
    public ResponseEntity<Map<String, Object>> myAttendance(
            @RequestParam(required = false) LocalDate from,
            @RequestParam(required = false) LocalDate to) {
        User user = accessControlService.requireCurrentUserEntity();
        AttendanceDtos.AttendanceTotalsDto summary = studentService.getMyAttendanceSummary(user, from, to);
        List<AttendanceDtos.AttendanceRecordDto> records = studentService.getMyAttendanceRecords(user, from, to);
        return ResponseEntity.ok(Map.of("summary", summary, "records", records));
    }

    @GetMapping
    public ResponseEntity<PagedResponse<StudentDtos.StudentDto>> search(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        int safeSize = Math.min(Math.max(size, 1), 200);
        return ResponseEntity.ok(studentService.search(actor, hostelId, q, PageRequest.of(page, safeSize)));
    }

    @GetMapping("/cursor")
    public ResponseEntity<CursorPageResponse<StudentDtos.StudentDto>> searchCursor(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(required = false) String cursor,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(studentService.searchCursor(actor, hostelId, q, cursor, size));
    }

    @GetMapping("/{id}")
    public ResponseEntity<StudentDtos.StudentDto> getById(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(studentService.getById(actor, id));
    }
}
