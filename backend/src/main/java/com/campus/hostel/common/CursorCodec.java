package com.campus.hostel.common;

import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.Base64;
import java.util.UUID;

public final class CursorCodec {
    private CursorCodec() {}

    public record InstantUuidCursor(Instant timestamp, UUID id) {}
    public record InstantLongCursor(Instant timestamp, Long id) {}
    public record NameUuidCursor(String name, UUID id) {}

    public static String encode(Instant ts, UUID id) {
        String raw = ts.getEpochSecond() + ":" + ts.getNano() + "|" + id;
        return Base64.getUrlEncoder().withoutPadding().encodeToString(raw.getBytes(StandardCharsets.UTF_8));
    }

    public static String encode(Instant ts, Long id) {
        String raw = ts.getEpochSecond() + ":" + ts.getNano() + "|" + id;
        return Base64.getUrlEncoder().withoutPadding().encodeToString(raw.getBytes(StandardCharsets.UTF_8));
    }

    public static String encodeNameUuid(String name, UUID id) {
        String raw = Base64.getUrlEncoder().withoutPadding()
                .encodeToString((name != null ? name : "").getBytes(StandardCharsets.UTF_8)) + "|" + id;
        return Base64.getUrlEncoder().withoutPadding().encodeToString(raw.getBytes(StandardCharsets.UTF_8));
    }

    public static InstantUuidCursor decodeInstantUuid(String cursor) {
        if (cursor == null || cursor.isBlank()) return null;
        try {
            String raw = new String(Base64.getUrlDecoder().decode(cursor.trim()), StandardCharsets.UTF_8);
            int bar = raw.indexOf('|');
            if (bar <= 0) return null;
            Instant ts = parseInstantParts(raw.substring(0, bar));
            UUID id = UUID.fromString(raw.substring(bar + 1));
            return new InstantUuidCursor(ts, id);
        } catch (Exception ex) {
            throw ApiException.badRequest("Invalid pagination cursor");
        }
    }

    public static InstantLongCursor decodeInstantLong(String cursor) {
        if (cursor == null || cursor.isBlank()) return null;
        try {
            String raw = new String(Base64.getUrlDecoder().decode(cursor.trim()), StandardCharsets.UTF_8);
            int bar = raw.indexOf('|');
            if (bar <= 0) return null;
            Instant ts = parseInstantParts(raw.substring(0, bar));
            Long id = Long.parseLong(raw.substring(bar + 1));
            return new InstantLongCursor(ts, id);
        } catch (Exception ex) {
            throw ApiException.badRequest("Invalid pagination cursor");
        }
    }

    public static NameUuidCursor decodeNameUuid(String cursor) {
        if (cursor == null || cursor.isBlank()) return null;
        try {
            String raw = new String(Base64.getUrlDecoder().decode(cursor.trim()), StandardCharsets.UTF_8);
            int bar = raw.indexOf('|');
            if (bar < 0) return null;
            String name = new String(Base64.getUrlDecoder().decode(raw.substring(0, bar)), StandardCharsets.UTF_8);
            UUID id = UUID.fromString(raw.substring(bar + 1));
            return new NameUuidCursor(name, id);
        } catch (Exception ex) {
            throw ApiException.badRequest("Invalid pagination cursor");
        }
    }

    private static Instant parseInstantParts(String s) {
        int colon = s.indexOf(':');
        long sec = Long.parseLong(s.substring(0, colon));
        long nano = Long.parseLong(s.substring(colon + 1));
        return Instant.ofEpochSecond(sec, nano);
    }
}
