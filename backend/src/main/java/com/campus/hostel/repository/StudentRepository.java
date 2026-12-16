package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.Student;
import com.campus.hostel.domain.enums.MovementStatus;
import jakarta.persistence.LockModeType;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface StudentRepository extends JpaRepository<Student, UUID> {

    @Query("""
        SELECT s FROM Student s
        LEFT JOIN FETCH s.hostel
        LEFT JOIN FETCH s.user
        WHERE s.softDeletedAt IS NULL AND s.user.id = :userId
    """)
    Optional<Student> findByUserIdWithHostel(@Param("userId") UUID userId);

    @Query("""
        SELECT s FROM Student s
        LEFT JOIN FETCH s.hostel
        WHERE s.softDeletedAt IS NULL AND LOWER(s.registrationNumber) = LOWER(:regNo)
    """)
    Optional<Student> findByRegistrationNumberIgnoreCase(@Param("regNo") String regNo);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT s FROM Student s WHERE s.id = :id")
    Optional<Student> findByIdForUpdate(@Param("id") UUID id);

    boolean existsByRegistrationNumberIgnoreCase(String registrationNumber);

    List<Student> findByHostelIdAndActiveTrueAndSoftDeletedAtIsNullOrderByNameAsc(Long hostelId);

    long countByHostelIdAndActiveTrueAndSoftDeletedAtIsNull(Long hostelId);

    long countByHostelIdAndActiveTrueAndSoftDeletedAtIsNullAndMovementStatus(Long hostelId, MovementStatus status);

    @Query("""
        SELECT s FROM Student s
        LEFT JOIN FETCH s.hostel
        WHERE s.softDeletedAt IS NULL AND s.active = true
          AND (:allHostels = true OR s.hostel.id IN :hostelIds)
          AND (:q = '' OR LOWER(s.name) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(s.registrationNumber) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(COALESCE(s.roomNumber, '')) LIKE LOWER(CONCAT('%', :q, '%')))
        ORDER BY s.name ASC
    """)
    Page<Student> searchStudents(
            @Param("allHostels") boolean allHostels,
            @Param("hostelIds") List<Long> hostelIds,
            @Param("q") String q,
            Pageable pageable);

    @Query("""
        SELECT s FROM Student s
        LEFT JOIN FETCH s.hostel
        WHERE s.softDeletedAt IS NULL AND s.active = true
          AND (:allHostels = true OR s.hostel.id IN :hostelIds)
          AND (:q = '' OR LOWER(s.name) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(s.registrationNumber) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(COALESCE(s.roomNumber, '')) LIKE LOWER(CONCAT('%', :q, '%')))
          AND (:hasCursor = false OR s.name > :cursorName OR (s.name = :cursorName AND s.id > :cursorId))
        ORDER BY s.name ASC, s.id ASC
    """)
    List<Student> findCursorStudents(
            @Param("allHostels") boolean allHostels,
            @Param("hostelIds") List<Long> hostelIds,
            @Param("q") String q,
            @Param("hasCursor") boolean hasCursor,
            @Param("cursorName") String cursorName,
            @Param("cursorId") UUID cursorId,
            Pageable pageable);
}
