package com.campus.hostel.repository;

import com.campus.hostel.entity.Student;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface StudentRepository extends JpaRepository<Student, String> {
    List<Student> findByLateStrikeCountGreaterThanEqualOrderByLateStrikeCountDesc(int minStrikes);
    List<Student> findByHostelNoIgnoreCase(String hostelNo);
}
