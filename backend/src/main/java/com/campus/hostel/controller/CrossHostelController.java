package com.campus.hostel.controller;

import com.campus.hostel.domain.entity.User;
import com.campus.hostel.dto.DelegationDtos;
import com.campus.hostel.security.AccessControlService;
import com.campus.hostel.service.DelegationService;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/cross-hostel/access-requests")
@RequiredArgsConstructor
public class CrossHostelController {

    private final DelegationService delegationService;
    private final AccessControlService accessControlService;

    @PostMapping
    public ResponseEntity<DelegationDtos.CrossHostelAccessDto> create(
            @Valid @RequestBody DelegationDtos.CreateCrossHostelRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.status(HttpStatus.CREATED).body(delegationService.submitCrossHostelRequest(actor, request));
    }

    @GetMapping
    public ResponseEntity<List<DelegationDtos.CrossHostelAccessDto>> list() {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(delegationService.listCrossHostel(actor));
    }

    @PatchMapping("/{id}/approve")
    public ResponseEntity<DelegationDtos.CrossHostelAccessDto> approve(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(delegationService.decideCrossHostel(actor, id, true));
    }

    @PatchMapping("/{id}/reject")
    public ResponseEntity<DelegationDtos.CrossHostelAccessDto> reject(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(delegationService.decideCrossHostel(actor, id, false));
    }

    @GetMapping("/{id}/data")
    public ResponseEntity<DelegationDtos.CrossHostelDataDto> fetchData(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(delegationService.fetchScopedData(actor, id));
    }
}
