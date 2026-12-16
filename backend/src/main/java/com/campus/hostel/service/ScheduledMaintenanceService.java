package com.campus.hostel.service;

import com.campus.hostel.domain.entity.CrossHostelAccess;
import com.campus.hostel.domain.entity.LateEntryRequest;
import com.campus.hostel.domain.entity.PermissionRequest;
import com.campus.hostel.domain.entity.WardenDelegation;
import com.campus.hostel.domain.enums.CrossHostelStatus;
import com.campus.hostel.domain.enums.DelegationStatus;
import com.campus.hostel.domain.enums.RequestStatus;
import com.campus.hostel.repository.CrossHostelAccessRepository;
import com.campus.hostel.repository.LateEntryRequestRepository;
import com.campus.hostel.repository.PermissionRequestRepository;
import com.campus.hostel.repository.WardenDelegationRepository;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.scheduling.annotation.Scheduled;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;

@Service
@RequiredArgsConstructor
@Slf4j
public class ScheduledMaintenanceService {

    private final PermissionRequestRepository permissionRepository;
    private final LateEntryRequestRepository lateEntryRepository;
    private final WardenDelegationRepository delegationRepository;
    private final CrossHostelAccessRepository crossHostelRepository;

    @Scheduled(fixedDelay = 300_000L, initialDelay = 60_000L)
    @Transactional
    public void expireStaleRecords() {
        LocalDate today = LocalDate.now();
        Instant now = Instant.now();

        List<PermissionRequest> expiredPerms = permissionRepository.findByStatusAndToDateBefore(RequestStatus.APPROVED, today);
        for (PermissionRequest p : expiredPerms) {
            p.setStatus(RequestStatus.EXPIRED);
        }
        if (!expiredPerms.isEmpty()) {
            permissionRepository.saveAll(expiredPerms);
        }

        List<LateEntryRequest> expiredLate = lateEntryRepository.findByStatusAndRequestDateBefore(RequestStatus.APPROVED, today);
        for (LateEntryRequest l : expiredLate) {
            l.setStatus(RequestStatus.EXPIRED);
        }
        if (!expiredLate.isEmpty()) {
            lateEntryRepository.saveAll(expiredLate);
        }

        List<WardenDelegation> expiredDelegations = delegationRepository.findByStatusAndEndDateBefore(DelegationStatus.APPROVED, today);
        for (WardenDelegation d : expiredDelegations) {
            d.setStatus(DelegationStatus.EXPIRED);
        }
        if (!expiredDelegations.isEmpty()) {
            delegationRepository.saveAll(expiredDelegations);
        }

        List<CrossHostelAccess> expiredCross = crossHostelRepository.findByStatusAndExpiresAtBefore(CrossHostelStatus.APPROVED, now);
        for (CrossHostelAccess c : expiredCross) {
            c.setStatus(CrossHostelStatus.EXPIRED);
        }
        if (!expiredCross.isEmpty()) {
            crossHostelRepository.saveAll(expiredCross);
        }
    }
}
