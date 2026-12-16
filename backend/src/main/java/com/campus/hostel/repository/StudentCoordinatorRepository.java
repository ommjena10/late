package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.StudentCoordinator;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface StudentCoordinatorRepository extends JpaRepository<StudentCoordinator, UUID> {
    Optional<StudentCoordinator> findByUserId(UUID userId);
    List<StudentCoordinator> findByHostelIdAndActiveTrue(Long hostelId);
}
