package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.AttendanceCorrection;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.UUID;

public interface AttendanceCorrectionRepository extends JpaRepository<AttendanceCorrection, UUID> {
    List<AttendanceCorrection> findByAttendanceRecordIdOrderByEditedAtDesc(UUID recordId);
}
