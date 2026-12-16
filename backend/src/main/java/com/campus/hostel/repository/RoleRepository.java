package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.RoleEntity;
import com.campus.hostel.domain.enums.RoleName;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface RoleRepository extends JpaRepository<RoleEntity, Long> {
    Optional<RoleEntity> findByName(RoleName name);
}
