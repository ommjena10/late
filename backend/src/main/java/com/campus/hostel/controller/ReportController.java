package com.campus.hostel.controller;

import com.campus.hostel.domain.entity.User;
import com.campus.hostel.dto.AdminDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.AdminService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@RestController
@RequestMapping("/api/v1/reports")
@RequiredArgsConstructor
public class ReportController {

    private final AdminService adminService;
    private final AccessControlService accessControlService;

    @GetMapping("/overview")
    public ResponseEntity<AdminDtos.ReportsOverviewDto> overview() {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.reportsOverview(actor));
    }

    @GetMapping("/export")
    public ResponseEntity<String> export() {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=hostel_reports.csv")
                .contentType(MediaType.parseMediaType("text/csv"))
                .body(adminService.exportReportsCsv(actor));
    }
}
