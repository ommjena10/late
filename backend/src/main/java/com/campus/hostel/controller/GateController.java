package com.campus.hostel.controller;

import com.campus.hostel.dto.ApiResponse;
import com.campus.hostel.dto.DtoMapper.GateLogResponse;
import com.campus.hostel.dto.GateScanResponse;
import com.campus.hostel.entity.AppUser;
import com.campus.hostel.repository.GateLogRepository;
import com.campus.hostel.service.GateScanService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/gate")
@PreAuthorize("hasRole('GATE_GUARD')")
@RequiredArgsConstructor
public class GateController {

    private final GateScanService gateScanService;
    private final GateLogRepository gateLogRepository;

    public record GateScanRequest(
            @NotBlank(message = "regdNo is required") String regdNo,
            String guardRemark
    ) {}

    @PostMapping("/scan")
    public ResponseEntity<ApiResponse<GateScanResponse>> scanStudent(
            @Valid @RequestBody GateScanRequest req,
            @AuthenticationPrincipal AppUser guard
    ) {
        GateScanResponse response = gateScanService.processScan(req.regdNo(), req.guardRemark(), guard);
        String msg = response.lateEntryRecorded() ? "Late entry recorded" : "On-time entry (not logged)";
        return ResponseEntity.ok(ApiResponse.ok(msg, response));
    }

    @GetMapping("/recent")
    public ResponseEntity<ApiResponse<List<GateLogResponse>>> recentScans(
            @AuthenticationPrincipal AppUser guard
    ) {
        List<GateLogResponse> logs = gateLogRepository
                .findTop50ByScannedBy_IdOrderByEntryTimeDesc(guard.getId())
                .stream()
                .map(GateLogResponse::from)
                .toList();
        return ResponseEntity.ok(ApiResponse.ok("Recent gate scans", logs));
    }
}
