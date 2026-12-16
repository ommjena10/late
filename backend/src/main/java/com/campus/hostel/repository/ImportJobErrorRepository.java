package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.ImportJobError;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface ImportJobErrorRepository extends JpaRepository<ImportJobError, Long> {
    Page<ImportJobError> findByImportJobIdOrderByRowNumberAsc(UUID jobId, Pageable pageable);
    List<ImportJobError> findByImportJobIdOrderByRowNumberAsc(UUID jobId);
    void deleteByImportJobId(UUID jobId);
}
