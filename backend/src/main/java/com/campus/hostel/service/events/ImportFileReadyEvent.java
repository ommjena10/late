package com.campus.hostel.service.events;

import java.util.UUID;

public record ImportFileReadyEvent(
        UUID jobId,
        UUID actorId,
        String tempFilePath
) {}
