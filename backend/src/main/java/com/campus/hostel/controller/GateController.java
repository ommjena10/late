package com.campus.hostel.controller;

import com.campus.hostel.common.CursorCodec;
import com.campus.hostel.common.CursorPageResponse;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.GateAction;
import com.campus.hostel.domain.enums.GateDecision;
import com.campus.hostel.dto.GateDtos;
import com.campus.hostel.dto.RequestDtos;
import com.campus.hostel.dto.StudentDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.GateService;
import com.campus.hostel.service.LateEntryService;
import com.campus.hostel.service.StudentService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/v1/gate")
@RequiredArgsConstructor
public class GateController {

    private final GateService gateService;
    private final LateEntryService lateEntryService;
    private final StudentService studentService;
    private final AccessControlService accessControlService;

    @PostMapping("/scan")
    public ResponseEntity<GateDtos.GateEventDto> scan(@RequestBody GateDtos.GateScanRequest request) {
        User guard = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(gateService.scan(guard, request));
    }

    @GetMapping("/today/expected-late-entries")
    public ResponseEntity<List<RequestDtos.UnifiedRequestDto>> expectedLateEntries(
            @RequestParam(required = false) Long hostelId) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(lateEntryService.todayApproved(actor, hostelId));
    }

    @GetMapping("/recent-events")
    public ResponseEntity<PagedResponse<GateDtos.GateEventDto>> recentEvents(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(required = false) GateDecision decision,
            @RequestParam(required = false) GateAction action,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(gateService.listEvents(actor, hostelId, decision, action, q, PageRequest.of(page, Math.min(size, 200))));
    }

    @GetMapping("/recent-events/cursor")
    public ResponseEntity<CursorPageResponse<GateDtos.GateEventDto>> recentEventsCursor(
            @RequestParam(required = false) Long hostelId,
            @RequestParam(required = false) GateDecision decision,
            @RequestParam(required = false) GateAction action,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(required = false) String cursor,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(gateService.listEventsCursor(actor, hostelId, decision, action, q, cursor, size));
    }

    @GetMapping("/search")
    public ResponseEntity<PagedResponse<StudentDtos.StudentDto>> search(
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "25") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(studentService.search(actor, null, q, PageRequest.of(page, Math.min(size, 100))));
    }
}
