package com.campus.hostel.controller;

import com.campus.hostel.common.CursorPageResponse;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.dto.AdminDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.NotificationService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.Map;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/notifications")
@RequiredArgsConstructor
public class NotificationController {

    private final NotificationService notificationService;
    private final AccessControlService accessControlService;

    @GetMapping
    public ResponseEntity<PagedResponse<AdminDtos.NotificationDto>> list(
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        User user = accessControlService.requireCurrentUserEntity();
        var pg = notificationService.listForUser(user, PageRequest.of(page, Math.min(size, 200)));
        return ResponseEntity.ok(new PagedResponse<>(
                pg.getContent(), pg.getNumber(), pg.getSize(), pg.getTotalElements(), pg.getTotalPages(), pg.hasNext()));
    }

    @GetMapping("/cursor")
    public ResponseEntity<CursorPageResponse<AdminDtos.NotificationDto>> listCursor(
            @RequestParam(required = false) String cursor,
            @RequestParam(defaultValue = "50") int size) {
        User user = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(notificationService.listCursorForUser(user, cursor, size));
    }

    @GetMapping("/unread-count")
    public ResponseEntity<Map<String, Long>> unreadCount() {
        User user = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(Map.of("unread", notificationService.unreadCount(user)));
    }

    @PatchMapping("/{id}/read")
    public ResponseEntity<Map<String, Boolean>> markRead(@PathVariable UUID id) {
        User user = accessControlService.requireCurrentUserEntity();
        notificationService.markRead(user, id);
        return ResponseEntity.ok(Map.of("read", true));
    }

    @PatchMapping("/read-all")
    public ResponseEntity<Map<String, Integer>> markAllRead() {
        User user = accessControlService.requireCurrentUserEntity();
        int updated = notificationService.markAllRead(user);
        return ResponseEntity.ok(Map.of("updated", updated));
    }

    @PostMapping("/emergency-alert")
    public ResponseEntity<Map<String, String>> emergencyAlert(@Valid @RequestBody AdminDtos.EmergencyAlertRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        notificationService.sendEmergencyAlert(actor, request);
        return ResponseEntity.ok(Map.of("message", "Emergency alert dispatched"));
    }
}
