package com.campus.hostel.controller;

import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.dto.HostelDtos;
import com.campus.hostel.dto.StudentDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.HostelService;
import com.campus.hostel.service.StudentService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;

import java.util.List;

@RestController
@RequestMapping("/api/v1/hostels")
@RequiredArgsConstructor
public class HostelController {

    private final HostelService hostelService;
    private final StudentService studentService;
    private final AccessControlService accessControlService;

    @GetMapping("/public")
    public ResponseEntity<List<HostelDtos.HostelDto>> listPublic() {
        return ResponseEntity.ok(hostelService.listAllHostels());
    }

    @GetMapping
    public ResponseEntity<List<HostelDtos.HostelDto>> listAll() {
        return ResponseEntity.ok(hostelService.listAllHostels());
    }

    @PostMapping
    public ResponseEntity<HostelDtos.HostelDto> create(@Valid @RequestBody HostelDtos.CreateHostelRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.status(HttpStatus.CREATED).body(hostelService.createHostel(actor, request));
    }

    @GetMapping("/{id}/dashboard")
    @PreAuthorize("@accessControlService.canAccessHostel(#id, 'DASHBOARD_SUMMARY')")
    public ResponseEntity<HostelDtos.HostelDashboardDto> dashboard(@PathVariable Long id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(hostelService.getDashboard(actor, id));
    }

    @GetMapping("/{id}/students")
    @PreAuthorize("@accessControlService.canAccessHostel(#id, 'ROSTER')")
    public ResponseEntity<PagedResponse<StudentDtos.StudentDto>> students(
            @PathVariable Long id,
            @RequestParam(defaultValue = "") String q,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "50") int size) {
        User actor = accessControlService.requireCurrentUserEntity();
        int safeSize = Math.min(Math.max(size, 1), 200);
        return ResponseEntity.ok(studentService.search(actor, id, q, PageRequest.of(page, safeSize)));
    }

    @GetMapping("/{id}/rooms")
    @PreAuthorize("@accessControlService.canAccessHostel(#id, 'ROSTER')")
    public ResponseEntity<List<HostelDtos.RoomDto>> listRooms(@PathVariable Long id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(hostelService.listRooms(actor, id));
    }

    @PostMapping("/{id}/rooms")
    public ResponseEntity<HostelDtos.RoomDto> createRoom(
            @PathVariable Long id,
            @Valid @RequestBody HostelDtos.CreateRoomRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.status(HttpStatus.CREATED).body(hostelService.createRoom(actor, id, request));
    }

    @PostMapping("/allocations")
    public ResponseEntity<HostelDtos.AllocationHistoryDto> allocateBed(
            @Valid @RequestBody HostelDtos.AllocateBedRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(hostelService.allocateBed(actor, request));
    }
}
