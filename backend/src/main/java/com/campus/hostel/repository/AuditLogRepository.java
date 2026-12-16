package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.AuditLog;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;

public interface AuditLogRepository extends JpaRepository<AuditLog, Long> {

    @Query("""
        SELECT a FROM AuditLog a
        WHERE (:q = '' OR LOWER(a.action) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(a.actorName) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(COALESCE(a.entityType, '')) LIKE LOWER(CONCAT('%', :q, '%')))
        ORDER BY a.createdAt DESC
    """)
    Page<AuditLog> searchLogs(@Param("q") String q, Pageable pageable);

    @Query("""
        SELECT a FROM AuditLog a
        WHERE (:q = '' OR LOWER(a.action) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(a.actorName) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(COALESCE(a.entityType, '')) LIKE LOWER(CONCAT('%', :q, '%')))
          AND (:hasCursor = false OR a.createdAt < :cursorTs OR (a.createdAt = :cursorTs AND a.id < :cursorId))
        ORDER BY a.createdAt DESC, a.id DESC
    """)
    List<AuditLog> findCursorLogs(
            @Param("q") String q,
            @Param("hasCursor") boolean hasCursor,
            @Param("cursorTs") Instant cursorTs,
            @Param("cursorId") Long cursorId,
            Pageable pageable);
}
