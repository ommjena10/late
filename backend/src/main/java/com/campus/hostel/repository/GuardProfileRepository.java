package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.GuardProfile;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface GuardProfileRepository extends JpaRepository<GuardProfile, UUID> {
    Optional<GuardProfile> findByUserId(UUID userId);
    List<GuardProfile> findByHostelIdAndActiveTrue(Long hostelId);
}
