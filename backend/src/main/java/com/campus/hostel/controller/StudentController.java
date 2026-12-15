package com.campus.hostel.controller;

import com.campus.hostel.dto.ApiResponse;
import com.campus.hostel.dto.DtoMapper.GateLogResponse;
import com.campus.hostel.entity.AppUser;
import com.campus.hostel.entity.Student;
import com.campus.hostel.repository.GateLogRepository;
import com.campus.hostel.repository.StudentRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;

@RestController
@RequestMapping("/api/student")
@PreAuthorize("hasRole('STUDENT')")
@RequiredArgsConstructor
public class StudentController {

    private final StudentRepository studentRepository;
    private final GateLogRepository gateLogRepository;

    @GetMapping("/profile")
    public ResponseEntity<ApiResponse<Student>> profile(@AuthenticationPrincipal AppUser currentUser) {
        String regdNo = requireRegdNo(currentUser);
        Student student = studentRepository.findById(regdNo)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "Student record not found"));
        return ResponseEntity.ok(ApiResponse.ok("Student profile & barcode", student));
    }

    @GetMapping("/logs")
    public ResponseEntity<ApiResponse<List<GateLogResponse>>> myLogs(@AuthenticationPrincipal AppUser currentUser) {
        String regdNo = requireRegdNo(currentUser);
        List<GateLogResponse> logs = gateLogRepository
                .findByStudent_RegdNoOrderByEntryTimeDesc(regdNo)
                .stream()
                .map(GateLogResponse::from)
                .toList();
        return ResponseEntity.ok(ApiResponse.ok("Your late-entry history", logs));
    }

    private String requireRegdNo(AppUser user) {
        if (user.getRegdNo() == null || user.getRegdNo().isBlank()) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, "User is not linked to a student regdNo");
        }
        return user.getRegdNo();
    }
}
