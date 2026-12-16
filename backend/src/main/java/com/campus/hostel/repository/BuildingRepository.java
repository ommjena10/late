package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.Building;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface BuildingRepository extends JpaRepository<Building, Long> {
    List<Building> findByHostelIdOrderByCodeAsc(Long hostelId);
    Optional<Building> findByHostelIdAndCode(Long hostelId, String code);
}
