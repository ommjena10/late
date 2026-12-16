package com.campus.hostel.domain.entity;

import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "system_settings")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class SystemSettings {

    @Id
    private Integer id;

    @Column(name = "late_entry_monthly_limit", nullable = false)
    @Builder.Default
    private int lateEntryMonthlyLimit = 5;

    @Column(name = "curfew_hour", nullable = false)
    @Builder.Default
    private int curfewHour = 22;

    @Column(name = "curfew_minute", nullable = false)
    @Builder.Default
    private int curfewMinute = 0;

    @Column(name = "grace_minutes", nullable = false)
    @Builder.Default
    private int graceMinutes = 10;

    @Column(name = "push_notifications_enabled", nullable = false)
    @Builder.Default
    private boolean pushNotificationsEnabled = true;

    @Column(name = "maintenance_mode", nullable = false)
    @Builder.Default
    private boolean maintenanceMode = false;

    @Column(name = "updated_by_id")
    private UUID updatedById;

    @Column(name = "updated_at", nullable = false)
    @Builder.Default
    private Instant updatedAt = Instant.now();
}
