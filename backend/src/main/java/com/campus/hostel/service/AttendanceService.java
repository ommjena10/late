package com.campus.hostel.service;

import com.campus.hostel.common.ApiException;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.AttendanceStatus;
import com.campus.hostel.domain.enums.CrossHostelScope;
import com.campus.hostel.domain.enums.NotificationKind;
import com.campus.hostel.domain.enums.RoleName;
import com.campus.hostel.dto.AttendanceDtos;
import com.campus.hostel.dto.ImportDtos;
import com.campus.hostel.repository.*;
import com.campus.hostel.security.AccessControlService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.Instant;
import java.time.LocalDate;
import java.util.*;

@Service
@RequiredArgsConstructor
public class AttendanceService {

    private final AttendanceSessionRepository sessionRepository;
    private final AttendanceRecordRepository recordRepository;
    private final AttendanceCorrectionRepository correctionRepository;
    private final HostelRepository hostelRepository;
    private final StudentRepository studentRepository;
    private final AccessControlService accessControlService;
    private final NotificationService notificationService;
    private final AuditService auditService;

    @Transactional
    public AttendanceDtos.AttendanceSessionResponse getOrCreateSession(User actor, Long hostelId, String hostelName, LocalDate date) {
        Hostel hostel = resolveHostel(actor, hostelId, hostelName, CrossHostelScope.ATTENDANCE);
        LocalDate targetDate = date != null ? date : LocalDate.now();
        AttendanceSession session = sessionRepository.findByHostelIdAndSessionDate(hostel.getId(), targetDate)
                .orElseGet(() -> sessionRepository.save(AttendanceSession.builder()
                        .hostel(hostel)
                        .sessionDate(targetDate)
                        .createdBy(actor)
                        .build()));

        List<AttendanceRecord> records = recordRepository.findByHostelIdAndDate(hostel.getId(), targetDate);
        Map<UUID, AttendanceStatus> map = new LinkedHashMap<>();
        List<AttendanceDtos.AttendanceRecordDto> dtos = new ArrayList<>();
        for (AttendanceRecord r : records) {
            map.put(r.getStudent().getId(), r.getStatus());
            dtos.add(toRecordDto(r));
        }
        return new AttendanceDtos.AttendanceSessionResponse(
                hostel.getId(), hostel.getName(), targetDate, session.isFinalized(), map, dtos);
    }

    @Transactional
    public int saveRecords(User actor, AttendanceDtos.SaveAttendanceRequest req) {
        Hostel hostel = resolveHostel(actor, req.hostelId(), req.hostelName(), CrossHostelScope.ATTENDANCE);
        if (actor.getPrimaryRole() != RoleName.SUPER_ADMIN
                && !accessControlService.canManageHostel(actor, hostel.getId(), req.date())) {
            throw ApiException.forbidden("Only the active warden managing this hostel can save attendance");
        }

        AttendanceSession session = sessionRepository.findByHostelIdAndSessionDate(hostel.getId(), req.date())
                .orElseGet(() -> sessionRepository.save(AttendanceSession.builder()
                        .hostel(hostel)
                        .sessionDate(req.date())
                        .createdBy(actor)
                        .build()));

        int savedCount = 0;
        for (AttendanceDtos.AttendanceMarkItem item : req.marks()) {
            Student student = resolveStudentForHostel(item, hostel.getId());
            if (student == null) continue;

            Optional<AttendanceRecord> existingOpt = recordRepository.findBySessionIdAndStudentId(session.getId(), student.getId());
            if (existingOpt.isPresent()) {
                AttendanceRecord existing = existingOpt.get();
                AttendanceStatus oldStatus = existing.getStatus();
                if (oldStatus != item.status()) {
                    correctionRepository.save(AttendanceCorrection.builder()
                            .attendanceRecord(existing)
                            .oldStatus(oldStatus)
                            .newStatus(item.status())
                            .editedBy(actor)
                            .reason(req.correctionReason() != null && !req.correctionReason().isBlank()
                                    ? req.correctionReason().trim()
                                    : "Warden attendance update")
                            .editedAt(Instant.now())
                            .build());
                }
                existing.setStatus(item.status());
                existing.setRemarks(item.remarks());
                existing.setMarkedBy(actor);
                existing.setUpdatedAt(Instant.now());
                recordRepository.save(existing);
            } else {
                recordRepository.save(AttendanceRecord.builder()
                        .session(session)
                        .student(student)
                        .hostel(hostel)
                        .attendanceDate(req.date())
                        .status(item.status())
                        .remarks(item.remarks())
                        .markedBy(actor)
                        .updatedAt(Instant.now())
                        .build());
            }
            savedCount++;
        }

        if (savedCount > 0) {
            auditService.log(actor,
                    "Saved " + savedCount + " attendance mark(s) for " + hostel.getName() + " on " + req.date(),
                    "AttendanceSession", session.getId().toString(), req.correctionReason(), null, "SAVED=" + savedCount, hostel.getId());
            notificationService.sendAsync(
                    null,
                    "approvers",
                    hostel,
                    "Attendance submitted",
                    actor.getName() + " saved " + savedCount + " attendance mark(s) for " + hostel.getName() + " (" + req.date() + ").",
                    NotificationKind.INFO
            );
        }
        return savedCount;
    }

