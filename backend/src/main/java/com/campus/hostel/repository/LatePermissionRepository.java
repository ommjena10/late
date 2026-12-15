package com.campus.hostel.repository;

import com.campus.hostel.entity.LatePermission;
import com.campus.hostel.entity.PermissionStatus;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.LocalDate;
import java.time.LocalTime;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface LatePermissionRepository extends JpaRepository<LatePermission, UUID> {

    Optional<LatePermission> findFirstByStudent_RegdNoAndValidDateAndStatusAndUsedFalseAndValidUntilGreaterThanEqualOrderByCreatedAtDesc(
            String regdNo,
            LocalDate validDate,
            PermissionStatus status,
            LocalTime currentTime
    );

    List<LatePermission> findByStudent_RegdNoOrderByCreatedAtDesc(String regdNo);

    List<LatePermission> findByStatusOrderByCreatedAtDesc(PermissionStatus status);

    List<LatePermission> findByValidDateAndStatusOrderByCreatedAtDesc(LocalDate validDate, PermissionStatus status);

    List<LatePermission> findByStudent_HostelNoIgnoreCaseAndStatusOrderByCreatedAtDesc(String hostelNo, PermissionStatus status);
}
