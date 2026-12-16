package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.AttendanceRecord;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface AttendanceRecordRepository extends JpaRepository<AttendanceRecord, UUID> {

    Optional<AttendanceRecord> findBySessionIdAndStudentId(UUID sessionId, UUID studentId);

    @Query("""
        SELECT r FROM AttendanceRecord r
        JOIN FETCH r.student s
        WHERE r.hostel.id = :hostelId AND r.attendanceDate = :date
        ORDER BY s.name ASC
    """)
    List<AttendanceRecord> findByHostelIdAndDate(@Param("hostelId") Long hostelId, @Param("date") LocalDate date);

    @Query("""
        SELECT r FROM AttendanceRecord r
        JOIN FETCH r.student s
        WHERE r.hostel.id = :hostelId AND r.attendanceDate BETWEEN :from AND :to
        ORDER BY r.attendanceDate DESC, s.name ASC
    """)
    List<AttendanceRecord> findByHostelIdAndDateBetween(
            @Param("hostelId") Long hostelId,
            @Param("from") LocalDate from,
            @Param("to") LocalDate to);

    @Query("""
        SELECT r FROM AttendanceRecord r
        WHERE r.student.id = :studentId AND r.attendanceDate BETWEEN :from AND :to
        ORDER BY r.attendanceDate DESC
    """)
    List<AttendanceRecord> findByStudentIdAndDateBetween(
            @Param("studentId") UUID studentId,
            @Param("from") LocalDate from,
            @Param("to") LocalDate to);
}
