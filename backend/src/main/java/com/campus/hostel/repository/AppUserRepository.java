package com.campus.hostel.repository;

import com.campus.hostel.entity.AppUser;
import com.campus.hostel.entity.Role;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;
import java.util.UUID;

public interface AppUserRepository extends JpaRepository<AppUser, UUID> {
    Optional<AppUser> findByEmailIgnoreCase(String email);
    boolean existsByEmailIgnoreCase(String email);
    boolean existsByRegdNoIgnoreCase(String regdNo);
    boolean existsByRole(Role role);
}
