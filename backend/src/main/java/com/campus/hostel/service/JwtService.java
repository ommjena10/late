package com.campus.hostel.service;

import com.campus.hostel.entity.AppUser;
import com.campus.hostel.entity.JwtSigningKey;
import com.campus.hostel.repository.JwtSigningKeyRepository;
import io.jsonwebtoken.Claims;
import io.jsonwebtoken.JwsHeader;
import io.jsonwebtoken.JwtException;
import io.jsonwebtoken.Jwts;
import io.jsonwebtoken.LocatorAdapter;
import io.jsonwebtoken.security.Keys;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import javax.crypto.SecretKey;
import java.security.SecureRandom;
import java.time.OffsetDateTime;
import java.util.Base64;
import java.util.Date;
import java.util.UUID;

@Service
public class JwtService {

    private final JwtSigningKeyRepository keyRepository;
    private final String fallbackSecretBase64;
    private final long expirationMs;
    private final SecureRandom secureRandom = new SecureRandom();

    public JwtService(
            JwtSigningKeyRepository keyRepository,
            @Value("${app.jwt.secret}") String fallbackSecretBase64,
            @Value("${app.jwt.expiration-ms:86400000}") long expirationMs
    ) {
        this.keyRepository = keyRepository;
        this.fallbackSecretBase64 = fallbackSecretBase64;
        this.expirationMs = expirationMs;
    }

    public String generateToken(AppUser user) {
        JwtSigningKey activeKey = getOrCreateActiveKey();
        SecretKey signingKey = decodeKey(activeKey.getSecretBase64());
        Date now = new Date();
        Date expiry = new Date(now.getTime() + expirationMs);

        return Jwts.builder()
                .header().keyId(activeKey.getKeyId()).and()
                .subject(user.getId().toString())
                .claim("email", user.getEmail())
                .claim("role", user.getRole().name())
                .claim("name", user.getName())
                .claim("assignedHostelNo", user.getAssignedHostelNo())
                .claim("regdNo", user.getRegdNo())
                .issuedAt(now)
                .expiration(expiry)
                .signWith(signingKey)
                .compact();
    }

    public Claims parseAndValidate(String token) throws JwtException {
        return Jwts.parser()
                .keyLocator(new LocatorAdapter<SecretKey>() {
                    @Override
                    protected SecretKey locate(JwsHeader header) {
                        String kid = header.getKeyId();
                        if (kid != null) {
                            return keyRepository.findByKeyId(kid)
                                    .map(k -> decodeKey(k.getSecretBase64()))
                                    .orElseThrow(() -> new JwtException("Unknown JWT key id: " + kid));
                        }
                        return decodeKey(fallbackSecretBase64);
                    }
                })
                .build()
                .parseSignedClaims(token)
                .getPayload();
    }

    @Transactional
    public JwtSigningKey rotateKey() {
        keyRepository.findFirstByActiveTrueOrderByCreatedAtDesc().ifPresent(current -> {
            current.setActive(false);
            current.setRotatedAt(OffsetDateTime.now());
            keyRepository.save(current);
        });

        byte[] raw = new byte[32];
        secureRandom.nextBytes(raw);
        String newSecret = Base64.getEncoder().encodeToString(raw);
        String newKid = "key-" + UUID.randomUUID().toString().substring(0, 8);

        JwtSigningKey nextKey = JwtSigningKey.builder()
                .keyId(newKid)
                .secretBase64(newSecret)
                .active(true)
                .createdAt(OffsetDateTime.now())
                .build();
        return keyRepository.save(nextKey);
    }

    @Transactional
    public JwtSigningKey getOrCreateActiveKey() {
        return keyRepository.findFirstByActiveTrueOrderByCreatedAtDesc()
                .orElseGet(() -> {
                    JwtSigningKey initial = JwtSigningKey.builder()
                            .keyId("key-initial")
                            .secretBase64(fallbackSecretBase64)
                            .active(true)
                            .createdAt(OffsetDateTime.now())
                            .build();
                    return keyRepository.save(initial);
                });
    }

    private SecretKey decodeKey(String base64) {
        byte[] bytes = Base64.getDecoder().decode(base64);
        return Keys.hmacShaKeyFor(bytes);
    }
}
