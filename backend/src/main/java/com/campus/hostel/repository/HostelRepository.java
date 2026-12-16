package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.Hostel;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface HostelRepository extends JpaRepository<Hostel, Long> {
    Optional<Hostel> findByHostelCodeIgnoreCase(String hostelCode);
    Optional<Hostel> findByNameIgnoreCase(String name);
    boolean existsByNameIgnoreCase(String name);
    List<Hostel> findAllByActiveTrueOrderByNameAsc();
}
