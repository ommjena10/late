package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.UserPermission;
import com.campus.hostel.domain.enums.AppPermissionType;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserPermissionRepository extends JpaRepository<UserPermission, Long> {
    List<UserPermission> findByUserId(UUID userId);
    Optional<UserPermission> findByUserIdAndPermissionCode(UUID userId, AppPermissionType permissionCode);
    void deleteByUserIdAndPermissionCode(UUID userId, AppPermissionType permissionCode);
}
