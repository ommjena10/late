package com.campus.hostel.service;

import com.campus.hostel.config.AppProperties;
import com.campus.hostel.domain.entity.BarcodeToken;
import com.campus.hostel.domain.entity.Student;
import com.campus.hostel.repository.BarcodeTokenRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import javax.crypto.Mac;
import javax.crypto.spec.SecretKeySpec;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.Instant;
import java.util.Base64;
import java.util.HexFormat;
import java.util.Optional;

@Service
@RequiredArgsConstructor
public class BarcodeService {

    private final BarcodeTokenRepository barcodeTokenRepository;
    private final AppProperties appProperties;
    private final SecureRandom secureRandom = new SecureRandom();

    @Transactional
    public BarcodeToken getOrIssueActiveToken(Student student) {
        return barcodeTokenRepository.findFirstByStudentIdAndActiveTrueOrderByIssuedAtDesc(student.getId())
                .orElseGet(() -> issueNewToken(student));
    }

    @Transactional
    public BarcodeToken issueNewToken(Student student) {
        barcodeTokenRepository.findFirstByStudentIdAndActiveTrueOrderByIssuedAtDesc(student.getId())
                .ifPresent(existing -> {
                    existing.setActive(false);
                    existing.setRevokedAt(Instant.now());
                    barcodeTokenRepository.save(existing);
                });

        byte[] randomBytes = new byte[18];
        secureRandom.nextBytes(randomBytes);
        // Opaque token with zero personal PII embedded
        String token = "HMS-" + Base64.getUrlEncoder().withoutPadding().encodeToString(randomBytes);
        String signature = sign(token, student.getId().toString());

        return barcodeTokenRepository.save(BarcodeToken.builder()
                .student(student)
                .token(token)
                .signature(signature)
                .active(true)
                .issuedAt(Instant.now())
                .build());
    }

    @Transactional(readOnly = true)
    public Optional<Student> verifyOpaqueToken(String rawPayload) {
        if (rawPayload == null || rawPayload.isBlank()) {
            return Optional.empty();
        }
        String trimmed = rawPayload.trim();
        String tokenPart = trimmed;
        String sigPart = null;
        if (trimmed.contains(".")) {
            int dot = trimmed.indexOf('.');
            tokenPart = trimmed.substring(0, dot);
            sigPart = trimmed.substring(dot + 1);
        }

        Optional<BarcodeToken> found = barcodeTokenRepository.findActiveByTokenWithStudent(tokenPart);
        if (found.isEmpty()) {
            return Optional.empty();
        }
        BarcodeToken bt = found.get();
        String expectedSig = sign(bt.getToken(), bt.getStudent().getId().toString());
        if (!MessageDigest.isEqual(
                expectedSig.getBytes(StandardCharsets.UTF_8),
                bt.getSignature().getBytes(StandardCharsets.UTF_8))) {
            return Optional.empty();
        }
        if (sigPart != null && !MessageDigest.isEqual(
                expectedSig.getBytes(StandardCharsets.UTF_8),
                sigPart.getBytes(StandardCharsets.UTF_8))) {
            return Optional.empty();
        }
        return Optional.of(bt.getStudent());
    }

    public String formatQrPayload(BarcodeToken bt) {
        return bt.getToken() + "." + bt.getSignature();
    }

    private String sign(String token, String studentId) {
        try {
            String secret = appProperties.getBarcode().getHmacSecret();
            if (secret == null || secret.isBlank()) {
                secret = "default-dev-barcode-secret";
            }
            Mac mac = Mac.getInstance("HmacSHA256");
            mac.init(new SecretKeySpec(secret.getBytes(StandardCharsets.UTF_8), "HmacSHA256"));
            byte[] raw = mac.doFinal((token + ":" + studentId).getBytes(StandardCharsets.UTF_8));
            return HexFormat.of().formatHex(raw).substring(0, 24);
        } catch (Exception ex) {
            throw new IllegalStateException("Failed to sign barcode token", ex);
        }
    }
}
