package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.PermissionRequest;
import com.campus.hostel.domain.entity.Student;
import com.campus.hostel.domain.entity.StudentCoordinator;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.domain.enums.NotificationKind;
import com.campus.hostel.domain.enums.RequestStatus;
import com.campus.hostel.domain.enums.RoleName;
import com.campus.hostel.dto.RequestDtos;
import com.campus.hostel.repository.PermissionRequestRepository;
import com.campus.hostel.repository.StudentCoordinatorRepository;
import com.campus.hostel.repository.StudentRepository;
import com.campus.hostel.security.AccessControlService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class PermissionService {

    private final PermissionRequestRepository permissionRepository;
    private final StudentRepository studentRepository;
    private final StudentCoordinatorRepository coordinatorRepository;
    private final AccessControlService accessControlService;
    private final NotificationService notificationService;
    private final AuditService auditService;

    @Transactional
    public RequestDtos.UnifiedRequestDto submit(User actor, RequestDtos.CreatePermissionRequest req) {
        if (actor.getPrimaryRole() != RoleName.STUDENT) {
            throw ApiException.forbidden("Only students can submit permission requests");
        }
        Student student = studentRepository.findByUserIdWithHostel(actor.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        if (student.getHostel() == null) {
            throw ApiException.badRequest("Student is not assigned to a hostel");
        }
        LocalDate today = LocalDate.now();
        if (req.fromDate().isBefore(today)) {
            throw ApiException.badRequest("The start date cannot be in the past");
        }
        if (req.toDate().isBefore(req.fromDate())) {
            throw ApiException.badRequest("The end date cannot be before the start date");
        }

        PermissionRequest saved = permissionRepository.save(PermissionRequest.builder()
                .student(student)
                .hostel(student.getHostel())
                .requestType(req.type())
                .fromDate(req.fromDate())
                .toDate(req.toDate())
                .departureTime(req.departureTime())
                .expectedReturnTime(req.expectedReturnTime())
                .reason(req.reason().trim())
                .status(RequestStatus.PENDING)
                .createdAt(Instant.now())
                .build());

        List<StudentCoordinator> coordinators = coordinatorRepository.findByHostelIdAndActiveTrue(student.getHostel().getId());
        for (StudentCoordinator sc : coordinators) {
            notificationService.sendAsync(
                    sc.getUser(),
                    "user:" + sc.getUser().getId(),
                    student.getHostel(),
                    req.type().name().substring(0, 1) + req.type().name().substring(1).toLowerCase() + " request",
                    student.getName() + " asked: " + saved.getReason(),
                    NotificationKind.INFO
            );
        }

        auditService.log(actor, "Submitted " + req.type().name().toLowerCase() + " request",
                "PermissionRequest", saved.getId().toString(), null, null, "PENDING", student.getHostel().getId());

        return toUnifiedDto(saved);
    }

    @Transactional(readOnly = true)
    public List<RequestDtos.UnifiedRequestDto> myRequests(User actor, RequestStatus status) {
        Student student = studentRepository.findByUserIdWithHostel(actor.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        return permissionRepository.findByStudentIdAndOptionalStatus(student.getId(), status).stream()
                .map(PermissionService::toUnifiedDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public PagedResponse<RequestDtos.UnifiedRequestDto> listScoped(User actor, Long hostelId, RequestStatus status, Pageable pageable) {
        AccessControlService.HostelScope scope = accessControlService.resolveHostelScope(actor, hostelId, CrossHostelScope.LEAVES);
        Page<PermissionRequest> page = permissionRepository.findPagedByHostelsAndStatus(scope.allHostels(), scope.hostelIds(), status, pageable);
        return PagedResponse.from(page, PermissionService::toUnifiedDto);
    }

    @Transactional
    public RequestDtos.UnifiedRequestDto decide(User actor, UUID requestId, boolean approve, String note) {
        PermissionRequest req = permissionRepository.findByIdWithDetails(requestId)
                .orElseThrow(() -> ApiException.notFound("Permission request not found"));

        if (req.getStatus() != RequestStatus.PENDING) {
            throw ApiException.conflict("Request has already been decided");
        }
        if (actor.getPrimaryRole() != RoleName.STUDENT_COORDINATOR
                || actor.getPrimaryHostel() == null
                || !actor.getPrimaryHostel().getId().equals(req.getHostel().getId())) {
            throw ApiException.forbidden("Only the assigned Student Coordinator of this hostel can decide permissions");
        }

        RequestStatus newStatus = approve ? RequestStatus.APPROVED : RequestStatus.REJECTED;
        String cleanNote = note != null ? note.trim() : "";

        req.setStatus(newStatus);
        req.setReviewedBy(actor);
        req.setReviewerName(actor.getName());
        req.setReviewerNote(cleanNote);
        req.setReviewedAt(Instant.now());
        permissionRepository.save(req);

        User studentUser = req.getStudent().getUser();
        if (studentUser != null) {
            String suffix = cleanNote.isEmpty() ? "" : " Note: " + cleanNote;
            String typeLabel = req.getRequestType().name().toLowerCase();
            notificationService.sendAsync(
                    studentUser,
                    "user:" + studentUser.getId(),
                    req.getHostel(),
                    capitalize(typeLabel) + (approve ? " approved" : " rejected"),
                    "Your " + typeLabel + " request was " + (approve ? "approved" : "rejected") + "." + suffix,
                    approve ? NotificationKind.APPROVAL : NotificationKind.REJECTION
            );
        }

        auditService.log(actor, (approve ? "Approved " : "Rejected ") + req.getRequestType().name().toLowerCase() + " for " + req.getStudent().getName(),
                "PermissionRequest", req.getId().toString(), cleanNote, "PENDING", newStatus.name(), req.getHostel().getId());

        return toUnifiedDto(req);
    }

    @Transactional
    public RequestDtos.UnifiedRequestDto cancel(User actor, UUID requestId) {
        PermissionRequest req = permissionRepository.findByIdWithDetails(requestId)
                .orElseThrow(() -> ApiException.notFound("Permission request not found"));
        boolean isOwner = req.getStudent().getUser() != null && req.getStudent().getUser().getId().equals(actor.getId());
        if (!isOwner && actor.getPrimaryRole() != RoleName.SUPER_ADMIN) {
            throw ApiException.forbidden("Cannot cancel another student's request");
        }
        if (req.getStatus() != RequestStatus.PENDING) {
            throw ApiException.conflict("Only pending permission requests can be cancelled");
        }
        req.setStatus(RequestStatus.CANCELLED);
        req.setCancelledAt(Instant.now());
        permissionRepository.save(req);

        auditService.log(actor, "Cancelled permission request", "PermissionRequest", req.getId().toString(), null, "PENDING", "CANCELLED", req.getHostel().getId());
        return toUnifiedDto(req);
    }

    private static String capitalize(String s) {
        return s.isEmpty() ? s : Character.toUpperCase(s.charAt(0)) + s.substring(1);
    }

    public static RequestDtos.UnifiedRequestDto toUnifiedDto(PermissionRequest p) {
        return new RequestDtos.UnifiedRequestDto(
                p.getId(),
                "PERMISSION",
                p.getRequestType().name(),
                p.getStudent().getId(),
                p.getStudent().getUser() != null ? p.getStudent().getUser().getId() : null,
                p.getStudent().getRegistrationNumber(),
                p.getStudent().getName(),
                p.getHostel().getId(),
                p.getHostel().getName(),
                p.getHostel().getBlockLabel(),
                p.getStudent().getRoomNumber() != null ? p.getStudent().getRoomNumber() : "",
                p.getStudent().getDepartment() != null ? p.getStudent().getDepartment() : "",
                p.getStudent().getYearSemester() != null ? p.getStudent().getYearSemester() : "",
                p.getFromDate(),
                p.getToDate(),
                p.getExpectedReturnTime() != null ? p.getExpectedReturnTime().toString() : "",
                p.getReason(),
                p.getStatus(),
                false,
                p.getReviewerName() != null ? p.getReviewerName() : "",
                p.getReviewerNote() != null ? p.getReviewerNote() : "",
                0,
                0,
                false,
                p.getCreatedAt(),
                p.getReviewedAt()
        );
    }
}
