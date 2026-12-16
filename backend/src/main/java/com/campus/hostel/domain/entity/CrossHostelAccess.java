package com.campus.hostel.domain.entity;

import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.domain.enums.CrossHostelStatus;
import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "cross_hostel_access")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class CrossHostelAccess {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "requester_user_id", nullable = false)
    private User requester;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "target_hostel_id", nullable = false)
    private Hostel targetHostel;

    @Enumerated(EnumType.STRING)
    @Column(length = 40, nullable = false)
    private CrossHostelScope scope;

    @Column(name = "duration_days", nullable = false)
    private int durationDays;

    @Column(nullable = false, columnDefinition = "TEXT")
    private String reason;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    @Builder.Default
    private CrossHostelStatus status = CrossHostelStatus.PENDING;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "decided_by_id")
    private User decidedBy;

    @Column(name = "approved_at")
    private Instant approvedAt;

    @Column(name = "expires_at")
    private Instant expiresAt;

    @Column(name = "created_at", nullable = false)
    @Builder.Default
    private Instant createdAt = Instant.now();
}
