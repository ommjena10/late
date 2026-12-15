package com.campus.hostel.repository;

import com.campus.hostel.entity.Hostel;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.Optional;

public interface HostelRepository extends JpaRepository<Hostel, Long> {
    Optional<Hostel> findByHostelNoIgnoreCase(String hostelNo);
}
