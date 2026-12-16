package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.GateEvent;
import com.campus.hostel.domain.enums.GateAction;
import com.campus.hostel.domain.enums.GateDecision;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface GateEventRepository extends JpaRepository<GateEvent, UUID> {

    Optional<GateEvent> findByIdempotencyKey(String idempotencyKey);

    Optional<GateEvent> findFirstByStudentIdOrderByScannedAtDesc(UUID studentId);

    Optional<GateEvent> findFirstByStudentIdAndDecisionInOrderByScannedAtDesc(
            UUID studentId, List<GateDecision> decisions);

    boolean existsByStudentIdAndActionAndDecisionInAndScannedAtBetween(
            UUID studentId, GateAction action, List<GateDecision> decisions, Instant from, Instant to);

    @Query(
        value = """
            SELECT g FROM GateEvent g
            JOIN FETCH g.student s
            JOIN FETCH g.hostel h
            WHERE (:allHostels = true OR g.hostel.id IN :hostelIds)
              AND (:studentId IS NULL OR g.student.id = :studentId)
              AND (:decision IS NULL OR g.decision = :decision)
              AND (:action IS NULL OR g.action = :action)
              AND (:q = '' OR LOWER(s.name) LIKE LOWER(CONCAT('%', :q, '%'))
                   OR LOWER(s.registrationNumber) LIKE LOWER(CONCAT('%', :q, '%'))
                   OR LOWER(COALESCE(s.roomNumber, '')) LIKE LOWER(CONCAT('%', :q, '%')))
            ORDER BY g.scannedAt DESC
        """,
        countQuery = """
            SELECT COUNT(g) FROM GateEvent g
            JOIN g.student s
            WHERE (:allHostels = true OR g.hostel.id IN :hostelIds)
              AND (:studentId IS NULL OR g.student.id = :studentId)
              AND (:decision IS NULL OR g.decision = :decision)
              AND (:action IS NULL OR g.action = :action)
              AND (:q = '' OR LOWER(s.name) LIKE LOWER(CONCAT('%', :q, '%'))
                   OR LOWER(s.registrationNumber) LIKE LOWER(CONCAT('%', :q, '%'))
                   OR LOWER(COALESCE(s.roomNumber, '')) LIKE LOWER(CONCAT('%', :q, '%')))
        """
    )
    Page<GateEvent> searchEvents(
            @Param("allHostels") boolean allHostels,
            @Param("hostelIds") List<Long> hostelIds,
            @Param("studentId") UUID studentId,
            @Param("decision") GateDecision decision,
            @Param("action") GateAction action,
            @Param("q") String q,
            Pageable pageable);

    @Query("""
        SELECT g FROM GateEvent g
        JOIN FETCH g.student s
        JOIN FETCH g.hostel h
        WHERE (:allHostels = true OR g.hostel.id IN :hostelIds)
          AND (:studentId IS NULL OR g.student.id = :studentId)
          AND (:decision IS NULL OR g.decision = :decision)
          AND (:action IS NULL OR g.action = :action)
          AND (:q = '' OR LOWER(s.name) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(s.registrationNumber) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(COALESCE(s.roomNumber, '')) LIKE LOWER(CONCAT('%', :q, '%')))
          AND (:hasCursor = false OR g.scannedAt < :cursorTs OR (g.scannedAt = :cursorTs AND g.id < :cursorId))
        ORDER BY g.scannedAt DESC, g.id DESC
    """)
    List<GateEvent> findCursorEvents(
            @Param("allHostels") boolean allHostels,
            @Param("hostelIds") List<Long> hostelIds,
            @Param("studentId") UUID studentId,
            @Param("decision") GateDecision decision,
            @Param("action") GateAction action,
            @Param("q") String q,
            @Param("hasCursor") boolean hasCursor,
            @Param("cursorTs") Instant cursorTs,
            @Param("cursorId") UUID cursorId,
            Pageable pageable);

    long countByScannedAtBetween(Instant start, Instant end);
}
