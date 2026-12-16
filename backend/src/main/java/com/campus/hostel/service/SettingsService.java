package com.campus.hostel.service;

import com.campus.hostel.domain.entity.SystemSettings;
import com.campus.hostel.repository.SystemSettingsRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;

@Service
@RequiredArgsConstructor
public class SettingsService {

    private final SystemSettingsRepository settingsRepository;

    @Transactional
    public SystemSettings getSettings() {
        return settingsRepository.findById(1).orElseGet(() ->
                settingsRepository.save(SystemSettings.builder()
                        .id(1)
                        .lateEntryMonthlyLimit(5)
                        .curfewHour(22)
                        .curfewMinute(0)
                        .graceMinutes(10)
                        .pushNotificationsEnabled(true)
                        .maintenanceMode(false)
                        .updatedAt(Instant.now())
                        .build())
        );
    }
}
