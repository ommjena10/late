package com.campus.hostel.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.OffsetDateTime;
import java.util.UUID;

@Entity
@Table(name = "gate_logs")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class GateLog {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "student_regd_no", referencedColumnName = "regd_no", nullable = false)
    private Student student;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "scanned_by_id", nullable = false)
    private AppUser scannedBy;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "permission_id")
    private LatePermission permission;

    @Column(name = "entry_time", nullable = false)
    @Builder.Default
    private OffsetDateTime entryTime = OffsetDateTime.now();

    @Enumerated(EnumType.STRING)
    @Column(length = 30, nullable = false)
    private EntryStatus status;

    @Column(name = "guard_remark", columnDefinition = "TEXT")
    private String guardRemark;

    @Column(name = "warden_reviewed", nullable = false)
    @Builder.Default
    private boolean wardenReviewed = false;

    @Column(name = "warden_note", columnDefinition = "TEXT")
    private String wardenNote;
}
