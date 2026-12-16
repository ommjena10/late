package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.LateEntryUsage;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;
import java.util.UUID;

public interface LateEntryUsageRepository extends JpaRepository<LateEntryUsage, UUID> {

    Optional<LateEntryUsage> findByStudentIdAndUsageYearAndUsageMonth(UUID studentId, int usageYear, int usageMonth);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT u FROM LateEntryUsage u WHERE u.student.id = :studentId AND u.usageYear = :year AND u.usageMonth = :month")
    Optional<LateEntryUsage> findForUpdate(
            @Param("studentId") UUID studentId,
            @Param("year") int year,
            @Param("month") int month);
}
