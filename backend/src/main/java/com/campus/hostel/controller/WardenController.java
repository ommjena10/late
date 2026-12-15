package com.campus.hostel.controller;

import com.campus.hostel.dto.ApiResponse;
import com.campus.hostel.dto.DtoMapper.GateLogResponse;
import com.campus.hostel.dto.DtoMapper.PermissionResponse;
import com.campus.hostel.entity.AppUser;
import com.campus.hostel.entity.EntryStatus;
import com.campus.hostel.entity.GateLog;
import com.campus.hostel.entity.PermissionStatus;
import com.campus.hostel.repository.GateLogRepository;
import com.campus.hostel.repository.LatePermissionRepository;
import com.campus.hostel.service.AuditLogService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/warden")
@PreAuthorize("hasRole('HOSTEL_WARDEN')")
@RequiredArgsConstructor
public class WardenController {

    private final GateLogRepository gateLogRepository;
    private final LatePermissionRepository permissionRepository;
    private final AuditLogService auditLogService;

    public record ReviewLogRequest(String wardenNote) {}

    public record WardenDashboardResponse(
            String hostelNo,
            int unreviewedLateCount,
            int pendingRequestCount,
            List<GateLogResponse> recentLogs,
            List<PermissionResponse> pendingRequests
    ) {}

    @GetMapping("/dashboard")
    public ResponseEntity<ApiResponse<WardenDashboardResponse>> dashboard(
            @AuthenticationPrincipal AppUser warden
    ) {
        String hostelNo = requireAssignedHostel(warden);
        List<GateLogResponse> recentLogs = gateLogRepository
                .findTop50ByStudent_HostelNoIgnoreCaseOrderByEntryTimeDesc(hostelNo)
                .stream()
                .map(GateLogResponse::from)
                .toList();

        int unreviewedCount = gateLogRepository
                .findByStudent_HostelNoIgnoreCaseAndStatusAndWardenReviewedOrderByEntryTimeDesc(
                        hostelNo, EntryStatus.UNAPPROVED_LATE, false)
                .size();

        List<PermissionResponse> pendingRequests = permissionRepository
                .findByStudent_HostelNoIgnoreCaseAndStatusOrderByCreatedAtDesc(hostelNo, PermissionStatus.PENDING)
                .stream()
                .map(PermissionResponse::from)
                .toList();

        return ResponseEntity.ok(ApiResponse.ok(
                "Hostel dashboard loaded",
                new WardenDashboardResponse(hostelNo, unreviewedCount, pendingRequests.size(), recentLogs, pendingRequests)
        ));
    }

    @GetMapping("/logs")
    public ResponseEntity<ApiResponse<List<GateLogResponse>>> getHostelLogs(
            @RequestParam(defaultValue = "true") boolean unreviewedOnly,
            @AuthenticationPrincipal AppUser warden
    ) {
        String hostelNo = requireAssignedHostel(warden);
        List<GateLog> logs = unreviewedOnly
                ? gateLogRepository.findByStudent_HostelNoIgnoreCaseAndStatusAndWardenReviewedOrderByEntryTimeDesc(
                        hostelNo, EntryStatus.UNAPPROVED_LATE, false)
                : gateLogRepository.findTop50ByStudent_HostelNoIgnoreCaseOrderByEntryTimeDesc(hostelNo);

        return ResponseEntity.ok(ApiResponse.ok("Hostel late-entry logs", logs.stream().map(GateLogResponse::from).toList()));
    }

    @GetMapping("/requests")
    public ResponseEntity<ApiResponse<List<PermissionResponse>>> getHostelRequests(
            @AuthenticationPrincipal AppUser warden
    ) {
        String hostelNo = requireAssignedHostel(warden);
        List<PermissionResponse> requests = permissionRepository
                .findByStudent_HostelNoIgnoreCaseAndStatusOrderByCreatedAtDesc(hostelNo, PermissionStatus.PENDING)
                .stream()
                .map(PermissionResponse::from)
                .toList();
        return ResponseEntity.ok(ApiResponse.ok("Hostel pending requests", requests));
    }

    @PatchMapping("/logs/{id}/review")
    @Transactional
    public ResponseEntity<ApiResponse<GateLogResponse>> reviewLog(
            @PathVariable UUID id,
            @RequestBody(required = false) ReviewLogRequest req,
            @AuthenticationPrincipal AppUser warden
    ) {
        String hostelNo = requireAssignedHostel(warden);
        GateLog log = gateLogRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Gate log not found"));

        if (!hostelNo.equalsIgnoreCase(log.getStudent().getHostelNo())) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Log belongs to a different hostel");
        }

        log.setWardenReviewed(true);
        if (req != null && req.wardenNote() != null) {
            log.setWardenNote(req.wardenNote().trim());
        }

        GateLog saved = gateLogRepository.save(log);
        auditLogService.log(warden, "WARDEN_LOG_REVIEWED", "logId=" + id + ", hostelNo=" + hostelNo);
        return ResponseEntity.ok(ApiResponse.ok("Gate log marked reviewed", GateLogResponse.from(saved)));
    }

    private String requireAssignedHostel(AppUser warden) {
        if (warden.getAssignedHostelNo() == null || warden.getAssignedHostelNo().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "No hostel assigned to this warden account");
        }
        return warden.getAssignedHostelNo().trim();
    }
}
