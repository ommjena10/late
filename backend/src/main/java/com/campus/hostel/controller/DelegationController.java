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

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@RestController
@RequestMapping("/api/v1/warden/delegations")
@RequiredArgsConstructor
public class DelegationController {

    private final DelegationService delegationService;
    private final AccessControlService accessControlService;

    @GetMapping("/suggestions")
    public ResponseEntity<List<DelegationDtos.CoverSuggestionDto>> suggestions(
            @RequestParam(required = false) LocalDate from,
            @RequestParam(required = false) LocalDate to) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(delegationService.suggestCovers(actor, from, to));
    }

    @PostMapping
    public ResponseEntity<DelegationDtos.DelegationDto> create(
            @Valid @RequestBody DelegationDtos.CreateDelegationRequest request) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.status(HttpStatus.CREATED).body(delegationService.createDelegation(actor, request));
    }

    @GetMapping
    public ResponseEntity<List<DelegationDtos.DelegationDto>> list() {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(delegationService.listDelegations(actor));
    }

    @PatchMapping("/{id}/approve")
    public ResponseEntity<DelegationDtos.DelegationDto> approve(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(delegationService.approveDelegation(actor, id, true));
    }

    @PatchMapping("/{id}/reject")
    public ResponseEntity<DelegationDtos.DelegationDto> reject(@PathVariable UUID id) {
        User actor = accessControlService.requireCurrentUserEntity();
        return ResponseEntity.ok(delegationService.approveDelegation(actor, id, false));
    }
}
