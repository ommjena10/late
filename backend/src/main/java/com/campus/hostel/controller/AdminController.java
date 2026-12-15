package com.campus.hostel.controller;

import com.campus.hostel.dto.ApiResponse;
import com.campus.hostel.dto.DtoMapper.UserSummary;
import com.campus.hostel.entity.*;
import com.campus.hostel.repository.AppUserRepository;
import com.campus.hostel.repository.HostelRepository;
import com.campus.hostel.repository.StudentRepository;
import com.campus.hostel.repository.SystemAuditLogRepository;
import com.campus.hostel.service.AuditLogService;
import com.campus.hostel.service.JwtService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.time.LocalTime;
import java.time.OffsetDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/admin")
@PreAuthorize("hasRole('SUPER_ADMIN')")
@RequiredArgsConstructor
public class AdminController {

    private final AppUserRepository userRepository;
    private final HostelRepository hostelRepository;
    private final StudentRepository studentRepository;
    private final SystemAuditLogRepository auditLogRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final AuditLogService auditLogService;

    public record CreateUserRequest(
            @NotBlank String name,
            @NotBlank @Email String email,
            @NotBlank @Size(min = 6) String password,
            @NotNull Role role,
            String assignedHostelNo,
            String regdNo
    ) {}

    public record AssignRoleRequest(
            @NotNull Role role,
            String assignedHostelNo,
            Boolean active
    ) {}

    public record HostelRequest(
            @NotBlank String hostelNo,
            @NotBlank String name,
            @NotNull HostelType hostelType,
            LocalTime curfewTime
    ) {}

    public record StudentImportItem(
            @NotBlank String regdNo,
            @NotBlank String name,
            String phoneNo,
            String guardianPhone,
            @NotBlank String hostelNo,
            String roomNo,
            String department
    ) {}

    public record BlockStudentRequest(
            @NotNull Boolean blocked,
            String blockReason
    ) {}

    public record AuditLogItem(
            Long id,
            String actorEmail,
            String action,
            String metadata,
            OffsetDateTime createdAt
    ) {
        public static AuditLogItem from(SystemAuditLog log) {
            return new AuditLogItem(log.getId(), log.getActorEmail(), log.getAction(), log.getMetadata(), log.getCreatedAt());
        }
    }

    @GetMapping("/users")
    public ResponseEntity<ApiResponse<List<UserSummary>>> listUsers() {
        List<UserSummary> users = userRepository.findAll().stream().map(UserSummary::from).toList();
        return ResponseEntity.ok(ApiResponse.ok("All users", users));
    }

    @PostMapping("/users")
    @Transactional
    public ResponseEntity<ApiResponse<UserSummary>> createUser(
            @Valid @RequestBody CreateUserRequest req,
            @AuthenticationPrincipal AppUser admin
    ) {
        String email = req.email().trim().toLowerCase();
        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email already exists");
        }

        AppUser user = AppUser.builder()
                .name(req.name().trim())
                .email(email)
                .passwordHash(passwordEncoder.encode(req.password()))
                .role(req.role())
                .assignedHostelNo(req.assignedHostelNo() != null ? req.assignedHostelNo().trim() : null)
                .regdNo(req.regdNo() != null ? req.regdNo().trim().toUpperCase() : null)
                .active(true)
                .createdAt(OffsetDateTime.now())
                .build();

