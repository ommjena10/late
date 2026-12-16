package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.ApprovalStatus;
import com.campus.hostel.domain.enums.RoleName;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserRepository extends JpaRepository<User, UUID> {
    Optional<User> findByCodeIgnoreCase(String code);
    Optional<User> findByEmailIgnoreCase(String email);

    @Query("""
        SELECT u FROM User u
        LEFT JOIN FETCH u.primaryHostel
        WHERE u.softDeletedAt IS NULL
          AND (LOWER(u.code) = LOWER(:identifier) OR LOWER(u.email) = LOWER(:identifier))
    """)
    Optional<User> findActiveLookupByIdentifier(@Param("identifier") String identifier);

    @Query("""
        SELECT u FROM User u
        LEFT JOIN FETCH u.primaryHostel
        WHERE u.id = :id
    """)
    Optional<User> findByIdWithHostel(@Param("id") UUID id);

    boolean existsByCodeIgnoreCase(String code);
    boolean existsByEmailIgnoreCase(String email);

    List<User> findByPrimaryRoleAndActiveTrueOrderByNameAsc(RoleName role);
    List<User> findByApprovalStatusOrderByCreatedAtDesc(ApprovalStatus status);

    @Query("""
        SELECT u FROM User u
        LEFT JOIN u.primaryHostel h
        WHERE u.softDeletedAt IS NULL
          AND (:role IS NULL OR u.primaryRole = :role)
          AND (:q = '' OR LOWER(u.name) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(u.code) LIKE LOWER(CONCAT('%', :q, '%'))
               OR LOWER(COALESCE(h.name, '')) LIKE LOWER(CONCAT('%', :q, '%')))
    """)
    Page<User> searchUsers(@Param("role") RoleName role, @Param("q") String q, Pageable pageable);

    long countByApprovalStatus(ApprovalStatus status);
}
