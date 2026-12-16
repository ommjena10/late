package com.campus.hostel.domain.entity;

import jakarta.persistence.*;
import lombok.*;

@Entity
@Table(name = "rooms", uniqueConstraints = @UniqueConstraint(columnNames = {"hostel_id", "room_number"}))
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Room {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "hostel_id", nullable = false)
    private Hostel hostel;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "floor_id", nullable = false)
    private Floor floor;

    @Column(name = "room_number", length = 20, nullable = false)
    private String roomNumber;

    @Column(nullable = false)
    private int capacity;

    @Column(name = "room_type", length = 20, nullable = false)
    @Builder.Default
    private String roomType = "DOUBLE";

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private boolean active = true;
}
