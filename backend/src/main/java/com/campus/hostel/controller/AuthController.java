package com.campus.hostel.controller;

import com.campus.hostel.dto.ApiResponse;
import com.campus.hostel.dto.DtoMapper.UserSummary;
import com.campus.hostel.entity.AppUser;
import com.campus.hostel.entity.Role;
import com.campus.hostel.entity.Student;
import com.campus.hostel.repository.AppUserRepository;
import com.campus.hostel.repository.StudentRepository;
import com.campus.hostel.service.AuditLogService;
import com.campus.hostel.service.JwtService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;

import java.time.OffsetDateTime;

@RestController
@RequestMapping("/api/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AppUserRepository userRepository;
    private final StudentRepository studentRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final AuditLogService auditLogService;

    public record LoginRequest(
            @NotBlank @Email String email,
            @NotBlank String password
    ) {}

    public record StudentRegisterRequest(
            @NotBlank @Email String email,
            @NotBlank @Size(min = 6) String password,
            @NotBlank String regdNo
    ) {}

    public record AuthPayload(String token, UserSummary user) {}

    @PostMapping("/login")
    public ResponseEntity<ApiResponse<AuthPayload>> login(@Valid @RequestBody LoginRequest req) {
        AppUser user = userRepository.findByEmailIgnoreCase(req.email().trim())
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid email or password"));

        if (!user.isActive()) {
            throw new ResponseStatusException(HttpStatus.FORBIDDEN, "Account is deactivated");
        }
        if (!passwordEncoder.matches(req.password(), user.getPasswordHash())) {
            throw new ResponseStatusException(HttpStatus.UNAUTHORIZED, "Invalid email or password");
        }

        String token = jwtService.generateToken(user);
        auditLogService.log(user, "USER_LOGIN", "role=" + user.getRole());
        return ResponseEntity.ok(ApiResponse.ok("Login successful", new AuthPayload(token, UserSummary.from(user))));
    }

    @PostMapping("/register-student")
    public ResponseEntity<ApiResponse<AuthPayload>> registerStudent(@Valid @RequestBody StudentRegisterRequest req) {
        String email = req.email().trim().toLowerCase();
        String regdNo = req.regdNo().trim().toUpperCase();

        if (userRepository.existsByEmailIgnoreCase(email)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Email already registered");
        }
        if (userRepository.existsByRegdNoIgnoreCase(regdNo)) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "Student account already registered for regdNo: " + regdNo);
        }

        Student student = studentRepository.findById(regdNo)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Student not found in directory: " + regdNo));

        AppUser user = AppUser.builder()
                .name(student.getName())
                .email(email)
                .passwordHash(passwordEncoder.encode(req.password()))
                .role(Role.STUDENT)
                .regdNo(student.getRegdNo())
                .assignedHostelNo(student.getHostelNo())
                .active(true)
                .createdAt(OffsetDateTime.now())
                .build();

        userRepository.save(user);
        String token = jwtService.generateToken(user);
        auditLogService.log(user, "STUDENT_REGISTERED", "regdNo=" + regdNo);
        return ResponseEntity.status(HttpStatus.CREATED)
                .body(ApiResponse.ok("Student account created", new AuthPayload(token, UserSummary.from(user))));
    }

    @GetMapping("/me")
    public ResponseEntity<ApiResponse<UserSummary>> me(@AuthenticationPrincipal AppUser currentUser) {
        return ResponseEntity.ok(ApiResponse.ok("Authenticated user", UserSummary.from(currentUser)));
    }
}
