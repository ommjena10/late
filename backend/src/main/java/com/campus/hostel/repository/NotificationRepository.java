package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.Notification;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.time.Instant;
import java.util.Collection;
import java.util.List;
import java.util.UUID;

public interface NotificationRepository extends JpaRepository<Notification, UUID> {

    @Query("""
        SELECT n FROM Notification n
        WHERE n.recipientUser.id = :userId OR n.recipientKey IN :keys
        ORDER BY n.createdAt DESC
    """)
    Page<Notification> findVisibleToUser(
            @Param("userId") UUID userId,
            @Param("keys") Collection<String> keys,
            Pageable pageable);

    @Query("""
        SELECT COUNT(n) FROM Notification n
        WHERE n.read = false AND (n.recipientUser.id = :userId OR n.recipientKey IN :keys)
    """)
    long countUnreadVisibleToUser(
            @Param("userId") UUID userId,
            @Param("keys") Collection<String> keys);

    @Modifying
    @Query("""
        UPDATE Notification n
        SET n.read = true, n.readAt = :now
        WHERE n.read = false AND (n.recipientUser.id = :userId OR n.recipientKey IN :keys)
    """)
    int markAllReadVisibleToUser(
            @Param("userId") UUID userId,
            @Param("keys") Collection<String> keys,
            @Param("now") Instant now);

    List<Notification> findByRecipientUserIdOrRecipientKeyInOrderByCreatedAtDesc(
            UUID userId, Collection<String> keys);

    @Query("""
        SELECT n FROM Notification n
        WHERE (n.recipientUser.id = :userId OR n.recipientKey IN :keys)
          AND (:hasCursor = false OR n.createdAt < :cursorTs OR (n.createdAt = :cursorTs AND n.id < :cursorId))
        ORDER BY n.createdAt DESC, n.id DESC
    """)
    List<Notification> findCursorVisibleToUser(
            @Param("userId") UUID userId,
            @Param("keys") Collection<String> keys,
            @Param("hasCursor") boolean hasCursor,
            @Param("cursorTs") Instant cursorTs,
            @Param("cursorId") UUID cursorId,
            Pageable pageable);
}
