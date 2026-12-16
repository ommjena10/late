package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.WardenAssignment;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface WardenAssignmentRepository extends JpaRepository<WardenAssignment, UUID> {
    @Query("SELECT w FROM WardenAssignment w JOIN FETCH w.user JOIN FETCH w.hostel WHERE w.hostel.id = :hostelId AND w.active = true AND w.primary = true")
    Optional<WardenAssignment> findPrimaryActiveByHostelId(@Param("hostelId") Long hostelId);

    @Query("SELECT w FROM WardenAssignment w JOIN FETCH w.hostel WHERE w.user.id = :userId AND w.active = true")
    List<WardenAssignment> findActiveByUserId(@Param("userId") UUID userId);

    @Query("SELECT w FROM WardenAssignment w JOIN FETCH w.user JOIN FETCH w.hostel WHERE w.active = true AND w.primary = true")
    List<WardenAssignment> findAllPrimaryActive();
}
