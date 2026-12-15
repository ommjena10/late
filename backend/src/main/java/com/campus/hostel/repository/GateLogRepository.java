package com.campus.hostel.repository;

import com.campus.hostel.entity.EntryStatus;
import com.campus.hostel.entity.GateLog;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.OffsetDateTime;
import java.util.List;
import java.util.UUID;

public interface GateLogRepository extends JpaRepository<GateLog, UUID> {

    List<GateLog> findTop50ByScannedBy_IdOrderByEntryTimeDesc(UUID guardId);

    List<GateLog> findByStudent_RegdNoOrderByEntryTimeDesc(String regdNo);

    List<GateLog> findByStudent_HostelNoIgnoreCaseAndStatusAndWardenReviewedOrderByEntryTimeDesc(
            String hostelNo,
            EntryStatus status,
            boolean wardenReviewed
    );

    List<GateLog> findTop50ByStudent_HostelNoIgnoreCaseOrderByEntryTimeDesc(String hostelNo);

    @Query("""
            SELECT g FROM GateLog g
            JOIN FETCH g.student s
            WHERE (:hostelNo IS NULL OR UPPER(s.hostelNo) = UPPER(:hostelNo))
              AND (:status IS NULL OR g.status = :status)
              AND (:regdNo IS NULL OR UPPER(s.regdNo) = UPPER(:regdNo))
              AND (:fromTime IS NULL OR g.entryTime >= :fromTime)
              AND (:toTime IS NULL OR g.entryTime < :toTime)
            ORDER BY g.entryTime DESC
            """)
    List<GateLog> searchLogs(
            @Param("hostelNo") String hostelNo,
            @Param("status") EntryStatus status,
            @Param("regdNo") String regdNo,
            @Param("fromTime") OffsetDateTime fromTime,
            @Param("toTime") OffsetDateTime toTime
    );
}
