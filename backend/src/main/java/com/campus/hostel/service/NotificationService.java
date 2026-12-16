package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.common.CursorCodec;
import com.campus.hostel.common.CursorPageResponse;
import com.campus.hostel.config.AppProperties;
import com.campus.hostel.domain.entity.Hostel;
import com.campus.hostel.domain.entity.Notification;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.NotificationKind;
import com.campus.hostel.domain.enums.RoleName;
import com.campus.hostel.dto.AdminDtos;
import com.campus.hostel.repository.HostelRepository;
import com.campus.hostel.repository.NotificationRepository;
import com.campus.hostel.security.AccessControlService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.util.*;

@Service
@RequiredArgsConstructor
@Slf4j
public class NotificationService {

    private final NotificationRepository notificationRepository;
    private final HostelRepository hostelRepository;
    private final AccessControlService accessControlService;
    private final SettingsService settingsService;
    private final AppProperties appProperties;

    @Async("taskExecutor")
    @Transactional
    public void sendAsync(User recipientUser, String recipientKey, Hostel hostel,
                          String title, String body, NotificationKind kind) {
        persistNotification(recipientUser, recipientKey, hostel, title, body, kind);
    }

    @Transactional
    public void sendNow(User recipientUser, String recipientKey, Hostel hostel,
                        String title, String body, NotificationKind kind) {
        persistNotification(recipientUser, recipientKey, hostel, title, body, kind);
    }

    private void persistNotification(User recipientUser, String recipientKey, Hostel hostel,
                                     String title, String body, NotificationKind kind) {
        boolean pushEnabled = settingsService.getSettings().isPushNotificationsEnabled()
                && appProperties.getFcm().isEnabled();
        boolean fcmDispatched = false;
        if (pushEnabled && recipientUser != null && recipientUser.getFcmToken() != null && !recipientUser.getFcmToken().isBlank()) {
            // Hook for FCM HTTP v1 / Admin SDK integration
            log.info("FCM push queued for user={} title={}", recipientUser.getCode(), title);
            fcmDispatched = true;
        }
        notificationRepository.save(Notification.builder()
                .recipientUser(recipientUser)
                .recipientKey(recipientKey)
                .hostel(hostel)
                .title(title)
                .body(body)
                .kind(kind)
                .read(false)
                .deliveryChannel(fcmDispatched ? "IN_APP_FCM" : "IN_APP")
                .fcmDispatched(fcmDispatched)
                .createdAt(Instant.now())
                .build());
    }

    public List<String> visibleKeysFor(User user) {
        List<String> keys = new ArrayList<>();
        keys.add("user:" + user.getId());
        keys.add("all");
        RoleName role = user.getPrimaryRole();
        if (role == RoleName.SUPER_ADMIN) {
            keys.add("approvers");
            for (Hostel h : hostelRepository.findAll()) {
                keys.add("office:" + h.getName());
            }
        } else if (role == RoleName.STUDENT_AFFAIRS) {
            keys.add("approvers");
            if (user.getPrimaryHostel() != null) {
                keys.add("office:" + user.getPrimaryHostel().getName());
            }
        } else if (role == RoleName.GATE_GUARD && user.getPrimaryHostel() != null) {
            keys.add("guards:" + user.getPrimaryHostel().getName());
            keys.add("hostel:" + user.getPrimaryHostel().getId());
        } else if (user.getPrimaryHostel() != null) {
            keys.add("hostel:" + user.getPrimaryHostel().getId());
        }
        return keys;
    }

    @Transactional(readOnly = true)
    public Page<AdminDtos.NotificationDto> listForUser(User user, Pageable pageable) {
        return notificationRepository.findVisibleToUser(user.getId(), visibleKeysFor(user), pageable)
                .map(this::toDto);
    }

