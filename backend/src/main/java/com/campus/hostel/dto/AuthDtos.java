package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.AppPermissionType;
import com.campus.hostel.domain.enums.MovementStatus;
import com.campus.hostel.domain.enums.RoleName;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Size;

import java.util.Set;
import java.util.UUID;

public final class AuthDtos {
    private AuthDtos() {}

    public record LoginRequest(
            @NotBlank(message = "Registration number, staff ID, or email is required")
            String identifier,
            @NotBlank(message = "Password is required")
            String password,
            String deviceInfo
    ) {}

    public record RegisterRequest(
            @NotNull(message = "Role is required")
            RoleName role,
            @NotBlank(message = "Full name is required")
            @Size(min = 3, max = 120, message = "Full name must be at least 3 characters")
            String name,
            @NotBlank(message = "Registration number or staff ID is required")
            String code,
            @NotBlank(message = "Email or phone is required")
            String contact,
            String hostelName,
            Long hostelId,
            String room,
            String branch,
            String yearSem,
            String clubName,
            @NotBlank(message = "Password is required")
            @Size(min = 6, max = 100, message = "Password must be at least 6 characters")
            String password
    ) {}

    public record RefreshRequest(
            @NotBlank(message = "Refresh token is required")
            String refreshToken
    ) {}

    public record LogoutRequest(String refreshToken) {}

    public record ChangePasswordRequest(
            @NotBlank(message = "Current password is required")
            String currentPassword,
            @NotBlank(message = "New password is required")
            @Size(min = 6, max = 100, message = "New password must be at least 6 characters")
            String newPassword
    ) {}

    public record FcmTokenRequest(
            @NotBlank(message = "FCM token is required")
            String fcmToken
    ) {}

    public record UserSummaryDto(
            UUID id,
            String code,
            String name,
            RoleName role,
            Long hostelId,
            String hostelName,
            String block,
            String room,
            String branch,
            String yearSem,
            String contact,
            String clubName,
            boolean active,
            Set<AppPermissionType> permissions,
            MovementStatus movementStatus
    ) {}

    public record AuthResponse(
            String accessToken,
            String refreshToken,
            String tokenType,
            long expiresInSeconds,
            UserSummaryDto user
    ) {}
}
