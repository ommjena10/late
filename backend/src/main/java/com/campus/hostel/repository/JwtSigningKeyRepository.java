package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.JwtSigningKey;
import org.springframework.data.jpa.repository.JpaRepository;

import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface JwtSigningKeyRepository extends JpaRepository<JwtSigningKey, UUID> {
    Optional<JwtSigningKey> findFirstByActiveTrueOrderByKeyVersionDesc();
    Optional<JwtSigningKey> findByKeyId(String keyId);
    List<JwtSigningKey> findByActiveTrueOrValidUntilAfter(Instant now);
}
