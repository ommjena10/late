package com.campus.hostel.security;

import com.campus.hostel.config.AppProperties;
import com.campus.hostel.domain.entity.JwtSigningKey;
import com.campus.hostel.domain.entity.User;
import io.jsonwebtoken.*;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import javax.crypto.SecretKey;
import java.security.Key;
import java.time.Instant;
import java.util.Date;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class JwtService {

    private final JwtKeyService jwtKeyService;
    private final AppProperties appProperties;

    public String generateAccessToken(User user) {
        JwtSigningKey activeKey = jwtKeyService.getActiveKey();
        SecretKey secretKey = jwtKeyService.toSecretKey(activeKey);
        Instant now = Instant.now();
        Instant expiry = now.plusMillis(appProperties.getJwt().getAccessExpirationMs());

        return Jwts.builder()
                .header()
                .keyId(activeKey.getKeyId())
                .and()
                .subject(user.getId().toString())
                .claim("code", user.getCode())
                .claim("role", user.getPrimaryRole().name())
                .claim("authorities", List.of("ROLE_" + user.getPrimaryRole().name()))
                .claim("hostelId", user.getPrimaryHostel() != null ? user.getPrimaryHostel().getId() : null)
                .issuedAt(Date.from(now))
                .expiration(Date.from(expiry))
                .signWith(secretKey)
                .compact();
    }

    public Claims parseAndValidate(String token) {
        return Jwts.parser()
                .keyLocator(new LocatorAdapter<Key>() {
                    @Override
                    protected Key locate(JwsHeader header) {
                        String kid = header.getKeyId();
                        return jwtKeyService.resolveVerificationKey(kid)
                                .orElseThrow(() -> new JwtException("Signing key expired or unknown: " + kid));
                    }
                })
                .build()
                .parseSignedClaims(token)
                .getPayload();
    }

    public UUID extractUserId(Claims claims) {
        return UUID.fromString(claims.getSubject());
    }
}