    @Transactional
    public AttendanceDtos.AttendanceBulkUploadResponse bulkUpload(
            User actor, Long hostelId, String hostelName, LocalDate date, List<AttendanceDtos.AttendanceMarkItem> rows) {
        Hostel hostel = resolveHostel(actor, hostelId, hostelName, CrossHostelScope.ATTENDANCE);
        if (actor.getPrimaryRole() != RoleName.SUPER_ADMIN
                && !accessControlService.canManageHostel(actor, hostel.getId(), date)) {
            throw ApiException.forbidden("Only the active warden managing this hostel can upload attendance");
        }

        List<ImportDtos.ImportIssueDto> issues = new ArrayList<>();
        List<AttendanceDtos.AttendanceMarkItem> validItems = new ArrayList<>();
        for (int i = 0; i < rows.size(); i++) {
            AttendanceDtos.AttendanceMarkItem row = rows.get(i);
            Student student = resolveStudentForHostel(row, hostel.getId());
            if (student == null) {
                issues.add(new ImportDtos.ImportIssueDto(
                        i + 2,
                        (row.registrationNumber() != null ? row.registrationNumber() : "Student") + " is not a student of " + hostel.getName(),
                        row.registrationNumber()
                ));
                continue;
            }
            validItems.add(new AttendanceDtos.AttendanceMarkItem(student.getId(), student.getRegistrationNumber(), row.status(), row.remarks()));
        }

        int imported = 0;
        if (!validItems.isEmpty()) {
            imported = saveRecords(actor, new AttendanceDtos.SaveAttendanceRequest(hostel.getId(), hostel.getName(), date, validItems, "CSV bulk attendance upload"));
        }
        return new AttendanceDtos.AttendanceBulkUploadResponse(imported, issues.size(), issues);
    }

    @Transactional(readOnly = true)
    public AttendanceDtos.AttendanceTotalsDto computeTotalsForStudent(UUID studentId, LocalDate from, LocalDate to) {
        List<AttendanceRecord> list = recordRepository.findByStudentIdAndDateBetween(studentId, from, to);
        return aggregate(list);
    }

    @Transactional(readOnly = true)
    public List<AttendanceDtos.AttendanceRecordDto> recordsForStudent(UUID studentId, LocalDate from, LocalDate to) {
        return recordRepository.findByStudentIdAndDateBetween(studentId, from, to).stream()
                .map(this::toRecordDto)
                .toList();
    }

    @Transactional(readOnly = true)
    public List<AttendanceDtos.AttendanceReportRowDto> report(User actor, Long hostelId, String view, LocalDate from, LocalDate to) {
        String cleanView = view == null ? "room" : view.trim().toLowerCase();
        if ("hostel".equals(cleanView)) {
            List<Long> hostelIds = actor.getPrimaryRole() == RoleName.SUPER_ADMIN || actor.getPrimaryRole() == RoleName.STUDENT_AFFAIRS
                    ? hostelRepository.findAllByActiveTrueOrderByNameAsc().stream().map(Hostel::getId).toList()
                    : accessControlService.managedHostelIds(actor, LocalDate.now());

            List<AttendanceDtos.AttendanceReportRowDto> rows = new ArrayList<>();
            for (Long hid : hostelIds) {
                Hostel h = hostelRepository.findById(hid).orElse(null);
                if (h == null) continue;
                List<AttendanceRecord> recs = recordRepository.findByHostelIdAndDateBetween(hid, from, to);
                rows.add(new AttendanceDtos.AttendanceReportRowDto(String.valueOf(hid), h.getName(), aggregate(recs)));
            }
            return rows;
        }

        Hostel hostel = resolveHostel(actor, hostelId, null, CrossHostelScope.ATTENDANCE);
        List<AttendanceRecord> records = recordRepository.findByHostelIdAndDateBetween(hostel.getId(), from, to);
        List<Student> students = studentRepository.findByHostelIdAndActiveTrueAndSoftDeletedAtIsNullOrderByNameAsc(hostel.getId());

        if ("student".equals(cleanView)) {
            Map<UUID, List<AttendanceRecord>> byStudent = new HashMap<>();
            for (AttendanceRecord r : records) {
                byStudent.computeIfAbsent(r.getStudent().getId(), k -> new ArrayList<>()).add(r);
            }
            return students.stream()
                    .map(s -> new AttendanceDtos.AttendanceReportRowDto(
                            s.getId().toString(),
                            s.getName() + " · " + s.getRegistrationNumber(),
                            aggregate(byStudent.getOrDefault(s.getId(), List.of()))
                    ))
                    .toList();
        }

        // Default: room-wise
        Map<String, List<AttendanceRecord>> byRoom = new TreeMap<>();
        for (Student s : students) {
            if (s.getRoomNumber() != null && !s.getRoomNumber().isBlank()) {
                byRoom.putIfAbsent(s.getRoomNumber(), new ArrayList<>());
            }
        }
        for (AttendanceRecord r : records) {
            String roomNo = r.getStudent().getRoomNumber() != null ? r.getStudent().getRoomNumber() : "-";
            byRoom.computeIfAbsent(roomNo, k -> new ArrayList<>()).add(r);
        }
        return byRoom.entrySet().stream()
                .map(e -> new AttendanceDtos.AttendanceReportRowDto(e.getKey(), "Room " + e.getKey(), aggregate(e.getValue())))
                .toList();
    }

