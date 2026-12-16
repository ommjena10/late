package com.campus.hostel.domain.entity;

import jakarta.persistence.*;
import lombok.*;

@Entity
@Table(name = "beds", uniqueConstraints = @UniqueConstraint(columnNames = {"room_id", "bed_label"}))
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Bed {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "room_id", nullable = false)
    private Room room;

    @Column(name = "bed_label", length = 20, nullable = false)
    private String bedLabel;

    @Column(name = "is_occupied", nullable = false)
    @Builder.Default
    private boolean occupied = false;

    @Column(name = "is_active", nullable = false)
    @Builder.Default
    private boolean active = true;
}
