package com.campus.hostel.service;

import com.campus.hostel.common.CursorCodec;
import com.campus.hostel.common.CursorPageResponse;
import com.campus.hostel.domain.entity.AuditLog;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.entity.WardenDelegation;
import com.campus.hostel.domain.enums.RoleName;
import com.campus.hostel.dto.AdminDtos;
import com.campus.hostel.repository.AuditLogRepository;
import com.campus.hostel.repository.WardenDelegationRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AuditService {

    private final AuditLogRepository auditLogRepository;
    private final WardenDelegationRepository delegationRepository;

    @Transactional
    public void log(User actor, String action, String entityType, String entityId,
                    String reason, String beforeValue, String afterValue, Long hostelId) {
        UUID onBehalfOfId = null;
        String onBehalfOfName = null;
        if (actor != null && hostelId != null && actor.getPrimaryRole() == RoleName.HOSTEL_WARDEN) {
            for (WardenDelegation d : delegationRepository.findActiveOnDate(LocalDate.now())) {
                if (d.getHostel().getId().equals(hostelId)
                        && d.getActingWarden().getId().equals(actor.getId())) {
                    onBehalfOfId = d.getPrimaryWarden().getId();
                    onBehalfOfName = d.getPrimaryWarden().getName();
                    break;
                }
            }
        }
        auditLogRepository.save(AuditLog.builder()
                .actorId(actor != null ? actor.getId() : null)
                .actorName(actor != null ? actor.getName() : "System")
                .actorEmail(actor != null ? actor.getContact() : null)
                .onBehalfOfId(onBehalfOfId)
                .onBehalfOfName(onBehalfOfName)
                .action(action)
                .entityType(entityType)
                .entityId(entityId)
                .reason(reason)
                .beforeValue(beforeValue)
                .afterValue(afterValue)
                .hostelId(hostelId)
                .createdAt(Instant.now())
                .build());
    }

    @Transactional
    public void logSimple(String actorName, String action) {
        auditLogRepository.save(AuditLog.builder()
                .actorName(actorName)
                .action(action)
                .createdAt(Instant.now())
                .build());
    }

    @Transactional(readOnly = true)
    public Page<AdminDtos.AuditLogDto> search(String q, Pageable pageable) {
        String cleanQ = q == null ? "" : q.trim();
        return auditLogRepository.searchLogs(cleanQ, pageable).map(this::toDto);
    }

    @Transactional(readOnly = true)
    public CursorPageResponse<AdminDtos.AuditLogDto> searchCursor(String q, String cursor, int size) {
        String cleanQ = q == null ? "" : q.trim();
        int safeSize = Math.min(Math.max(size, 1), 200);
        CursorCodec.InstantLongCursor decoded = CursorCodec.decodeInstantLong(cursor);
        boolean hasCursor = decoded != null;
        Instant cursorTs = hasCursor ? decoded.timestamp() : Instant.EPOCH;
        Long cursorId = hasCursor ? decoded.id() : 0L;

        List<AuditLog> rows = auditLogRepository.findCursorLogs(
                cleanQ, hasCursor, cursorTs, cursorId, PageRequest.of(0, safeSize + 1));
        boolean hasNext = rows.size() > safeSize;
        List<AuditLog> slice = hasNext ? rows.subList(0, safeSize) : rows;
        String nextCursor = hasNext && !slice.isEmpty()
                ? CursorCodec.encode(slice.get(slice.size() - 1).getCreatedAt(), slice.get(slice.size() - 1).getId())
                : null;
        return new CursorPageResponse<>(slice.stream().map(this::toDto).toList(), nextCursor, hasNext);
    }

    @Transactional(readOnly = true)
    public String exportCsv(String q) {
        Page<AdminDtos.AuditLogDto> page = search(q, Pageable.ofSize(5000));
        StringBuilder sb = new StringBuilder("ID,Timestamp,Actor,OnBehalfOf,Action,EntityType,EntityId,Reason\n");
        for (AdminDtos.AuditLogDto log : page.getContent()) {
            sb.append(log.id()).append(',')
              .append(csvEscape(String.valueOf(log.createdAt()))).append(',')
              .append(csvEscape(log.actorName())).append(',')
              .append(csvEscape(log.onBehalfOfName())).append(',')
              .append(csvEscape(log.action())).append(',')
              .append(csvEscape(log.entityType())).append(',')
              .append(csvEscape(log.entityId())).append(',')
              .append(csvEscape(log.reason())).append('\n');
        }
        return sb.toString();
    }

    public AdminDtos.AuditLogDto toDto(AuditLog a) {
        return new AdminDtos.AuditLogDto(
                a.getId(),
                a.getActorName(),
                a.getActorEmail(),
                a.getOnBehalfOfId(),
                a.getOnBehalfOfName(),
                a.getAction(),
                a.getEntityType(),
                a.getEntityId(),
                a.getReason(),
                a.getBeforeValue(),
                a.getAfterValue(),
                a.getCreatedAt()
        );
    }

    private String csvEscape(String value) {
        if (value == null) return "";
        String escaped = value.replace("\"", "\"\"");
        if (escaped.contains(",") || escaped.contains("\"") || escaped.contains("\n")) {
            return "\"" + escaped + "\"";
        }
        return escaped;
    }
}