    @Transactional(readOnly = true)
    public String exportReportCsv(User actor, Long hostelId, String view, LocalDate from, LocalDate to) {
        List<AttendanceDtos.AttendanceReportRowDto> rows = report(actor, hostelId, view, from, to);
        StringBuilder sb = new StringBuilder("Label,Present,Absent,OnLeave,Marked,Percent\n");
        for (AttendanceDtos.AttendanceReportRowDto row : rows) {
            AttendanceDtos.AttendanceTotalsDto t = row.totals();
            sb.append('"').append(row.label().replace("\"", "\"\"")).append('"').append(',')
              .append(t.present()).append(',')
              .append(t.absent()).append(',')
              .append(t.onLeave()).append(',')
              .append(t.marked()).append(',')
              .append(Math.round(t.percent())).append("%\n");
        }
        return sb.toString();
    }

    private Hostel resolveHostel(User actor, Long hostelId, String hostelName, CrossHostelScope scope) {
        Hostel hostel = null;
        if (hostelId != null) {
            hostel = hostelRepository.findById(hostelId).orElseThrow(() -> ApiException.notFound("Hostel not found"));
        } else if (hostelName != null && !hostelName.isBlank()) {
            hostel = hostelRepository.findByNameIgnoreCase(hostelName.trim())
                    .orElseThrow(() -> ApiException.notFound("Hostel not found"));
        } else {
            List<Long> managed = accessControlService.managedHostelIds(actor, LocalDate.now());
            if (!managed.isEmpty()) {
                hostel = hostelRepository.findById(managed.get(0)).orElse(null);
            } else if (actor.getPrimaryHostel() != null) {
                hostel = actor.getPrimaryHostel();
            }
        }
        if (hostel == null) {
            throw ApiException.badRequest("Hostel is required");
        }
        if (!accessControlService.canAccessHostelScope(actor, hostel.getId(), scope)) {
            throw ApiException.forbidden("You do not have access to this hostel's attendance");
        }
        return hostel;
    }

    private Student resolveStudentForHostel(AttendanceDtos.AttendanceMarkItem item, Long hostelId) {
        Optional<Student> found = Optional.empty();
        if (item.studentId() != null) {
            found = studentRepository.findById(item.studentId());
        } else if (item.registrationNumber() != null && !item.registrationNumber().isBlank()) {
            found = studentRepository.findByRegistrationNumberIgnoreCase(item.registrationNumber().trim());
        }
        if (found.isEmpty()) return null;
        Student s = found.get();
        if (s.getHostel() == null || !s.getHostel().getId().equals(hostelId)) {
            return null;
        }
        return s;
    }

    private AttendanceDtos.AttendanceTotalsDto aggregate(List<AttendanceRecord> list) {
        int present = 0;
        int absent = 0;
        int onLeave = 0;
        for (AttendanceRecord r : list) {
            switch (r.getStatus()) {
                case PRESENT -> present++;
                case ABSENT -> absent++;
                case ON_LEAVE -> onLeave++;
            }
        }
        int marked = present + absent + onLeave;
        double pct = marked == 0 ? 0.0 : (present * 100.0) / marked;
        return new AttendanceDtos.AttendanceTotalsDto(present, absent, onLeave, marked, pct);
    }

    private AttendanceDtos.AttendanceRecordDto toRecordDto(AttendanceRecord r) {
        return new AttendanceDtos.AttendanceRecordDto(
                r.getId(),
                r.getStudent().getId(),
                r.getStudent().getRegistrationNumber(),
                r.getStudent().getName(),
                r.getStudent().getRoomNumber() != null ? r.getStudent().getRoomNumber() : "",
                r.getAttendanceDate(),
                r.getStatus(),
                r.getRemarks(),
                r.getUpdatedAt()
        );
    }
}
