package com.campus.hostel.service.events;

import com.campus.hostel.domain.entity.Hostel;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.repository.HostelRepository;
import com.campus.hostel.repository.UserRepository;
import com.campus.hostel.service.NotificationService;
import lombok.RequiredArgsConstructor;
import org.springframework.scheduling.annotation.Async;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionPhase;
import org.springframework.transaction.event.TransactionalEventListener;

@Component
@RequiredArgsConstructor
public class NotificationEventListener {

    private final NotificationService notificationService;
    private final UserRepository userRepository;
    private final HostelRepository hostelRepository;

    @Async("taskExecutor")
    @TransactionalEventListener(phase = TransactionPhase.AFTER_COMMIT, fallbackExecution = true)
    public void onNotificationDispatch(NotificationDispatchEvent event) {
        User recipient = event.recipientUserId() != null
                ? userRepository.findById(event.recipientUserId()).orElse(null)
                : null;
        Hostel hostel = event.hostelId() != null
                ? hostelRepository.findById(event.hostelId()).orElse(null)
                : null;
        notificationService.sendNow(
                recipient,
                event.recipientKey(),
                hostel,
                event.title(),
                event.body(),
                event.kind()
        );
    }
}
