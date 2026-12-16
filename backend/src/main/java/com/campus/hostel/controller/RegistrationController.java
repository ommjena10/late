package com.campus.hostel.controller;

import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.ApprovalStatus;
import com.campus.hostel.dto.AdminDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.AdminService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/registrations")
@RequiredArgsConstructor
public class RegistrationController {

    private final AdminService adminService;
    private final AccessControlService accessControlService;

    @GetMapping
    public ResponseEntity<List<AdminDtos.RegistrationDto>> list(
            @RequestParam(required = false) ApprovalStatus status) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.listRegistrations(actor, status));
    }

    @PatchMapping("/{id}/approve")
    public ResponseEntity<AdminDtos.RegistrationDto> approve(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.decideRegistration(actor, id, true));
    }

    @PatchMapping("/{id}/reject")
    public ResponseEntity<AdminDtos.RegistrationDto> reject(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(adminService.decideRegistration(actor, id, false));
    }
}
