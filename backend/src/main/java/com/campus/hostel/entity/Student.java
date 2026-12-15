package com.campus.hostel.entity;

import jakarta.persistence.*;
import lombok.*;

@Entity
@Table(name = "students")
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Student {

    @Id
    @Column(name = "regd_no", length = 40, nullable = false)
    private String regdNo;

    @Column(length = 120, nullable = false)
    private String name;

    @Column(name = "phone_no", length = 20)
    private String phoneNo;

    @Column(name = "guardian_phone", length = 20)
    private String guardianPhone;

    @Column(name = "hostel_no", length = 30, nullable = false)
    private String hostelNo;

    @Column(name = "room_no", length = 20)
    private String roomNo;

    @Column(length = 80)
    private String department;

    @Column(name = "late_strike_count", nullable = false)
    @Builder.Default
    private int lateStrikeCount = 0;

    @Column(name = "is_blocked", nullable = false)
    @Builder.Default
    private boolean blocked = false;

    @Column(name = "block_reason", columnDefinition = "TEXT")
    private String blockReason;
}
