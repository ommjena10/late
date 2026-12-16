package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.LateEntryRequest;
import com.campus.hostel.domain.enums.RequestStatus;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface LateEntryRequestRepository extends JpaRepository<LateEntryRequest, UUID> {

    @Query("""
        SELECT l FROM LateEntryRequest l
        JOIN FETCH l.student s
        JOIN FETCH l.hostel h
        WHERE l.id = :id
    """)
    Optional<LateEntryRequest> findByIdWithDetails(@Param("id") UUID id);

    @Query("""
        SELECT l FROM LateEntryRequest l
        JOIN FETCH l.student s
        JOIN FETCH l.hostel h
        WHERE l.student.id = :studentId
        ORDER BY l.createdAt DESC
    """)
    List<LateEntryRequest> findByStudentIdWithDetails(@Param("studentId") UUID studentId);

    @Query("""
        SELECT l FROM LateEntryRequest l
        JOIN FETCH l.student s
        JOIN FETCH l.hostel h
        WHERE (:hostelId IS NULL OR l.hostel.id = :hostelId)
          AND (:status IS NULL OR l.status = :status)
        ORDER BY l.createdAt DESC
    """)
    List<LateEntryRequest> findByHostelAndOptionalStatus(@Param("hostelId") Long hostelId, @Param("status") RequestStatus status);

    @Query(
        value = """
            SELECT l FROM LateEntryRequest l
            JOIN FETCH l.student s
            JOIN FETCH l.hostel h
            WHERE (:allHostels = true OR l.hostel.id IN :hostelIds)
              AND (:status IS NULL OR l.status = :status)
            ORDER BY l.createdAt DESC
        """,
        countQuery = """
            SELECT COUNT(l) FROM LateEntryRequest l
            WHERE (:allHostels = true OR l.hostel.id IN :hostelIds)
              AND (:status IS NULL OR l.status = :status)
        """
    )
    Page<LateEntryRequest> findPagedByHostelsAndStatus(
            @Param("allHostels") boolean allHostels,
            @Param("hostelIds") List<Long> hostelIds,
            @Param("status") RequestStatus status,
            Pageable pageable);

    @Query("""
        SELECT l FROM LateEntryRequest l
        JOIN FETCH l.student s
        JOIN FETCH l.hostel h
        WHERE l.status = 'APPROVED'
          AND l.requestDate = :today
          AND (:allHostels = true OR l.hostel.id IN :hostelIds)
        ORDER BY l.expectedReturnTime ASC
    """)
    List<LateEntryRequest> findTodayApproved(
            @Param("allHostels") boolean allHostels,
            @Param("hostelIds") List<Long> hostelIds,
            @Param("today") LocalDate today);

    @Query("""
        SELECT l FROM LateEntryRequest l
        WHERE l.student.id = :studentId
          AND l.status IN ('APPROVED', 'COMPLETED')
          AND l.requestDate = :today
        ORDER BY l.createdAt DESC
    """)
    List<LateEntryRequest> findApprovedForStudentOnDate(@Param("studentId") UUID studentId, @Param("today") LocalDate today);

    long countByHostelIdAndStatus(Long hostelId, RequestStatus status);

    long countByStatusAndRequestDateBetween(RequestStatus status, LocalDate start, LocalDate end);
    long countByRequestDateBetween(LocalDate start, LocalDate end);

    List<LateEntryRequest> findByStatusAndRequestDateBefore(RequestStatus status, LocalDate date);
}
