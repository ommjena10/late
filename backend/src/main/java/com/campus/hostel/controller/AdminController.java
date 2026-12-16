package com.campus.hostel.controller;

import com.campus.hostel.common.CursorPageResponse;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.RoleName;
import com.campus.hostel.dto.AdminDtos;
import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.AdminService;
import com.campus.hostel.service.AuditService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpHeaders;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.UUID;

@RestController
@RequestMapping("/api/v1/admin")
@RequiredArgsConstructor
public class AdminController {

    private final AdminService adminService;
    private final AuditService auditService;
    private final AccessControlService accessControlService;

    @GetMapping("/users")
    public ResponseEntity<PagedResponse<AuthDtos.UserSummaryDto>> users(
            @RequestParam(required = false) RoleName role,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.searchUsers(actor, role, q, PageRequest.of(page, Math.min(size, 200))));
    }

    @PatchMapping("/users/{id}/role")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<AuthDtos.UserSummaryDto> assignRole(
            @PathVariable UUID id,
            @Valid @RequestBody AdminDtos.AssignRoleRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.assignRole(actor, id, request.role()));
    }

    @PatchMapping("/users/{id}/permissions")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<AuthDtos.UserSummaryDto> updatePermission(
            @PathVariable UUID id,
            @Valid @RequestBody AdminDtos.UpdatePermissionRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.updatePermission(actor, id, request.permission(), request.granted()));
    }

    @PatchMapping("/users/{id}/status")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<AuthDtos.UserSummaryDto> updateStatus(
            @PathVariable UUID id,
            @Valid @RequestBody AdminDtos.UpdateActiveRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.updateActive(actor, id, request.active()));
    }

    @GetMapping("/security/jwt/status")
    public ResponseEntity<AdminDtos.JwtStatusDto> jwtStatus() {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.jwtStatus(actor));
    }

    @PostMapping("/security/jwt/rotate")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<AdminDtos.JwtStatusDto> rotateJwt() {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.rotateJwtKey(actor));
    }

    @GetMapping("/settings")
    public ResponseEntity<AdminDtos.SystemSettingsDto> getSettings() {
        return ResponseEntity.ok(adminService.getSettings());
    }

    @PutMapping("/settings")
    @PreAuthorize("hasAuthority('PERM_MANAGE_SETTINGS')")
    public ResponseEntity<AdminDtos.SystemSettingsDto> updateSettings(
            @Valid @RequestBody AdminDtos.UpdateSettingsRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.updateSettings(actor, request));
    }

    @GetMapping("/audit-logs")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<PagedResponse<AdminDtos.AuditLogDto>> auditLogs(
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        accessControlService.requireSuperAdmin(actor);
        var pg = auditService.search(q, PageRequest.of(page, Math.min(size, 200)));
        return ResponseEntity.ok(new PagedResponse<>(
                pg.getContent(), pg.getNumber(), pg.getSize(), pg.getTotalElements(), pg.getTotalPages(), pg.hasNext()));
    }

    @GetMapping("/audit-logs/cursor")
    @PreAuthorize("hasRole('SUPER_ADMIN')")
    public ResponseEntity<CursorPageResponse<AdminDtos.AuditLogDto>> auditLogsCursor(
            @RequestParam(defaultValue = "") String q,
            @RequestParam(required = false) String cursor,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        accessControlService.requireSuperAdmin(actor);
        return ResponseEntity.ok(auditService.searchCursor(q, cursor, size));
    }

    @GetMapping("/audit-logs/export")
    public ResponseEntity<String> exportAuditLogs(@RequestParam(defaultValue = "") String q) {
        User actor = accessControlService.requireCurrentUserEntity();
        accessControlService.requireSuperAdmin(actor);
        return ResponseEntity.ok()
                .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=audit_logs.csv")
                .contentType(MediaType.parseMediaType("text/csv"))
                .body(auditService.exportCsv(q));
    }
}
