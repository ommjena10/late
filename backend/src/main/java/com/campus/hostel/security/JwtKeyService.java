package com.campus.hostel.security;

import com.campus.hostel.config.AppProperties;
import com.campus.hostel.domain.entity.JwtSigningKey;
import com.campus.hostel.repository.JwtSigningKeyRepository;
import io.jsonwebtoken.io.Decoders;
import io.jsonwebtoken.security.Keys;
import jakarta.annotation.PostConstruct;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import javax.crypto.SecretKey;
import java.security.SecureRandom;
import java.time.Instant;
import java.time.temporal.ChronoUnit;
import java.util.Base64;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.ConcurrentHashMap;

@Service
@RequiredArgsConstructor
public class JwtKeyService {

    private final JwtSigningKeyRepository keyRepository;
    private final AppProperties appProperties;
    private final SecureRandom secureRandom = new SecureRandom();
    private final Map<String, CachedKey> cache = new ConcurrentHashMap<>();

    private record CachedKey(SecretKey key, boolean active, Instant validUntil) {}

    @PostConstruct
    @Transactional
    public void ensureInitialKey() {
        if (keyRepository.findFirstByActiveTrueOrderByKeyVersionDesc().isEmpty()) {
            String initialSecret = appProperties.getJwt().getSecret();
            if (initialSecret == null || initialSecret.isBlank()) {
                initialSecret = generateBase64Secret();
            }
            JwtSigningKey key = JwtSigningKey.builder()
                    .keyId("hms-key-v1")
                    .keyVersion(1)
                    .secretBase64(initialSecret)
                    .active(true)
                    .createdAt(Instant.now())
                    .build();
            keyRepository.save(key);
        }
        reloadCache();
    }

    @Transactional(readOnly = true)
    public JwtSigningKey getActiveKey() {
        return keyRepository.findFirstByActiveTrueOrderByKeyVersionDesc()
                .orElseThrow(() -> new IllegalStateException("No active JWT signing key found"));
    }

    public SecretKey toSecretKey(JwtSigningKey entity) {
        byte[] keyBytes = Decoders.BASE64.decode(entity.getSecretBase64());
        return Keys.hmacShaKeyFor(keyBytes);
    }

    public Optional<SecretKey> resolveVerificationKey(String kid) {
        if (kid == null || kid.isBlank()) {
            return Optional.of(toSecretKey(getActiveKey()));
        }
        CachedKey cached = cache.get(kid);
        if (cached != null && isValidNow(cached)) {
            return Optional.of(cached.key());
        }
        reloadCache();
        cached = cache.get(kid);
        if (cached != null && isValidNow(cached)) {
            return Optional.of(cached.key());
        }
        return Optional.empty();
    }

    @Transactional
    public JwtSigningKey rotateKey() {
        Instant now = Instant.now();
        Instant overlapUntil = now.plus(appProperties.getJwt().getKeyOverlapMinutes(), ChronoUnit.MINUTES);

        JwtSigningKey current = keyRepository.findFirstByActiveTrueOrderByKeyVersionDesc().orElse(null);
        int nextVersion = 1;
        if (current != null) {
            nextVersion = current.getKeyVersion() + 1;
            current.setActive(false);
            current.setRotatedAt(now);
            current.setValidUntil(overlapUntil);
            keyRepository.save(current);
        }

        JwtSigningKey next = JwtSigningKey.builder()
                .keyId("hms-key-v" + nextVersion + "-" + Long.toHexString(now.toEpochMilli()))
                .keyVersion(nextVersion)
                .secretBase64(generateBase64Secret())
                .active(true)
                .createdAt(now)
                .build();
        JwtSigningKey saved = keyRepository.save(next);
        reloadCache();
        return saved;
    }

    @Transactional(readOnly = true)
    public int getActiveVersion() {
        return getActiveKey().getKeyVersion();
    }

    public void reloadCache() {
        cache.clear();
        for (JwtSigningKey entity : keyRepository.findByActiveTrueOrValidUntilAfter(Instant.now())) {
            cache.put(entity.getKeyId(), new CachedKey(toSecretKey(entity), entity.isActive(), entity.getValidUntil()));
        }
    }

    private boolean isValidNow(CachedKey cached) {
        if (cached.active()) {
            return true;
        }
        return cached.validUntil() != null && cached.validUntil().isAfter(Instant.now());
    }

    private String generateBase64Secret() {
        byte[] bytes = new byte[48];
        secureRandom.nextBytes(bytes);
        return Base64.getEncoder().encodeToString(bytes);
    }
}
