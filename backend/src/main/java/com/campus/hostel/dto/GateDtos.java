package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.EntryStatus;
import com.campus.hostel.domain.enums.GateAction;
import com.campus.hostel.domain.enums.GateDecision;
import com.fasterxml.jackson.annotation.JsonAlias;

import java.time.Instant;
import java.util.UUID;

public final class GateDtos {
    private GateDtos() {}

    public record GateScanRequest(
            @JsonAlias("token")
            String barcodeToken,
            String studentCode,
            UUID studentId,
            GateAction action,
            String correctionReason,
            String idempotencyKey,
            Long gateHostelId
    ) {
        public GateScanRequest(
                String barcodeToken,
                String studentCode,
                UUID studentId,
                GateAction action,
                String correctionReason,
                String idempotencyKey) {
            this(barcodeToken, studentCode, studentId, action, correctionReason, idempotencyKey, null);
        }
    }

    public record GateEventDto(
            UUID id,
            UUID studentId,
            String studentCode,
            String studentName,
            Long hostelId,
            String hostelName,
            String roomNumber,
            GateAction action,
            boolean entering,
            GateDecision decision,
            EntryStatus entryStatus,
            boolean allowed,
            String statusColor,
            String reason,
            boolean manualCorrection,
            String correctionReason,
            String guardName,
            Instant scannedAt
    ) {}
}