        AppUser saved = userRepository.save(user);
        auditLogService.log(admin, "USER_CREATED", "email=" + email + ", role=" + req.role());
        return ResponseEntity.status(HttpStatus.CREATED).body(ApiResponse.ok("User created", UserSummary.from(saved)));
    }

    @PatchMapping("/users/{id}/role")
    @Transactional
    public ResponseEntity<ApiResponse<UserSummary>> assignRole(
            @PathVariable UUID id,
            @Valid @RequestBody AssignRoleRequest req,
            @AuthenticationPrincipal AppUser admin
    ) {
        AppUser target = userRepository.findById(id)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "User not found"));

        target.setRole(req.role());
        target.setAssignedHostelNo(req.assignedHostelNo() != null ? req.assignedHostelNo().trim() : null);
        if (req.active() != null) {
            target.setActive(req.active());
        }

        AppUser saved = userRepository.save(target);
        auditLogService.log(admin, "ROLE_ASSIGNED",
                "targetUser=" + target.getEmail() + ", role=" + req.role() + ", hostel=" + target.getAssignedHostelNo());
        return ResponseEntity.ok(ApiResponse.ok("User role updated", UserSummary.from(saved)));
    }

    @PostMapping("/jwt/rotate")
    public ResponseEntity<ApiResponse<Map<String, Object>>> rotateJwtKey(
            @AuthenticationPrincipal AppUser admin
    ) {
        JwtSigningKey rotated = jwtService.rotateKey();
        auditLogService.log(admin, "JWT_KEY_ROTATED", "newKeyId=" + rotated.getKeyId());
        return ResponseEntity.ok(ApiResponse.ok("JWT signing key rotated", Map.of(
                "activeKeyId", rotated.getKeyId(),
                "createdAt", rotated.getCreatedAt()
        )));
    }

    @GetMapping("/audit-logs")
    public ResponseEntity<ApiResponse<List<AuditLogItem>>> getAuditLogs() {
        List<AuditLogItem> logs = auditLogRepository.findTop100ByOrderByCreatedAtDesc()
                .stream()
                .map(AuditLogItem::from)
                .toList();
        return ResponseEntity.ok(ApiResponse.ok("Recent system audit logs", logs));
    }

    @GetMapping("/hostels")
    public ResponseEntity<ApiResponse<List<Hostel>>> listHostels() {
        return ResponseEntity.ok(ApiResponse.ok("Hostels", hostelRepository.findAll()));
    }

    @PostMapping("/hostels")
    @Transactional
    public ResponseEntity<ApiResponse<Hostel>> upsertHostel(
            @Valid @RequestBody HostelRequest req,
            @AuthenticationPrincipal AppUser admin
    ) {
        String hostelNo = req.hostelNo().trim().toUpperCase();
        Hostel hostel = hostelRepository.findByHostelNoIgnoreCase(hostelNo)
                .orElseGet(Hostel::new);

        hostel.setHostelNo(hostelNo);
        hostel.setName(req.name().trim());
        hostel.setHostelType(req.hostelType());
        hostel.setCurfewTime(req.curfewTime() != null ? req.curfewTime() : LocalTime.of(21, 5));

        Hostel saved = hostelRepository.save(hostel);
        auditLogService.log(admin, "HOSTEL_UPSERTED", "hostelNo=" + hostelNo + ", curfew=" + saved.getCurfewTime());
        return ResponseEntity.ok(ApiResponse.ok("Hostel saved", saved));
    }

    @PostMapping("/students/import")
    @Transactional
    public ResponseEntity<ApiResponse<Map<String, Object>>> importStudents(
            @Valid @RequestBody List<@Valid StudentImportItem> items,
            @AuthenticationPrincipal AppUser admin
    ) {
        List<Student> toSave = new ArrayList<>();
        for (StudentImportItem item : items) {
            String regdNo = item.regdNo().trim().toUpperCase();
            Student student = studentRepository.findById(regdNo).orElseGet(Student::new);
            student.setRegdNo(regdNo);
            student.setName(item.name().trim());
            student.setPhoneNo(item.phoneNo());
            student.setGuardianPhone(item.guardianPhone());
            student.setHostelNo(item.hostelNo().trim().toUpperCase());
            student.setRoomNo(item.roomNo());
            student.setDepartment(item.department());
            toSave.add(student);
        }

        studentRepository.saveAll(toSave);
        auditLogService.log(admin, "STUDENTS_IMPORTED", "count=" + toSave.size());
        return ResponseEntity.ok(ApiResponse.ok("Students imported", Map.of("importedCount", toSave.size())));
    }

    @PatchMapping("/students/{regdNo}/block")
    @Transactional
    public ResponseEntity<ApiResponse<Student>> blockStudent(
            @PathVariable String regdNo,
            @Valid @RequestBody BlockStudentRequest req,
            @AuthenticationPrincipal AppUser admin
    ) {
        String normalized = regdNo.trim().toUpperCase();
        Student student = studentRepository.findById(normalized)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Student not found: " + normalized));

        student.setBlocked(req.blocked());
        student.setBlockReason(req.blocked() ? req.blockReason() : null);
        Student saved = studentRepository.save(student);

        auditLogService.log(admin, req.blocked() ? "STUDENT_BLOCKED" : "STUDENT_UNBLOCKED", "regdNo=" + normalized);
        return ResponseEntity.ok(ApiResponse.ok("Student block status updated", saved));
    }
}
