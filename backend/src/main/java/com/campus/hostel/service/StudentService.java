package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.common.CursorCodec;
import com.campus.hostel.common.CursorPageResponse;
import com.campus.hostel.common.PagedResponse;
import com.campus.hostel.domain.entity.BarcodeToken;
import com.campus.hostel.domain.entity.LateEntryRequest;
import com.campus.hostel.domain.entity.Student;
import com.campus.hostel.domain.entity.User;
import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.domain.enums.MovementStatus;
import com.campus.hostel.domain.enums.RoleName;
import com.campus.hostel.dto.AttendanceDtos;
import com.campus.hostel.dto.StudentDtos;
import com.campus.hostel.repository.LateEntryRequestRepository;
import com.campus.hostel.repository.StudentRepository;
import com.campus.hostel.security.AccessControlService;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDate;
import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class StudentService {

    private final StudentRepository studentRepository;
    private final LateEntryRequestRepository lateEntryRepository;
    private final BarcodeService barcodeService;
    private final LateEntryService lateEntryService;
    private final AttendanceService attendanceService;
    private final SettingsService settingsService;
    private final AccessControlService accessControlService;

    @Transactional(readOnly = true)
    public StudentDtos.StudentDto getMyProfile(User user) {
        Student student = studentRepository.findByUserIdWithHostel(user.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        return toDto(student, false);
    }

    @Transactional
    public StudentDtos.BarcodePassDto getMyBarcode(User user) {
        Student student = studentRepository.findByUserIdWithHostel(user.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        BarcodeToken bt = barcodeService.getOrIssueActiveToken(student);
        return new StudentDtos.BarcodePassDto(
                student.getId(),
                student.getRegistrationNumber(),
                student.getName(),
                student.getHostel() != null ? student.getHostel().getName() : "",
                student.getRoomNumber() != null ? student.getRoomNumber() : "",
                bt.getToken(),
                bt.getSignature(),
                barcodeService.formatQrPayload(bt),
                bt.getIssuedAt()
        );
    }

    @Transactional(readOnly = true)
    public AttendanceDtos.AttendanceTotalsDto getMyAttendanceSummary(User user, LocalDate from, LocalDate to) {
        Student student = studentRepository.findByUserIdWithHostel(user.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        LocalDate end = to != null ? to : LocalDate.now();
        LocalDate start = from != null ? from : end.minusDays(29);
        return attendanceService.computeTotalsForStudent(student.getId(), start, end);
    }

    @Transactional(readOnly = true)
    public List<AttendanceDtos.AttendanceRecordDto> getMyAttendanceRecords(User user, LocalDate from, LocalDate to) {
        Student student = studentRepository.findByUserIdWithHostel(user.getId())
                .orElseThrow(() -> ApiException.notFound("Student profile not found"));
        LocalDate end = to != null ? to : LocalDate.now();
        LocalDate start = from != null ? from : end.minusDays(29);
        return attendanceService.recordsForStudent(student.getId(), start, end);
    }

    @Transactional(readOnly = true)
    public StudentDtos.StudentDto getById(User actor, UUID studentId) {
        Student student = studentRepository.findById(studentId)
                .orElseThrow(() -> ApiException.notFound("Student not found"));
        if (actor.getPrimaryRole() == RoleName.STUDENT) {
            if (student.getUser() == null || !student.getUser().getId().equals(actor.getId())) {
                throw ApiException.forbidden("Cannot view another student's profile");
            }
        } else if (student.getHostel() != null) {
            if (!accessControlService.canAccessHostelScope(actor, student.getHostel().getId(), CrossHostelScope.ROSTER)) {
                throw ApiException.forbidden("Hostel access denied");
            }
        }
        boolean guardMinimal = actor.getPrimaryRole() == RoleName.GATE_GUARD;
        return toDto(student, guardMinimal);
    }

    @Transactional(readOnly = true)
    public PagedResponse<StudentDtos.StudentDto> search(User actor, Long hostelId, String query, Pageable pageable) {
        if (actor.getPrimaryRole() == RoleName.STUDENT) {
            throw ApiException.forbidden("Students cannot browse the directory");
        }
        AccessControlService.HostelScope scope = accessControlService.resolveHostelScope(actor, hostelId, CrossHostelScope.ROSTER);
        boolean guardMinimal = actor.getPrimaryRole() == RoleName.GATE_GUARD;
        String cleanQ = query == null ? "" : query.trim();
        Page<Student> page = studentRepository.searchStudents(scope.allHostels(), scope.hostelIds(), cleanQ, pageable);
        return PagedResponse.from(page, s -> toDto(s, guardMinimal));
    }

    @Transactional(readOnly = true)
    public CursorPageResponse<StudentDtos.StudentDto> searchCursor(User actor, Long hostelId, String query, String cursor, int size) {
        if (actor.getPrimaryRole() == RoleName.STUDENT) {
            throw ApiException.forbidden("Students cannot browse the directory");
        }
        AccessControlService.HostelScope scope = accessControlService.resolveHostelScope(actor, hostelId, CrossHostelScope.ROSTER);
        boolean guardMinimal = actor.getPrimaryRole() == RoleName.GATE_GUARD;
        String cleanQ = query == null ? "" : query.trim();
        int safeSize = Math.min(Math.max(size, 1), 200);
        CursorCodec.NameUuidCursor decoded = CursorCodec.decodeNameUuid(cursor);
        boolean hasCursor = decoded != null;
        String cursorName = hasCursor ? decoded.name() : "";
        UUID cursorId = hasCursor ? decoded.id() : new UUID(0L, 0L);

        List<Student> rows = studentRepository.findCursorStudents(
                scope.allHostels(), scope.hostelIds(), cleanQ,
                hasCursor, cursorName, cursorId, PageRequest.of(0, safeSize + 1));
        boolean hasNext = rows.size() > safeSize;
        List<Student> slice = hasNext ? rows.subList(0, safeSize) : rows;
        String nextCursor = hasNext && !slice.isEmpty()
                ? CursorCodec.encodeNameUuid(slice.get(slice.size() - 1).getName(), slice.get(slice.size() - 1).getId())
                : null;
        return new CursorPageResponse<>(slice.stream().map(s -> toDto(s, guardMinimal)).toList(), nextCursor, hasNext);
    }

    public StudentDtos.StudentDto toDto(Student s, boolean guardMinimal) {
        int limit = settingsService.getSettings().getLateEntryMonthlyLimit();
        LocalDate today = LocalDate.now();
        int used = lateEntryService.usedCountInMonth(s.getId(), today.getYear(), today.getMonthValue());
        int remaining = Math.max(0, limit - used);

        List<LateEntryRequest> expectedToday = lateEntryRepository.findApprovedForStudentOnDate(s.getId(), today);
        String expectedTime = expectedToday.isEmpty() ? null : expectedToday.get(0).getExpectedReturnLabel();

        AttendanceDtos.AttendanceTotalsDto att7 = guardMinimal
                ? new AttendanceDtos.AttendanceTotalsDto(0, 0, 0, 0, 0)
                : attendanceService.computeTotalsForStudent(s.getId(), today.minusDays(6), today);

        String contact = "";
        if (!guardMinimal) {
            contact = s.getEmail() != null && !s.getEmail().isBlank()
                    ? s.getEmail()
                    : (s.getPhone() != null ? s.getPhone() : "");
        }

        return new StudentDtos.StudentDto(
                s.getId(),
                s.getUser() != null ? s.getUser().getId() : null,
                s.getRegistrationNumber(),
                s.getName(),
                s.getHostel() != null ? s.getHostel().getId() : null,
                s.getHostel() != null ? s.getHostel().getName() : "",
                s.getBlockLabel() != null ? s.getBlockLabel() : "",
                s.getRoomNumber() != null ? s.getRoomNumber() : "",
                guardMinimal ? "" : (s.getDepartment() != null ? s.getDepartment() : ""),
                guardMinimal ? "" : (s.getYearSemester() != null ? s.getYearSemester() : ""),
                guardMinimal ? "" : (s.getSection() != null ? s.getSection() : ""),
                contact,
                s.getResidenceType(),
                s.getMovementStatus(),
                s.getMovementStatus() == MovementStatus.OUTSIDE_HOSTEL,
                guardMinimal ? 0 : s.getLateStrikeCount(),
                s.isFlagged(),
                guardMinimal ? null : s.getFlagReason(),
                s.isActive(),
                used,
                limit,
                remaining,
                expectedTime,
                att7
        );
    }
}
