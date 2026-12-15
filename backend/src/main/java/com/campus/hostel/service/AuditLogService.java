package com.campus.hostel.service;

import com.campus.hostel.entity.AppUser;
import com.campus.hostel.entity.SystemAuditLog;
import com.campus.hostel.repository.SystemAuditLogRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.time.OffsetDateTime;

@Service
@RequiredArgsConstructor
public class AuditLogService {

    private final SystemAuditLogRepository auditLogRepository;

    public void log(AppUser actor, String action, String metadata) {
        SystemAuditLog entry = SystemAuditLog.builder()
                .actor(actor)
                .actorEmail(actor != null ? actor.getEmail() : null)
                .action(action)
                .metadata(metadata)
                .createdAt(OffsetDateTime.now())
                .build();
        auditLogRepository.save(entry);
    }
}
