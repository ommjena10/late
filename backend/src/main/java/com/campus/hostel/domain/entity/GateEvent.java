package com.campus.hostel.domain.entity;

import com.campus.hostel.domain.enums.EntryStatus;
import com.campus.hostel.domain.enums.GateAction;
import com.campus.hostel.domain.enums.GateDecision;
import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "gate_events")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class GateEvent {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "student_id", nullable = false)
    private Student student;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "hostel_id", nullable = false)
    private Hostel hostel;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "guard_user_id", nullable = false)
    private User guardUser;

    @Column(name = "guard_name", length = 120, nullable = false)
    private String guardName;

    @Enumerated(EnumType.STRING)
    @Column(length = 10, nullable = false)
    private GateAction action;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private GateDecision decision;

    @Enumerated(EnumType.STRING)
    @Column(name = "entry_status", length = 30, nullable = false)
    private EntryStatus entryStatus;

    @Column(columnDefinition = "TEXT")
    private String reason;

    @Column(name = "is_manual_correction", nullable = false)
    @Builder.Default
    private boolean manualCorrection = false;

    @Column(name = "correction_reason", columnDefinition = "TEXT")
    private String correctionReason;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "permission_id")
    private PermissionRequest permission;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "late_entry_request_id")
    private LateEntryRequest lateEntryRequest;

    @Column(name = "idempotency_key", length = 100, unique = true)
    private String idempotencyKey;

    @Column(name = "scanned_at", nullable = false)
    @Builder.Default
    private Instant scannedAt = Instant.now();
}
