package com.campus.hostel.controller;

import com.campus.hostel.dto.ApiResponse;
import com.campus.hostel.dto.DtoMapper.PermissionResponse;
import com.campus.hostel.entity.AppUser;
import com.campus.hostel.entity.LatePermission;
import com.campus.hostel.entity.PermissionStatus;
import com.campus.hostel.entity.Student;
import com.campus.hostel.repository.LatePermissionRepository;
import com.campus.hostel.repository.StudentRepository;
import com.campus.hostel.service.AuditLogService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/permissions")
@RequiredArgsConstructor
public class PermissionController {

    private static final ZoneId IST = ZoneId.of("Asia/Kolkata");

    private final LatePermissionRepository permissionRepository;
    private final StudentRepository studentRepository;
    private final AuditLogService auditLogService;

    public record GrantPermissionRequest(
            String regdNo,
            List<String> regdNos,
            LocalDate validDate,
            @NotNull(message = "validUntil is required") LocalTime validUntil,
            @NotBlank(message = "reason is required") String reason
    ) {}

    public record StudentPermissionRequest(
            LocalDate validDate,
            @NotNull(message = "validUntil is required") LocalTime validUntil,
            @NotBlank(message = "reason is required") String reason
    ) {}

    public record DecisionRequest(
            @NotNull(message = "approved flag is required") Boolean approved,
            String note
    ) {}

    @PostMapping
    @PreAuthorize("hasAnyRole('STUDENT_COORDINATOR', 'STUDENT_AFFAIRS', 'SUPER_ADMIN')")
    @Transactional
    public ResponseEntity<ApiResponse<List<PermissionResponse>>> grantPermissions(
            @Valid @RequestBody GrantPermissionRequest req,
            @AuthenticationPrincipal AppUser coordinator
    ) {
        List<String> targets = new ArrayList<>();
        if (req.regdNos() != null) {
            targets.addAll(req.regdNos());
        }
        if (req.regdNo() != null && !req.regdNo().isBlank()) {
            targets.add(req.regdNo());
        }
        if (targets.isEmpty()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "Provide regdNo or regdNos");
        }

        LocalDate date = req.validDate() != null ? req.validDate() : LocalDate.now(IST);
        List<PermissionResponse> created = new ArrayList<>();

        for (String rawRegd : targets) {
            String regd = rawRegd.trim().toUpperCase();
            Student student = studentRepository.findById(regd)
                    .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Student not found: " + regd));

            LatePermission permission = LatePermission.builder()
                    .student(student)
                    .grantedBy(coordinator)
                    .validDate(date)
                    .validUntil(req.validUntil())
                    .reason(req.reason().trim())
                    .status(PermissionStatus.APPROVED)
                    .used(false)
                    .createdAt(OffsetDateTime.now())
                    .build();
            created.add(PermissionResponse.from(permissionRepository.save(permission)));
        }

        auditLogService.log(coordinator, "PERMISSIONS_GRANTED", "count=" + created.size() + ", date=" + date);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.ok("Permissions granted", created));
    }

    @PostMapping("/request")
    @PreAuthorize("hasRole('STUDENT')")
    @Transactional
    public ResponseEntity<ApiResponse<PermissionResponse>> submitStudentRequest(
            @Valid @RequestBody StudentPermissionRequest req,
            @AuthenticationPrincipal AppUser studentUser
    ) {
        if (studentUser.getRegdNo() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "User is not linked to a student regdNo");
        }
        Student student = studentRepository.findById(studentUser.getRegdNo())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Student record not found"));

        LocalDate date = req.validDate() != null ? req.validDate() : LocalDate.now(IST);
        LatePermission permission = LatePermission.builder()
                .student(student)
                .requestedBy(studentUser)
                .validDate(date)
                .validUntil(req.validUntil())
                .reason(req.reason().trim())
                .status(PermissionStatus.PENDING)
                .used(false)
                .createdAt(OffsetDateTime.now())
                .build();

        LatePermission saved = permissionRepository.save(permission);
        auditLogService.log(studentUser, "PERMISSION_REQUESTED", "regdNo=" + student.getRegdNo() + ", id=" + saved.getId());
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.ok("Permission request submitted", PermissionResponse.from(saved)));
    }

    @GetMapping("/my")
    @PreAuthorize("hasRole('STUDENT')")
    public ResponseEntity<ApiResponse<List<PermissionResponse>>> myPermissions(
            @AuthenticationPrincipal AppUser studentUser
    ) {
        if (studentUser.getRegdNo() == null) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "User is not linked to a student regdNo");
        }
        List<PermissionResponse> list = permissionRepository
                .findByStudent_RegdNoOrderByCreatedAtDesc(studentUser.getRegdNo())
                .stream()
                .map(PermissionResponse::from)
                .toList();
        return ResponseEntity.ok(ApiResponse.ok("Your permission requests", list));
    }

    @GetMapping("/pending")
    @PreAuthorize("hasAnyRole('STUDENT_COORDINATOR', 'STUDENT_AFFAIRS', 'SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<PermissionResponse>>> pendingRequests() {
        List<PermissionResponse> list = permissionRepository
                .findByStatusOrderByCreatedAtDesc(PermissionStatus.PENDING)
                .stream()
                .map(PermissionResponse::from)
                .toList();
        return ResponseEntity.ok(ApiResponse.ok("Pending permission requests", list));
    }

    @GetMapping("/today")
    @PreAuthorize("hasAnyRole('STUDENT_COORDINATOR', 'STUDENT_AFFAIRS', 'GATE_GUARD', 'SUPER_ADMIN')")
    public ResponseEntity<ApiResponse<List<PermissionResponse>>> todayApprovedPermissions() {
        LocalDate today = LocalDate.now(IST);
        List<PermissionResponse> list = permissionRepository
                .findByValidDateAndStatusOrderByCreatedAtDesc(today, PermissionStatus.APPROVED)
                .stream()
                .map(PermissionResponse::from)
                .toList();
        return ResponseEntity.ok(ApiResponse.ok("Today's approved permissions", list));
    }

    @PatchMapping("/{id}/decision")
    @PreAuthorize("hasAnyRole('STUDENT_COORDINATOR', 'STUDENT_AFFAIRS', 'SUPER_ADMIN')")
    @Transactional
    public ResponseEntity<ApiResponse<PermissionResponse>> decidePermission(
            @PathVariable UUID id,
            @Valid @RequestBody DecisionRequest req,
            @AuthenticationPrincipal AppUser reviewer
    ) {
        LatePermission permission = permissionRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Permission request not found"));

        permission.setStatus(req.approved() ? PermissionStatus.APPROVED : PermissionStatus.REJECTED);
        permission.setGrantedBy(reviewer);
        permission.setReviewerNote(req.note());

        LatePermission saved = permissionRepository.save(permission);
        auditLogService.log(reviewer, "PERMISSION_DECIDED", "id=" + id + ", status=" + saved.getStatus());
        return ResponseEntity.ok(ApiResponse.ok("Permission request updated", PermissionResponse.from(saved)));
    }
}
