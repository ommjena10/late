package com.campus.hostel.dto;

import com.campus.hostel.domain.enums.ImportJobStatus;
import com.campus.hostel.domain.enums.ImportJobType;

import java.time.Instant;
import java.util.List;
import java.util.UUID;

public final class ImportDtos {
    private ImportDtos() {}

    public record ImportIssueDto(
            int row,
            String message,
            String rawPayload
    ) {}

    public record ImportPreviewResponse(
            int totalRows,
            int validCount,
            int invalidCount,
            List<ImportIssueDto> issues
    ) {}

    public record ImportJobDto(
            UUID id,
            ImportJobType jobType,
            String fileName,
            ImportJobStatus status,
            int totalRows,
            int processedRows,
            int successCount,
            int failureCount,
            double progress,
            Instant createdAt,
            Instant completedAt,
            List<ImportIssueDto> issues
    ) {}
}
