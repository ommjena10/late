package com.campus.hostel.domain.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(
        name = "late_entry_usage",
        uniqueConstraints = @UniqueConstraint(columnNames = {"student_id", "usage_year", "usage_month"})
)
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class LateEntryUsage {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "student_id", nullable = false)
    private Student student;

    @Column(name = "usage_year", nullable = false)
    private int usageYear;

    @Column(name = "usage_month", nullable = false)
    private int usageMonth;

    @Column(name = "approved_count", nullable = false)
    @Builder.Default
    private int approvedCount = 0;

    @Column(name = "override_count", nullable = false)
    @Builder.Default
    private int overrideCount = 0;

    @Column(name = "updated_at", nullable = false)
    @Builder.Default
    private Instant updatedAt = Instant.now();
}
