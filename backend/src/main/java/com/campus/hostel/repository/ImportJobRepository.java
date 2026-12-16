package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.ImportJob;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface ImportJobRepository extends JpaRepository<ImportJob, UUID> {
    Optional<ImportJob> findByIdempotencyKey(String idempotencyKey);
    Page<ImportJob> findAllByOrderByCreatedAtDesc(Pageable pageable);
}
