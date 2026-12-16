package com.campus.hostel.domain.entity;

import com.campus.hostel.domain.enums.MovementStatus;
import com.campus.hostel.domain.enums.ResidenceType;
import jakarta.persistence.*;
import lombok.*;

import java.time.Instant;
import java.util.UUID;

@Entity
@Table(name = "students")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Student {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    private UUID id;

    @OneToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "user_id", unique = true)
    private User user;

    @Column(name = "registration_number", length = 40, nullable = false, unique = true)
    private String registrationNumber;

    @Column(length = 120, nullable = false)
    private String name;

    @Column(length = 150)
    private String email;

    @Column(length = 20)
    private String phone;

    @Column(name = "guardian_phone", length = 20)
    private String guardianPhone;

    @Enumerated(EnumType.STRING)
    @Column(name = "residence_type", length = 20, nullable = false)
    @Builder.Default
    private ResidenceType residenceType = ResidenceType.HOSTELLER;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "hostel_id")
    private Hostel hostel;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "room_id")
    private Room room;

    @Column(name = "room_number", length = 20)
    private String roomNumber;

    @Column(name = "block_label", length = 50)
    private String blockLabel;

    @Column(length = 80)
    private String department;

    @Column(name = "year_semester", length = 40)
    private String yearSemester;

    @Column(length = 20)
    private String section;

    @Enumerated(EnumType.STRING)
    @Column(name = "movement_status", length = 30, nullable = false)
    @Builder.Default
    private MovementStatus movementStatus = MovementStatus.INSIDE_HOSTEL;

    @Column(name = "late_strike_count", nullable = false)
    @Builder.Default
    private int lateStrikeCount = 0;

    @Column(name = "is_flagged", nullable = false)
    @Builder.Default
    private boolean flagged = false;

    @Column(name = "flag_reason", columnDefinition = "TEXT")
    private String flagReason;

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private boolean active = true;

    @Column(name = "soft_deleted_at")
    private Instant softDeletedAt;

    @Column(name = "created_at", nullable = false)
    @Builder.Default
    private Instant createdAt = Instant.now();

    @Column(name = "updated_at", nullable = false)
    @Builder.Default
    private Instant updatedAt = Instant.now();
}
