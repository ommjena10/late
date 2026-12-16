package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.CrossHostelAccess;
import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.domain.enums.CrossHostelStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface CrossHostelAccessRepository extends JpaRepository<CrossHostelAccess, UUID> {

    @Query("""
        SELECT c FROM CrossHostelAccess c
        JOIN FETCH c.requester
        JOIN FETCH c.targetHostel
        WHERE c.id = :id
    """)
    Optional<CrossHostelAccess> findByIdWithDetails(@Param("id") UUID id);

    @Query("""
        SELECT c FROM CrossHostelAccess c
        JOIN FETCH c.requester
        JOIN FETCH c.targetHostel
        WHERE c.requester.id = :userId OR c.targetHostel.id IN :hostelIds
        ORDER BY c.createdAt DESC
    """)
    List<CrossHostelAccess> findForUserAndManagedHostels(@Param("userId") UUID userId, @Param("hostelIds") List<Long> hostelIds);

    @Query("""
        SELECT c FROM CrossHostelAccess c
        JOIN FETCH c.requester
        JOIN FETCH c.targetHostel
        ORDER BY c.createdAt DESC
    """)
    List<CrossHostelAccess> findAllWithDetails();

    boolean existsByRequesterIdAndTargetHostelIdAndStatusAndExpiresAtAfter(
            UUID requesterId, Long targetHostelId, CrossHostelStatus status, Instant now);

    boolean existsByRequesterIdAndTargetHostelIdAndScopeAndStatusAndExpiresAtAfter(
            UUID requesterId, Long targetHostelId, CrossHostelScope scope, CrossHostelStatus status, Instant now);

    List<CrossHostelAccess> findByStatusAndExpiresAtBefore(CrossHostelStatus status, Instant now);
}
