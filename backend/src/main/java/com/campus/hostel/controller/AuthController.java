package com.campus.hostel.controller;

import com.campus.hostel.domain.entity.User;
import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.AuthService;
import com.campus.hostel.service.UserMapper;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;

@RestController
@RequestMapping("/api/v1/auth")
@RequiredArgsConstructor
public class AuthController {

    private final AuthService authService;
    private final AccessControlService accessControlService;
    private final UserMapper userMapper;

    @PostMapping("/login")
    public ResponseEntity<AuthDtos.AuthResponse> login(
            @Valid @RequestBody AuthDtos.LoginRequest request,
            HttpServletRequest httpRequest) {
        String ip = httpRequest.getHeader("X-Forwarded-For");
        if (ip == null || ip.isBlank()) ip = httpRequest.getRemoteAddr();
        String ua = httpRequest.getHeader("User-Agent");
        return ResponseEntity.ok(authService.login(request, ip, ua));
    }

    @PostMapping("/register")
    public ResponseEntity<Map<String, String>> register(@Valid @RequestBody AuthDtos.RegisterRequest request) {
        String message = authService.register(request);
        return ResponseEntity.status(HttpStatus.CREATED).body(Map.of("message", message));
    }

    @PostMapping("/refresh")
    public ResponseEntity<AuthDtos.AuthResponse> refresh(@Valid @RequestBody AuthDtos.RefreshRequest request) {
        return ResponseEntity.ok(authService.refresh(request));
    }

    @PostMapping("/logout")
    public ResponseEntity<Map<String, String>> logout(@RequestBody(required = false) AuthDtos.LogoutRequest request) {
        User user = accessControlService.requireCurrentUserEntity();
        authService.logout(user, request != null ? request.refreshToken() : null);
        return ResponseEntity.ok(Map.of("message", "Logged out"));
    }

    @GetMapping("/me")
    public ResponseEntity<AuthDtos.UserSummaryDto> me() {
        User user = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(userMapper.toSummary(user));
    }

    @PostMapping("/change-password")
    public ResponseEntity<Map<String, String>> changePassword(@Valid @RequestBody AuthDtos.ChangePasswordRequest request) {
        User user = accessControlService.requireCurrentUserEntity();
        authService.changePassword(user, request);
        return ResponseEntity.ok(Map.of("message", "Password updated"));
    }

    @PostMapping("/fcm-token")
    public ResponseEntity<Map<String, String>> fcmToken(@Valid @RequestBody AuthDtos.FcmTokenRequest request) {
        User user = accessControlService.requireCurrentUserEntity();
        authService.updateFcmToken(user, request.fcmToken());
        return ResponseEntity.ok(Map.of("message", "FCM token updated"));
    }
}
