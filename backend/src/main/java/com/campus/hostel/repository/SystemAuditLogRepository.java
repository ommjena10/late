package com.campus.hostel.repository;

import com.campus.hostel.entity.SystemAuditLog;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface SystemAuditLogRepository extends JpaRepository<SystemAuditLog, Long> {
    List<SystemAuditLog> findTop100ByOrderByCreatedAtDesc();
}
