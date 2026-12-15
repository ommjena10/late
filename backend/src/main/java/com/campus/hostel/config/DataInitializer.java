package com.campus.hostel.config;

import com.campus.hostel.entity.AppUser;
import com.campus.hostel.entity.Role;
import com.campus.hostel.repository.AppUserRepository;
import com.campus.hostel.service.JwtService;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;

import java.time.OffsetDateTime;

@Component
@RequiredArgsConstructor
public class DataInitializer implements CommandLineRunner {

    private final AppUserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;

    @Value("${app.bootstrap.admin-email}")
    private String adminEmail;

    @Value("${app.bootstrap.admin-password}")
    private String adminPassword;

    @Value("${app.bootstrap.admin-name}")
    private String adminName;

    @Override
    public void run(String... args) {
        jwtService.getOrCreateActiveKey();

        if (!userRepository.existsByRole(Role.SUPER_ADMIN)) {
            AppUser admin = AppUser.builder()
                    .name(adminName)
                    .email(adminEmail.toLowerCase())
                    .passwordHash(passwordEncoder.encode(adminPassword))
                    .role(Role.SUPER_ADMIN)
                    .active(true)
                    .createdAt(OffsetDateTime.now())
                    .build();
            userRepository.save(admin);
        }
    }
}
