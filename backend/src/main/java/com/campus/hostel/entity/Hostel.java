package com.campus.hostel.entity;

import jakarta.persistence.*;
import lombok.*;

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

    @Column(name = "hostel_no", length = 30, unique = true, nullable = false)
    private String hostelNo;

    @Column(length = 100, nullable = false)
    private String name;

    @Enumerated(EnumType.STRING)
    @Column(name = "hostel_type", length = 30, nullable = false)
    private HostelType hostelType;

    @Column(name = "curfew_time", nullable = false)
    @Builder.Default
    private LocalTime curfewTime = LocalTime.of(21, 5);
}
