package com.campus.hostel.controller;

import com.campus.hostel.dto.ApiResponse;
import com.campus.hostel.dto.DtoMapper.GateLogResponse;
import com.campus.hostel.dto.DtoMapper.PermissionResponse;
import com.campus.hostel.entity.*;
import com.campus.hostel.repository.GateLogRepository;
import com.campus.hostel.repository.LatePermissionRepository;
import com.campus.hostel.repository.StudentRepository;
import com.campus.hostel.service.AuditLogService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotNull;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDate;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/affairs")
@PreAuthorize("hasAnyRole('STUDENT_AFFAIRS', 'SUPER_ADMIN')")
@RequiredArgsConstructor
public class AffairsController {

    private static final ZoneId IST = ZoneId.of("Asia/Kolkata");

    private final GateLogRepository gateLogRepository;
    private final StudentRepository studentRepository;
    private final LatePermissionRepository permissionRepository;
    private final AuditLogService auditLogService;

    public record RequestDecision(@NotNull Boolean approved, String note) {}

    @GetMapping("/logs")
    public ResponseEntity<ApiResponse<List<GateLogResponse>>> getAllLogs(
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date,
            @RequestParam(required = false) EntryStatus status,
            @RequestParam(required = false) String hostelNo,
            @RequestParam(required = false) String regdNo
    ) {
        OffsetDateTime fromTime = date != null ? date.atStartOfDay(IST).toOffsetDateTime() : null;
        OffsetDateTime toTime = date != null ? date.plusDays(1).atStartOfDay(IST).toOffsetDateTime() : null;

        String cleanHostel = (hostelNo != null && !hostelNo.isBlank()) ? hostelNo.trim() : null;
        String cleanRegd = (regdNo != null && !regdNo.isBlank()) ? regdNo.trim() : null;

        List<GateLogResponse> logs = gateLogRepository
                .searchLogs(cleanHostel, status, cleanRegd, fromTime, toTime)
                .stream()
                .map(GateLogResponse::from)
                .toList();

        return ResponseEntity.ok(ApiResponse.ok("Campus-wide late-entry logs", logs));
    }

    @GetMapping("/repeat-offenders")
    public ResponseEntity<ApiResponse<List<Student>>> getRepeatOffenders(
            @RequestParam(defaultValue = "3") int minStrikes
    ) {
        List<Student> offenders = studentRepository
                .findByLateStrikeCountGreaterThanEqualOrderByLateStrikeCountDesc(minStrikes);
        return ResponseEntity.ok(ApiResponse.ok("Repeat offenders (strikes >= " + minStrikes + ")", offenders));
    }

    @GetMapping("/requests")
    public ResponseEntity<ApiResponse<List<PermissionResponse>>> getPendingRequests() {
        List<PermissionResponse> list = permissionRepository
                .findByStatusOrderByCreatedAtDesc(PermissionStatus.PENDING)
                .stream()
                .map(PermissionResponse::from)
                .toList();
        return ResponseEntity.ok(ApiResponse.ok("Pending late-entry requests", list));
    }

    @PatchMapping("/requests/{id}/decision")
    @Transactional
    public ResponseEntity<ApiResponse<PermissionResponse>> decideRequest(
            @PathVariable UUID id,
            @Valid @RequestBody RequestDecision req,
            @AuthenticationPrincipal AppUser actor
    ) {
        LatePermission permission = permissionRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Permission request not found"));

        permission.setStatus(req.approved() ? PermissionStatus.APPROVED : PermissionStatus.REJECTED);
        permission.setGrantedBy(actor);
        permission.setReviewerNote(req.note());

        LatePermission saved = permissionRepository.save(permission);
        auditLogService.log(actor, "AFFAIRS_PERMISSION_DECIDED", "id=" + id + ", status=" + saved.getStatus());
        return ResponseEntity.ok(ApiResponse.ok("Late-entry request updated", PermissionResponse.from(saved)));
    }
}
