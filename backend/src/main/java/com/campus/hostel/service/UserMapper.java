package com.campus.hostel.service;

import com.campus.hostel.domain.entity.Student;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.MovementStatus;
import com.campus.hostel.dto.AuthDtos;
import com.campus.hostel.repository.StudentRepository;
import com.campus.hostel.security.AccessControlService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;

@Component
@RequiredArgsConstructor
public class UserMapper {

    private final StudentRepository studentRepository;
    private final AccessControlService accessControlService;

    public AuthDtos.UserSummaryDto toSummary(User user) {
        Student student = studentRepository.findByUserIdWithHostel(user.getId()).orElse(null);
        String hostelName = user.getPrimaryHostel() != null
                ? user.getPrimaryHostel().getName()
                : (student != null && student.getHostel() != null ? student.getHostel().getName() : "");
        Long hostelId = user.getPrimaryHostel() != null
                ? user.getPrimaryHostel().getId()
                : (student != null && student.getHostel() != null ? student.getHostel().getId() : null);
        String block = user.getPrimaryHostel() != null
                ? user.getPrimaryHostel().getBlockLabel()
                : (student != null && student.getBlockLabel() != null ? student.getBlockLabel() : "");

        return new AuthDtos.UserSummaryDto(
                user.getId(),
                user.getCode(),
                user.getName(),
                user.getPrimaryRole(),
                hostelId,
                hostelName,
                block,
                student != null && student.getRoomNumber() != null ? student.getRoomNumber() : (user.getRequestedRoomNo() != null ? user.getRequestedRoomNo() : ""),
                student != null && student.getDepartment() != null ? student.getDepartment() : (user.getRequestedBranch() != null ? user.getRequestedBranch() : ""),
                student != null && student.getYearSemester() != null ? student.getYearSemester() : (user.getRequestedYearSem() != null ? user.getRequestedYearSem() : ""),
                user.getContact(),
                user.getClubName() != null ? user.getClubName() : "",
                user.isActive(),
                accessControlService.effectivePermissions(user),
                student != null ? student.getMovementStatus() : MovementStatus.INSIDE_HOSTEL
        );
    }
}
