package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.Floor;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface FloorRepository extends JpaRepository<Floor, Long> {
    List<Floor> findByBuildingIdOrderByFloorNumberAsc(Long buildingId);
    Optional<Floor> findByBuildingIdAndFloorNumber(Long buildingId, int floorNumber);
}