    @Transactional(readOnly = true)
    public CursorPageResponse<AdminDtos.NotificationDto> listCursorForUser(User user, String cursor, int size) {
        int safeSize = Math.min(Math.max(size, 1), 200);
        CursorCodec.InstantUuidCursor decoded = CursorCodec.decodeInstantUuid(cursor);
        boolean hasCursor = decoded != null;
        Instant cursorTs = hasCursor ? decoded.timestamp() : Instant.EPOCH;
        UUID cursorId = hasCursor ? decoded.id() : new UUID(0L, 0L);

        List<Notification> rows = notificationRepository.findCursorVisibleToUser(
                user.getId(), visibleKeysFor(user), hasCursor, cursorTs, cursorId,
                PageRequest.of(0, safeSize + 1));
        boolean hasNext = rows.size() > safeSize;
        List<Notification> slice = hasNext ? rows.subList(0, safeSize) : rows;
        String nextCursor = hasNext && !slice.isEmpty()
                ? CursorCodec.encode(slice.get(slice.size() - 1).getCreatedAt(), slice.get(slice.size() - 1).getId())
                : null;
        return new CursorPageResponse<>(slice.stream().map(this::toDto).toList(), nextCursor, hasNext);
    }

    @Transactional(readOnly = true)
    public List<AdminDtos.NotificationDto> listAlertsForUser(User user) {
        return notificationRepository.findByRecipientUserIdOrRecipientKeyInOrderByCreatedAtDesc(
                        user.getId(), visibleKeysFor(user))
                .stream()
                .filter(n -> n.getKind() == NotificationKind.ALERT)
                .map(this::toDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public long unreadCount(User user) {
        return notificationRepository.countUnreadVisibleToUser(user.getId(), visibleKeysFor(user));
    }

    @Transactional
    public void markRead(User user, UUID notificationId) {
        Notification notice = notificationRepository.findById(notificationId)
                .orElseThrow(() -> ApiException.notFound("Notification not found"));
        boolean isOwner = notice.getRecipientUser() != null && notice.getRecipientUser().getId().equals(user.getId());
        boolean inKeys = visibleKeysFor(user).contains(notice.getRecipientKey());
        if (!isOwner && !inKeys) {
            throw ApiException.forbidden("Cannot access this notification");
        }
        notice.setRead(true);
        notice.setReadAt(Instant.now());
        notificationRepository.save(notice);
    }

    @Transactional
    public int markAllRead(User user) {
        return notificationRepository.markAllReadVisibleToUser(user.getId(), visibleKeysFor(user), Instant.now());
    }

    @Transactional
    public void sendEmergencyAlert(User actor, AdminDtos.EmergencyAlertRequest request) {
        if (actor.getPrimaryRole() != RoleName.SUPER_ADMIN
                && actor.getPrimaryRole() != RoleName.STUDENT_AFFAIRS
                && actor.getPrimaryRole() != RoleName.HOSTEL_WARDEN) {
            throw ApiException.forbidden("Not authorized to send emergency alerts");
        }
        Hostel hostel = null;
        String recipientKey = "all";
        if (request.hostelId() != null) {
            if (actor.getPrimaryRole() == RoleName.HOSTEL_WARDEN
                    && !accessControlService.canManageHostel(actor, request.hostelId(), java.time.LocalDate.now())) {
                throw ApiException.forbidden("Cannot send alerts to another hostel");
            }
            hostel = hostelRepository.findById(request.hostelId())
                    .orElseThrow(() -> ApiException.notFound("Hostel not found"));
            recipientKey = "hostel:" + hostel.getId();
        }
        sendNow(null, recipientKey, hostel, request.title().trim(), request.message().trim(), NotificationKind.ALERT);
    }

    public AdminDtos.NotificationDto toDto(Notification n) {
        return new AdminDtos.NotificationDto(
                n.getId(),
                n.getRecipientKey(),
                n.getTitle(),
                n.getBody(),
                n.getKind(),
                n.isRead(),
                n.getCreatedAt()
        );
    }
}
