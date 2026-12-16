package com.campus.hostel.repository;

import com.campus.hostel.domain.entity.Bed;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface BedRepository extends JpaRepository<Bed, Long> {
    List<Bed> findByRoomIdOrderByBedLabelAsc(Long roomId);
    List<Bed> findByRoomIdAndOccupiedFalseAndActiveTrueOrderByBedLabelAsc(Long roomId);
    long countByRoomIdAndOccupiedTrue(Long roomId);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT b FROM Bed b WHERE b.id = :id")
    Optional<Bed> findByIdForUpdate(@Param("id") Long id);
}
