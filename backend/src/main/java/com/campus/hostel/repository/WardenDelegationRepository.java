package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.WardenDelegation;
import com.campus.hostel.domain.enums.DelegationStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

public interface WardenDelegationRepository extends JpaRepository<WardenDelegation, UUID> {

    @Query("""
        SELECT d FROM WardenDelegation d
        JOIN FETCH d.hostel
        JOIN FETCH d.primaryWarden
        JOIN FETCH d.actingWarden
        WHERE d.status = 'APPROVED'
          AND d.startDate <= :onDate
          AND d.endDate >= :onDate
    """)
    List<WardenDelegation> findActiveOnDate(@Param("onDate") LocalDate onDate);

    @Query("""
        SELECT d FROM WardenDelegation d
        JOIN FETCH d.hostel
        JOIN FETCH d.primaryWarden
        JOIN FETCH d.actingWarden
        WHERE d.status = 'APPROVED'
          AND d.startDate <= :toDate
          AND d.endDate >= :fromDate
    """)
    List<WardenDelegation> findApprovedOverlapping(@Param("fromDate") LocalDate fromDate, @Param("toDate") LocalDate toDate);

    @Query("""
        SELECT d FROM WardenDelegation d
        JOIN FETCH d.hostel
        JOIN FETCH d.primaryWarden
        JOIN FETCH d.actingWarden
        WHERE d.primaryWarden.id = :userId OR d.actingWarden.id = :userId
        ORDER BY d.createdAt DESC
    """)
    List<WardenDelegation> findRelatedToUser(@Param("userId") UUID userId);

    @Query("""
        SELECT d FROM WardenDelegation d
        JOIN FETCH d.hostel
        JOIN FETCH d.primaryWarden
        JOIN FETCH d.actingWarden
        ORDER BY d.createdAt DESC
    """)
    List<WardenDelegation> findAllWithDetails();

    List<WardenDelegation> findByStatusAndEndDateBefore(DelegationStatus status, LocalDate date);
}
