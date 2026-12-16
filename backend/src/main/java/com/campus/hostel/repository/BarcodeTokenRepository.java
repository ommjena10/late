package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.BarcodeToken;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Optional;
import java.util.UUID;

public interface BarcodeTokenRepository extends JpaRepository<BarcodeToken, UUID> {

    Optional<BarcodeToken> findFirstByStudentIdAndActiveTrueOrderByIssuedAtDesc(UUID studentId);

    @Query("""
        SELECT b FROM BarcodeToken b
        JOIN FETCH b.student s
        LEFT JOIN FETCH s.hostel
        WHERE b.token = :token AND b.active = true
    """)
    Optional<BarcodeToken> findActiveByTokenWithStudent(@Param("token") String token);
}
