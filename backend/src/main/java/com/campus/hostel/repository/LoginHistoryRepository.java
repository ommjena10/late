package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.LoginHistory;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;

public interface LoginHistoryRepository extends JpaRepository<LoginHistory, Long> {
    long countByIdentifierAndSuccessFalseAndCreatedAtAfter(String identifier, Instant since);
    Page<LoginHistory> findAllByOrderByCreatedAtDesc(Pageable pageable);
}
