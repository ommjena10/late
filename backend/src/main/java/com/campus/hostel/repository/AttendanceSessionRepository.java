package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.AttendanceSession;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.util.Optional;
import java.util.UUID;

public interface AttendanceSessionRepository extends JpaRepository<AttendanceSession, UUID> {
    Optional<AttendanceSession> findByHostelIdAndSessionDate(Long hostelId, LocalDate sessionDate);
}
