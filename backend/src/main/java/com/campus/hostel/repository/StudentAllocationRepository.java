package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.StudentAllocation;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface StudentAllocationRepository extends JpaRepository<StudentAllocation, UUID> {
    Optional<StudentAllocation> findByStudentIdAndCurrentTrue(UUID studentId);
    Page<StudentAllocation> findByHostelIdOrderByAllocatedAtDesc(Long hostelId, Pageable pageable);
    Page<StudentAllocation> findByStudentIdOrderByAllocatedAtDesc(UUID studentId, Pageable pageable);
}
