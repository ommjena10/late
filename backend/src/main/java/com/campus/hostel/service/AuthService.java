package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.config.AppProperties;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.ApprovalStatus;
import com.campus.hostel.domain.enums.NotificationKind;
import com.campus.hostel.domain.enums.RoleName;
import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.repository.*;
import com.campus.hostel.security.JwtService;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Base64;
import java.util.HexFormat;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AuthService {

    private final UserRepository userRepository;
    private final RoleRepository roleRepository;
    private final UserRoleRepository userRoleRepository;
    private final HostelRepository hostelRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final LoginHistoryRepository loginHistoryRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final AppProperties appProperties;
    private final SettingsService settingsService;
    private final NotificationService notificationService;
    private final AuditService auditService;
    private final UserMapper userMapper;

    private final SecureRandom secureRandom = new SecureRandom();

    @Transactional
    public AuthDtos.AuthResponse login(AuthDtos.LoginRequest request, String ipAddress, String userAgent) {
        String identifier = request.identifier().trim();
        User user = userRepository.findActiveLookupByIdentifier(identifier).orElse(null);

        if (user == null) {
            recordLogin(null, identifier, false, ipAddress, userAgent, "Unknown account");
            throw ApiException.unauthorized("Invalid credentials");
        }

        if (user.getLockedUntil() != null && user.getLockedUntil().isAfter(Instant.now())) {
            recordLogin(user, identifier, false, ipAddress, userAgent, "Account temporarily locked");
            throw ApiException.unauthorized("Account temporarily locked due to failed login attempts. Try again later.");
        }

        if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            int fails = user.getFailedLoginAttempts() + 1;
            user.setFailedLoginAttempts(fails);
            if (fails >= 10) {
                user.setLockedUntil(Instant.now().plus(15, ChronoUnit.MINUTES));
            }
            userRepository.save(user);
            recordLogin(user, identifier, false, ipAddress, userAgent, "Invalid password");
            throw ApiException.unauthorized("Invalid credentials");
        }

        if (user.getApprovalStatus() == ApprovalStatus.PENDING) {
            recordLogin(user, identifier, false, ipAddress, userAgent, "Pending approval");
            throw ApiException.forbidden("Your registration is awaiting Super Admin or Faculty approval");
        }

        if (user.getApprovalStatus() == ApprovalStatus.REJECTED) {
            recordLogin(user, identifier, false, ipAddress, userAgent, "Registration rejected");
            throw ApiException.forbidden("Your registration request was rejected");
        }

        if (!user.isActive()) {
            recordLogin(user, identifier, false, ipAddress, userAgent, "Account deactivated");
            throw ApiException.forbidden("This account has been deactivated");
        }

        SystemSettings settings = settingsService.getSettings();
        if (settings.isMaintenanceMode() && user.getPrimaryRole() != RoleName.SUPER_ADMIN) {
            recordLogin(user, identifier, false, ipAddress, userAgent, "Maintenance mode active");
            throw ApiException.forbidden("Maintenance mode is active. Only Super Admin can sign in.");
        }

        user.setFailedLoginAttempts(0);
        user.setLockedUntil(null);
        user.setUpdatedAt(Instant.now());
        userRepository.save(user);
        recordLogin(user, identifier, true, ipAddress, userAgent, null);

        return issueTokens(user, request.deviceInfo(), UUID.randomUUID());
    }

    @Transactional
    public String register(AuthDtos.RegisterRequest request) {
        if (request.role() != RoleName.STUDENT && request.role() != RoleName.STUDENT_COORDINATOR) {
            throw ApiException.badRequest("Self-registration is only available for Student or Student Coordinator");
        }
        String cleanCode = request.code().trim().toUpperCase();
        String cleanName = request.name().trim();
        String cleanContact = request.contact().trim();

        if (userRepository.existsByCodeIgnoreCase(cleanCode)) {
            throw ApiException.conflict("This registration number or staff ID is already registered or pending");
        }
        boolean isEmail = cleanContact.contains("@");
        if (isEmail && userRepository.existsByEmailIgnoreCase(cleanContact)) {
            throw ApiException.conflict("This email is already registered");
        }

        Hostel hostel = resolveHostel(request.hostelId(), request.hostelName());
        if (request.role() == RoleName.STUDENT && (request.room() == null || request.room().isBlank())) {
            throw ApiException.badRequest("Enter your room number");
        }
        if (request.role() == RoleName.STUDENT_COORDINATOR && (request.clubName() == null || request.clubName().isBlank())) {
            throw ApiException.badRequest("Enter your club or organization name");
        }

        User pending = User.builder()
                .code(cleanCode)
                .name(cleanName)
                .email(isEmail ? cleanContact : null)
                .phone(isEmail ? null : cleanContact)
                .contact(cleanContact)
                .passwordHash(passwordEncoder.encode(request.password()))
                .primaryRole(request.role())
                .primaryHostel(hostel)
                .clubName(request.clubName() != null ? request.clubName().trim() : "")
                .requestedRoomNo(request.room() != null ? request.room().trim() : "")
                .requestedBranch(request.branch() != null ? request.branch().trim() : "")
                .requestedYearSem(request.yearSem() != null ? request.yearSem().trim() : "")
                .approvalStatus(ApprovalStatus.PENDING)
                .active(false)
                .createdAt(Instant.now())
                .updatedAt(Instant.now())
                .build();

        User saved = userRepository.save(pending);

        roleRepository.findByName(request.role()).ifPresent(role ->
                userRoleRepository.save(UserRole.builder().user(saved).role(role).build()));

        String shortRole = request.role() == RoleName.STUDENT_COORDINATOR ? "coordinator" : "student";
        notificationService.sendAsync(
                null,
                "approvers",
                hostel,
                "New " + shortRole + " registration",
                cleanName + " (" + cleanCode + ") asked to join " + hostel.getName() + ".",
                NotificationKind.INFO
        );
        auditService.log(saved, "Submitted " + shortRole + " registration", "User", saved.getId().toString(), null, null, cleanCode, hostel.getId());

        return "Registration submitted. A Super Admin or Faculty will approve it.";
    }

    @Transactional(noRollbackFor = ApiException.class)
    public AuthDtos.AuthResponse refresh(AuthDtos.RefreshRequest request) {
        String hash = sha256(request.refreshToken().trim());
        RefreshToken existing = refreshTokenRepository.findByTokenHash(hash)
                .orElseThrow(() -> ApiException.unauthorized("Invalid refresh token"));

        Instant now = Instant.now();
        if (existing.getRevokedAt() != null) {
            // Token reuse detected -> revoke entire token family
            refreshTokenRepository.revokeFamily(existing.getFamilyId(), now);
            throw ApiException.unauthorized("Refresh token was already rotated or revoked");
        }
        if (existing.getExpiresAt().isBefore(now)) {
            existing.setRevokedAt(now);
            refreshTokenRepository.save(existing);
            throw ApiException.unauthorized("Refresh token expired");
        }

        User user = userRepository.findByIdWithHostel(existing.getUser().getId())
                .orElseThrow(() -> ApiException.unauthorized("User not found"));
        if (!user.isActive() || user.getSoftDeletedAt() != null) {
            refreshTokenRepository.revokeAllForUser(user.getId(), now);
            throw ApiException.forbidden("Account is deactivated");
        }

        AuthDtos.AuthResponse response = issueTokens(user, existing.getDeviceInfo(), existing.getFamilyId());
        RefreshToken rotated = refreshTokenRepository.findByTokenHash(sha256(response.refreshToken())).orElse(null);

        existing.setRevokedAt(now);
        existing.setReplacedByTokenId(rotated != null ? rotated.getId() : null);
        refreshTokenRepository.save(existing);

        return response;
    }

    @Transactional
    public void logout(User user, String rawRefreshToken) {
        Instant now = Instant.now();
        if (rawRefreshToken != null && !rawRefreshToken.isBlank()) {
            refreshTokenRepository.findByTokenHash(sha256(rawRefreshToken.trim()))
                    .ifPresent(rt -> refreshTokenRepository.revokeFamily(rt.getFamilyId(), now));
        } else {
            refreshTokenRepository.revokeAllForUser(user.getId(), now);
        }
        auditService.log(user, "Logged out", "User", user.getId().toString(), null, null, null, null);
    }

    @Transactional
    public void changePassword(User user, AuthDtos.ChangePasswordRequest request) {
        if (!passwordEncoder.matches(request.currentPassword(), user.getPasswordHash())) {
            throw ApiException.badRequest("Current password is incorrect");
        }
        user.setPasswordHash(passwordEncoder.encode(request.newPassword()));
        user.setUpdatedAt(Instant.now());
        userRepository.save(user);
        refreshTokenRepository.revokeAllForUser(user.getId(), Instant.now());
        auditService.log(user, "Changed password", "User", user.getId().toString(), null, null, null, null);
    }

    @Transactional
    public void updateFcmToken(User user, String fcmToken) {
        user.setFcmToken(fcmToken.trim());
        user.setUpdatedAt(Instant.now());
        userRepository.save(user);
    }

    private AuthDtos.AuthResponse issueTokens(User user, String deviceInfo, UUID familyId) {
        String accessToken = jwtService.generateAccessToken(user);
        String rawRefresh = generateOpaqueToken();
        Instant now = Instant.now();

        refreshTokenRepository.save(RefreshToken.builder()
                .user(user)
                .tokenHash(sha256(rawRefresh))
                .familyId(familyId)
                .deviceInfo(deviceInfo)
                .expiresAt(now.plusMillis(appProperties.getJwt().getRefreshExpirationMs()))
                .createdAt(now)
                .build());

        long expiresSeconds = appProperties.getJwt().getAccessExpirationMs() / 1000L;
        return new AuthDtos.AuthResponse(
                accessToken,
                rawRefresh,
                "Bearer",
                expiresSeconds,
                userMapper.toSummary(user)
        );
    }

    private Hostel resolveHostel(Long hostelId, String hostelName) {
        if (hostelId != null) {
            return hostelRepository.findById(hostelId)
                    .orElseThrow(() -> ApiException.badRequest("Choose your hostel"));
        }
        if (hostelName != null && !hostelName.isBlank()) {
            return hostelRepository.findByNameIgnoreCase(hostelName.trim())
                    .orElseThrow(() -> ApiException.badRequest("Choose your hostel"));
        }
        throw ApiException.badRequest("Choose your hostel");
    }

    private void recordLogin(User user, String identifier, boolean success, String ip, String ua, String reason) {
        loginHistoryRepository.save(LoginHistory.builder()
                .user(user)
                .identifier(identifier)
                .success(success)
                .ipAddress(ip)
                .userAgent(ua != null && ua.length() > 250 ? ua.substring(0, 250) : ua)
                .failureReason(reason)
                .createdAt(Instant.now())
                .build());
    }

    private String generateOpaqueToken() {
        byte[] bytes = new byte[36];
        secureRandom.nextBytes(bytes);
        return Base64.getUrlEncoder().withoutPadding().encodeToString(bytes);
    }

    private String sha256(String value) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            return HexFormat.of().formatHex(md.digest(value.getBytes(StandardCharsets.UTF_8)));
        } catch (Exception ex) {
            throw new IllegalStateException("SHA-256 unavailable", ex);
        }
    }
}
