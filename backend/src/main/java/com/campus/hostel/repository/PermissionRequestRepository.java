package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.PermissionRequest;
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

public interface PermissionRequestRepository extends JpaRepository<PermissionRequest, UUID> {

    @Query("""
        SELECT p FROM PermissionRequest p
        JOIN FETCH p.student s
        JOIN FETCH p.hostel h
        WHERE p.id = :id
    """)
    Optional<PermissionRequest> findByIdWithDetails(@Param("id") UUID id);

    @Query("""
        SELECT p FROM PermissionRequest p
        JOIN FETCH p.student s
        JOIN FETCH p.hostel h
        WHERE p.student.id = :studentId
          AND (:status IS NULL OR p.status = :status)
        ORDER BY p.createdAt DESC
    """)
    List<PermissionRequest> findByStudentIdAndOptionalStatus(@Param("studentId") UUID studentId, @Param("status") RequestStatus status);

    @Query("""
        SELECT p FROM PermissionRequest p
        JOIN FETCH p.student s
        JOIN FETCH p.hostel h
        WHERE (:hostelId IS NULL OR p.hostel.id = :hostelId)
          AND (:status IS NULL OR p.status = :status)
        ORDER BY p.createdAt DESC
    """)
    List<PermissionRequest> findByHostelAndStatus(@Param("hostelId") Long hostelId, @Param("status") RequestStatus status);

    @Query(
        value = """
            SELECT p FROM PermissionRequest p
            JOIN FETCH p.student s
            JOIN FETCH p.hostel h
            WHERE (:allHostels = true OR p.hostel.id IN :hostelIds)
              AND (:status IS NULL OR p.status = :status)
            ORDER BY p.createdAt DESC
        """,
        countQuery = """
            SELECT COUNT(p) FROM PermissionRequest p
            WHERE (:allHostels = true OR p.hostel.id IN :hostelIds)
              AND (:status IS NULL OR p.status = :status)
        """
    )
    Page<PermissionRequest> findPagedByHostelsAndStatus(
            @Param("allHostels") boolean allHostels,
            @Param("hostelIds") List<Long> hostelIds,
            @Param("status") RequestStatus status,
            Pageable pageable);

    @Query("""
        SELECT p FROM PermissionRequest p
        WHERE p.student.id = :studentId
          AND p.status = 'APPROVED'
          AND p.fromDate <= :today
          AND p.toDate >= :today
        ORDER BY p.createdAt DESC
    """)
    List<PermissionRequest> findActiveApprovedForDate(@Param("studentId") UUID studentId, @Param("today") LocalDate today);

    long countByHostelIdAndStatus(Long hostelId, RequestStatus status);

    long countByStatus(RequestStatus status);

    List<PermissionRequest> findByStatusAndToDateBefore(RequestStatus status, LocalDate date);
}
