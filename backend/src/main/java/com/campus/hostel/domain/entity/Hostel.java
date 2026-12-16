package com.campus.hostel.domain.entity;

import com.campus.hostel.domain.enums.HostelType;
import jakarta.persistence.*;
import lombok.*;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalTime;

@Entity
@Table(name = "hostels")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Hostel {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "hostel_code", length = 30, nullable = false, unique = true)
    private String hostelCode;

    @Column(length = 100, nullable = false, unique = true)
    private String name;

    @Column(name = "block_label", length = 50, nullable = false)
    private String blockLabel;

    @Enumerated(EnumType.STRING)
    @Column(name = "hostel_type", length = 20, nullable = false)
    private HostelType hostelType;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(precision = 3, scale = 2, nullable = false)
    @Builder.Default
    private BigDecimal rating = new BigDecimal("4.50");

    @Column(name = "floors_count", nullable = false)
    @Builder.Default
    private int floorsCount = 1;

    @Column(name = "beds_per_room", nullable = false)
    @Builder.Default
    private int bedsPerRoom = 2;

    @Column(name = "monthly_fee", precision = 10, scale = 2, nullable = false)
    @Builder.Default
    private BigDecimal monthlyFee = new BigDecimal("4500.00");

    @Column(name = "curfew_time", nullable = false)
    @Builder.Default
    private LocalTime curfewTime = LocalTime.of(22, 0);

    @Column(name = "grace_minutes", nullable = false)
    @Builder.Default
    private int graceMinutes = 10;

    @Column(length = 64, nullable = false)
    @Builder.Default
    private String timezone = "Asia/Kolkata";

    @Column(columnDefinition = "TEXT")
    private String amenities;

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private boolean active = true;

    @Column(name = "created_at", nullable = false)
    @Builder.Default
    private Instant createdAt = Instant.now();
}
