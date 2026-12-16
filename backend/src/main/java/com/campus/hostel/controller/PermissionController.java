package com.campus.hostel.controller;

import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.RequestStatus;
import com.campus.hostel.dto.RequestDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.PermissionService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/permissions")
@RequiredArgsConstructor
public class PermissionController {

    private final PermissionService permissionService;
    private final AccessControlService accessControlService;

    @PostMapping
    public ResponseEntity<RequestDtos.UnifiedRequestDto> submit(
            @Valid @RequestBody RequestDtos.CreatePermissionRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.status(HttpStatus.CREATED).body(permissionService.submit(actor, request));
    }

    @GetMapping("/my-requests")
    public ResponseEntity<List<RequestDtos.UnifiedRequestDto>> myRequests(
            @RequestParam(required = false) RequestStatus status) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(permissionService.myRequests(actor, status));
    }

    @GetMapping("/pending")
    public ResponseEntity<PagedResponse<RequestDtos.UnifiedRequestDto>> pending(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(permissionService.listScoped(actor, hostelId, RequestStatus.PENDING, PageRequest.of(page, Math.min(size, 200))));
    }

    @GetMapping
    public ResponseEntity<PagedResponse<RequestDtos.UnifiedRequestDto>> list(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(required = false) RequestStatus status,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(permissionService.listScoped(actor, hostelId, status, PageRequest.of(page, Math.min(size, 200))));
    }

    @PatchMapping("/{id}/approve")
    public ResponseEntity<RequestDtos.UnifiedRequestDto> approve(
            @PathVariable UUID id,
            @RequestBody(required = false) RequestDtos.DecisionRequest decision) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(permissionService.decide(actor, id, true, decision != null ? decision.note() : ""));
    }

    @PatchMapping("/{id}/reject")
    public ResponseEntity<RequestDtos.UnifiedRequestDto> reject(
            @PathVariable UUID id,
            @RequestBody(required = false) RequestDtos.DecisionRequest decision) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(permissionService.decide(actor, id, false, decision != null ? decision.note() : ""));
    }

    @PatchMapping("/{id}/cancel")
    public ResponseEntity<RequestDtos.UnifiedRequestDto> cancel(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(permissionService.cancel(actor, id));
    }
}
