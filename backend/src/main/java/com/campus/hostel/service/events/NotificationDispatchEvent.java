package com.campus.hostel.service.events;

import com.campus.hostel.domain.enums.NotificationKind;

import java.util.UUID;

public record NotificationDispatchEvent(
        UUID recipientUserId,
        String recipientKey,
        Long hostelId,
        String title,
        String body,
        NotificationKind kind
) {}
