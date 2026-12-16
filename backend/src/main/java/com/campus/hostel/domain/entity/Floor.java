package com.campus.hostel.domain.entity;

import jakarta.persistence.*;
import lombok.*;

@Entity
@Table(name = "floors", uniqueConstraints = @UniqueConstraint(columnNames = {"building_id", "floor_number"}))
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
@Builder
public class Floor {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(fetch = FetchType.LAZY, optional = false)
    @JoinColumn(name = "building_id", nullable = false)
    private Building building;

    @Column(name = "floor_number", nullable = false)
    private int floorNumber;

    @Column(length = 40)
    private String label;
}
