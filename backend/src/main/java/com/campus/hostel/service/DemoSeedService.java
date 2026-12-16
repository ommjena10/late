package com.campus.hostel.service;

import com.campus.hostel.config.AppProperties;
import com.campus.hostel.domain.entity.*;
import com.campus.hostel.domain.enums.*;
import com.campus.hostel.repository.*;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.CommandLineRunner;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.Instant;
import java.time.LocalDate;
import java.time.LocalTime;
import java.time.temporal.ChronoUnit;
import java.util.*;

@Component
@RequiredArgsConstructor
@Slf4j
public class DemoSeedService implements CommandLineRunner {

    private final AppProperties appProperties;
    private final HostelRepository hostelRepository;
    private final RoleRepository roleRepository;
    private final UserRepository userRepository;
    private final UserRoleRepository userRoleRepository;
    private final StudentRepository studentRepository;
    private final StudentCoordinatorRepository coordinatorRepository;
    private final GuardProfileRepository guardProfileRepository;
    private final WardenAssignmentRepository wardenAssignmentRepository;
    private final PermissionRequestRepository permissionRepository;
    private final LateEntryRequestRepository lateEntryRepository;
    private final LateEntryUsageRepository usageRepository;
    private final GateEventRepository gateEventRepository;
    private final AttendanceSessionRepository attendanceSessionRepository;
    private final AttendanceRecordRepository attendanceRecordRepository;
    private final CrossHostelAccessRepository crossHostelRepository;
    private final NotificationRepository notificationRepository;
    private final AuditLogRepository auditLogRepository;
    private final PasswordEncoder passwordEncoder;
    private final HostelService hostelService;
    private final BarcodeService barcodeService;
    private final SettingsService settingsService;

    @Override
    @Transactional
    public void run(String... args) {
        if (!appProperties.getSeed().isEnabled()) {
            return;
        }
        settingsService.getSettings();
        if (hostelRepository.count() > 0 || userRepository.count() > 0) {
            return;
        }

        log.info("Seeding initial hostels, accounts, rooms, requests and gate logs...");

        Hostel sunrise = createHostel("HOSTEL-A", "Sunrise Hostel", "Block A", HostelType.BOYS,
                "Sunrise Hostel is a secure, well-ventilated residence on the north campus. Gate access is controlled 24x7, every floor has Wi-Fi, and the mess serves three meals a day. Quiet hours run from 10 PM to 6 AM.",
                "4.60", 4, 2);
        Hostel lotus = createHostel("HOSTEL-B", "Lotus Hostel", "Block B", HostelType.GIRLS,
                "Lotus Hostel is a quiet, green residence beside the library. Every room has a study desk, and the reading room stays open until 11 PM.",
                "4.30", 3, 3);
        Hostel pine = createHostel("HOSTEL-C", "Pine Hostel", "Block C", HostelType.BOYS,
                "Pine Hostel is the newest block, with an in-house gym and a 24x7 canteen. Visitors are received in the lobby between 9 AM and 8 PM.",
                "4.70", 5, 2);

        String defaultHash = passwordEncoder.encode("Password@123");
        String adminHash = passwordEncoder.encode(appProperties.getBootstrap().getAdminPassword());

        User vikram = createUser("SA-001", appProperties.getBootstrap().getAdminName(),
                appProperties.getBootstrap().getAdminEmail(), null, appProperties.getBootstrap().getAdminEmail(),
                adminHash, RoleName.SUPER_ADMIN, sunrise, "", ApprovalStatus.APPROVED, true);

        User meera = createUser("FA-0412", "Dr. Meera Iyer", "meera.iyer@college.edu", null, "meera.iyer@college.edu",
                defaultHash, RoleName.STUDENT_AFFAIRS, sunrise, "", ApprovalStatus.APPROVED, true);

        User suresh = createUser("WD-07", "Mr. Suresh Kumar", "warden.sunrise@college.edu", null, "warden.sunrise@college.edu",
                defaultHash, RoleName.HOSTEL_WARDEN, sunrise, "", ApprovalStatus.APPROVED, true);
        User anita = createUser("WD-08", "Mrs. Anita Desai", "warden.lotus@college.edu", null, "warden.lotus@college.edu",
                defaultHash, RoleName.HOSTEL_WARDEN, lotus, "", ApprovalStatus.APPROVED, true);
        User iqbal = createUser("WD-09", "Mr. Iqbal Khan", "warden.pine@college.edu", null, "warden.pine@college.edu",
                defaultHash, RoleName.HOSTEL_WARDEN, pine, "", ApprovalStatus.APPROVED, true);

        wardenAssignmentRepository.save(WardenAssignment.builder().user(suresh).hostel(sunrise).primary(true).active(true).build());
        wardenAssignmentRepository.save(WardenAssignment.builder().user(anita).hostel(lotus).primary(true).active(true).build());
        wardenAssignmentRepository.save(WardenAssignment.builder().user(iqbal).hostel(pine).primary(true).active(true).build());

        User rohan = createUser("SC-2026-01", "Rohan Mehta", "rohan@college.edu", null, "rohan@college.edu",
                defaultHash, RoleName.STUDENT_COORDINATOR, sunrise, "Robotics Club", ApprovalStatus.APPROVED, true);
        User kiran = createUser("SC-2026-03", "Kiran Shah", "kiran@college.edu", null, "kiran@college.edu",
                defaultHash, RoleName.STUDENT_COORDINATOR, lotus, "Literary Society", ApprovalStatus.APPROVED, true);
        coordinatorRepository.save(StudentCoordinator.builder().user(rohan).hostel(sunrise).clubName("Robotics Club").active(true).build());
        coordinatorRepository.save(StudentCoordinator.builder().user(kiran).hostel(lotus).clubName("Literary Society").active(true).build());

        User ramesh = createUser("GD-03", "Ramesh Yadav", "gate.sunrise@college.edu", null, "gate.sunrise@college.edu",
                defaultHash, RoleName.GATE_GUARD, sunrise, "", ApprovalStatus.APPROVED, true);
        guardProfileRepository.save(GuardProfile.builder().user(ramesh).hostel(sunrise).gateName("Main Gate").active(true).build());

        Student aarav = createStudent("21CS101", "Aarav Sharma", "aarav@college.edu", null, sunrise, "204", "CSE", "3rd / 6", MovementStatus.INSIDE_HOSTEL, defaultHash);
        Student priya = createStudent("21EC204", "Priya Nair", "priya@college.edu", null, sunrise, "112", "ECE", "3rd / 6", MovementStatus.INSIDE_HOSTEL, defaultHash);
        Student rahul = createStudent("22ME017", "Rahul Verma", null, "9876501234", sunrise, "118", "ME", "2nd / 4", MovementStatus.OUTSIDE_HOSTEL, defaultHash);
        Student sneha = createStudent("22IT042", "Sneha Patil", "sneha@college.edu", null, sunrise, "204", "IT", "2nd / 4", MovementStatus.INSIDE_HOSTEL, defaultHash);
        Student ishita = createStudent("23EE011", "Ishita Joshi", "ishita@college.edu", null, lotus, "301", "EE", "1st / 2", MovementStatus.INSIDE_HOSTEL, defaultHash);
        Student kavya = createStudent("23EE015", "Kavya Rao", null, "9123456780", lotus, "301", "EE", "1st / 2", MovementStatus.INSIDE_HOSTEL, defaultHash);
        Student dev = createStudent("23ME031", "Dev Malhotra", "dev@college.edu", null, pine, "410", "ME", "1st / 2", MovementStatus.INSIDE_HOSTEL, defaultHash);

        String[] firstNames = {"Arjun", "Diya", "Kabir", "Ananya", "Yash", "Tara", "Ira", "Dhruv"};
        String[] lastNames = {"Mehta", "Kapoor", "Sethi", "Bansal", "Rawat"};
        List<Student> sunriseStudents = new ArrayList<>(List.of(aarav, priya, rahul, sneha));
        Student arjun = null;
        for (int i = 0; i < 12; i++) {
            String fullName = firstNames[i % firstNames.length] + " " + lastNames[(i / firstNames.length) % lastNames.length];
            String code = "24CS" + (101 + i);
            String roomNo = String.valueOf(100 + (i % 4) * 100 + (i % 4) + 1);
            Student st = createStudent(code, fullName, "student" + i + "@college.edu", null, sunrise, roomNo, "CSE", "1st / 2", MovementStatus.INSIDE_HOSTEL, defaultHash);
            sunriseStudents.add(st);
            if (i == 0) arjun = st;
        }

        // Pending registrations (Student + Coordinator)
        User tanviPending = User.builder()
                .code("24EE002").name("Tanvi Bose").email("tanvi@college.edu").contact("tanvi@college.edu")
                .passwordHash(defaultHash).primaryRole(RoleName.STUDENT).primaryHostel(lotus)
                .requestedRoomNo("305").requestedBranch("EE").requestedYearSem("1st / 2")
                .approvalStatus(ApprovalStatus.PENDING).active(false)
                .createdAt(Instant.now().minus(5, ChronoUnit.HOURS)).updatedAt(Instant.now()).build();
        userRepository.save(tanviPending);

        User mohitPending = User.builder()
                .code("SC-2026-02").name("Mohit Arora").phone("9988776655").contact("9988776655")
                .passwordHash(defaultHash).primaryRole(RoleName.STUDENT_COORDINATOR).primaryHostel(pine)
                .clubName("Debate Club").requestedBranch("ME").requestedYearSem("3rd / 6")
                .approvalStatus(ApprovalStatus.PENDING).active(false)
                .createdAt(Instant.now().minus(2, ChronoUnit.HOURS)).updatedAt(Instant.now()).build();
        userRepository.save(mohitPending);

        LocalDate today = LocalDate.now();
        Instant now = Instant.now();

        permissionRepository.save(PermissionRequest.builder()
                .student(aarav).hostel(sunrise).requestType(PermissionType.PERMISSION)
                .fromDate(today.plusDays(1)).toDate(today.plusDays(2))
                .reason("Family function at home, need permission to leave on Saturday.")
                .status(RequestStatus.PENDING).createdAt(now.minus(3, ChronoUnit.HOURS)).build());
        permissionRepository.save(PermissionRequest.builder()
                .student(rahul).hostel(sunrise).requestType(PermissionType.OUTING)
                .fromDate(today).toDate(today)
                .reason("City library visit for a project.")
                .status(RequestStatus.APPROVED).reviewedBy(rohan).reviewerName(rohan.getName())
                .reviewedAt(now.minus(40, ChronoUnit.MINUTES)).createdAt(now.minus(4, ChronoUnit.HOURS)).build());
        permissionRepository.save(PermissionRequest.builder()
                .student(sneha).hostel(sunrise).requestType(PermissionType.LEAVE)
                .fromDate(today.plusDays(3)).toDate(today.plusDays(6))
                .reason("Medical checkup in my hometown.")
                .status(RequestStatus.REJECTED).reviewedBy(rohan).reviewerName(rohan.getName())
                .reviewerNote("Please attach medical appointment note").reviewedAt(now.minus(2, ChronoUnit.HOURS))
                .createdAt(now.minus(6, ChronoUnit.HOURS)).build());
        permissionRepository.save(PermissionRequest.builder()
                .student(kavya).hostel(lotus).requestType(PermissionType.OUTING)
                .fromDate(today).toDate(today)
                .reason("Group study at the city library.")
                .status(RequestStatus.APPROVED).reviewedBy(kiran).reviewerName(kiran.getName())
                .reviewedAt(now.minus(1, ChronoUnit.HOURS)).createdAt(now.minus(5, ChronoUnit.HOURS)).build());
        permissionRepository.save(PermissionRequest.builder()
                .student(dev).hostel(pine).requestType(PermissionType.PERMISSION)
                .fromDate(today.plusDays(2)).toDate(today.plusDays(2))
                .reason("Visit to the hospital for a checkup.")
                .status(RequestStatus.PENDING).createdAt(now.minus(2, ChronoUnit.HOURS)).build());
        if (arjun != null) {
            permissionRepository.save(PermissionRequest.builder()
                    .student(arjun).hostel(sunrise).requestType(PermissionType.PERMISSION)
                    .fromDate(today.plusDays(3)).toDate(today.plusDays(4))
                    .reason("Attending a cousin's wedding in the city, need two days off.")
                    .status(RequestStatus.PENDING).createdAt(now.minus(1, ChronoUnit.HOURS)).build());
        }

        // Late entries (Aarav has 2 approved entries this month)
        lateEntryRepository.save(LateEntryRequest.builder()
                .student(priya).hostel(sunrise).requestDate(today)
                .expectedReturnTime(LocalTime.of(21, 45)).expectedReturnLabel("9:45 PM")
                .reason("Evening lab session runs until 9:30 PM.")
                .status(RequestStatus.PENDING).createdAt(now.minus(1, ChronoUnit.HOURS)).build());

        lateEntryRepository.save(LateEntryRequest.builder()
                .student(aarav).hostel(sunrise).requestDate(today.minusDays(1))
                .expectedReturnTime(LocalTime.of(23, 30)).expectedReturnLabel("11:30 PM")
                .reason("Hackathon finals ran until midnight.")
                .status(RequestStatus.APPROVED).quotaConsumed(true)
                .reviewedBy(meera).reviewerName(meera.getName()).reviewedAt(now.minus(1, ChronoUnit.DAYS))
                .createdAt(now.minus(1, ChronoUnit.DAYS)).build());

        lateEntryRepository.save(LateEntryRequest.builder()
                .student(aarav).hostel(sunrise).requestDate(today)
                .expectedReturnTime(LocalTime.of(22, 30)).expectedReturnLabel("10:30 PM")
                .reason("Project review meeting with the professor in the evening.")
                .status(RequestStatus.APPROVED).quotaConsumed(true)
                .reviewedBy(meera).reviewerName(meera.getName()).reviewerNote("Be back before 11 PM.")
                .reviewedAt(now.minus(15, ChronoUnit.MINUTES)).createdAt(now.minus(2, ChronoUnit.HOURS)).build());

        usageRepository.save(LateEntryUsage.builder()
                .student(aarav).usageYear(today.getYear()).usageMonth(today.getMonthValue())
                .approvedCount(2).overrideCount(0).updatedAt(now).build());

        lateEntryRepository.save(LateEntryRequest.builder()
                .student(ishita).hostel(lotus).requestDate(today)
                .expectedReturnTime(LocalTime.of(23, 0)).expectedReturnLabel("11:00 PM")
                .reason("Library event that runs late tonight.")
                .status(RequestStatus.APPROVED).quotaConsumed(true)
                .reviewedBy(meera).reviewerName(meera.getName()).reviewedAt(now.minus(20, ChronoUnit.MINUTES))
                .createdAt(now.minus(3, ChronoUnit.HOURS)).build());
        usageRepository.save(LateEntryUsage.builder()
                .student(ishita).usageYear(today.getYear()).usageMonth(today.getMonthValue())
                .approvedCount(1).overrideCount(0).updatedAt(now).build());

        if (arjun != null) {
            lateEntryRepository.save(LateEntryRequest.builder()
                    .student(arjun).hostel(sunrise).requestDate(today)
                    .expectedReturnTime(LocalTime.of(22, 15)).expectedReturnLabel("10:15 PM")
                    .reason("Hospital visit for a family member, returning late.")
                    .status(RequestStatus.PENDING).createdAt(now.minus(45, ChronoUnit.MINUTES)).build());
        }

        // Gate events
        gateEventRepository.save(GateEvent.builder()
                .student(rahul).hostel(sunrise).guardUser(ramesh).guardName(ramesh.getName())
                .action(GateAction.EXIT).decision(GateDecision.ALLOWED).entryStatus(EntryStatus.NORMAL)
                .scannedAt(now.minus(30, ChronoUnit.MINUTES)).build());
        gateEventRepository.save(GateEvent.builder()
                .student(aarav).hostel(sunrise).guardUser(ramesh).guardName(ramesh.getName())
                .action(GateAction.ENTRY).decision(GateDecision.ALLOWED).entryStatus(EntryStatus.NORMAL)
                .scannedAt(now.minus(1, ChronoUnit.HOURS)).build());
        gateEventRepository.save(GateEvent.builder()
                .student(priya).hostel(sunrise).guardUser(ramesh).guardName(ramesh.getName())
                .action(GateAction.EXIT).decision(GateDecision.BLOCKED).entryStatus(EntryStatus.BLOCKED)
                .reason("No approved outing pass for today")
                .scannedAt(now.minus(2, ChronoUnit.HOURS)).build());
        gateEventRepository.save(GateEvent.builder()
                .student(sneha).hostel(sunrise).guardUser(ramesh).guardName(ramesh.getName())
                .action(GateAction.ENTRY).decision(GateDecision.ALLOWED).entryStatus(EntryStatus.NORMAL)
                .scannedAt(now.minus(3, ChronoUnit.HOURS)).build());

        // Attendance for past 6 days in Sunrise Hostel
        for (int d = 1; d <= 6; d++) {
            LocalDate day = today.minusDays(d);
            AttendanceSession session = attendanceSessionRepository.save(AttendanceSession.builder()
                    .hostel(sunrise).sessionDate(day).createdBy(suresh).build());
            for (int i = 0; i < sunriseStudents.size(); i++) {
                AttendanceStatus status = (i + d) % 9 == 0
                        ? AttendanceStatus.ABSENT
                        : ((i + d) % 13 == 0 ? AttendanceStatus.ON_LEAVE : AttendanceStatus.PRESENT);
                attendanceRecordRepository.save(AttendanceRecord.builder()
                        .session(session).student(sunriseStudents.get(i)).hostel(sunrise)
                        .attendanceDate(day).status(status).markedBy(suresh).build());
            }
        }

        // Cross-hostel data access grants
        crossHostelRepository.save(CrossHostelAccess.builder()
                .requester(suresh).targetHostel(lotus).scope(CrossHostelScope.ROSTER).durationDays(2)
                .reason("Checking room allotments for the joint inspection.")
                .status(CrossHostelStatus.APPROVED).decidedBy(anita)
                .approvedAt(now.minus(4, ChronoUnit.HOURS)).expiresAt(now.plus(2, ChronoUnit.DAYS))
                .createdAt(now.minus(4, ChronoUnit.HOURS)).build());
        crossHostelRepository.save(CrossHostelAccess.builder()
                .requester(iqbal).targetHostel(sunrise).scope(CrossHostelScope.LEAVES).durationDays(1)
                .reason("Need to see late-entry approvals for the visitor policy review.")
                .status(CrossHostelStatus.PENDING).createdAt(now.minus(1, ChronoUnit.HOURS)).build());

        // Notifications
        notificationRepository.save(Notification.builder()
                .recipientKey("office:" + sunrise.getName()).hostel(sunrise)
                .title("Late entry approved").body("Aarav Sharma (21CS101, room 204) is expected back at 10:30 PM.")
                .kind(NotificationKind.ALERT).createdAt(now.minus(15, ChronoUnit.MINUTES)).build());
        notificationRepository.save(Notification.builder()
                .recipientUser(suresh).recipientKey("user:" + suresh.getId()).hostel(sunrise)
                .title("Late entry approved").body("Aarav Sharma (21CS101, room 204) is expected back at 10:30 PM.")
                .kind(NotificationKind.ALERT).createdAt(now.minus(15, ChronoUnit.MINUTES)).build());
        notificationRepository.save(Notification.builder()
                .recipientKey("guards:" + sunrise.getName()).hostel(sunrise)
                .title("Expected late entry").body("Aarav Sharma is expected back at 10:30 PM.")
                .kind(NotificationKind.INFO).createdAt(now.minus(15, ChronoUnit.MINUTES)).build());
        notificationRepository.save(Notification.builder()
                .recipientUser(aarav.getUser()).recipientKey("user:" + aarav.getUser().getId()).hostel(sunrise)
                .title("Late entry approved").body("Your late-entry request for tonight was approved. Note: Be back before 11 PM.")
                .kind(NotificationKind.APPROVAL).createdAt(now.minus(15, ChronoUnit.MINUTES)).build());
        notificationRepository.save(Notification.builder()
                .recipientKey("approvers").hostel(lotus)
                .title("New student registration").body("Tanvi Bose (24EE002) asked to join Lotus Hostel.")
                .kind(NotificationKind.INFO).createdAt(now.minus(5, ChronoUnit.HOURS)).build());

        // Audit logs
        auditLogRepository.save(AuditLog.builder().actorId(rohan.getId()).actorName(rohan.getName()).action("Approved outing for Rahul Verma").createdAt(now.minus(40, ChronoUnit.MINUTES)).build());
        auditLogRepository.save(AuditLog.builder().actorId(meera.getId()).actorName(meera.getName()).action("Approved late entry for Aarav Sharma").createdAt(now.minus(15, ChronoUnit.MINUTES)).build());
        auditLogRepository.save(AuditLog.builder().actorId(ramesh.getId()).actorName(ramesh.getName()).action("Exit blocked (No approved outing pass for today): Priya Nair").createdAt(now.minus(2, ChronoUnit.HOURS)).build());
        auditLogRepository.save(AuditLog.builder().actorId(suresh.getId()).actorName(suresh.getName()).action("Requested roster from Lotus Hostel for 2 day(s)").createdAt(now.minus(4, ChronoUnit.HOURS)).build());
        auditLogRepository.save(AuditLog.builder().actorId(vikram.getId()).actorName(vikram.getName()).action("Initialized JWT signing key v1").createdAt(now.minus(5, ChronoUnit.HOURS)).build());

        log.info("Initial seed completed.");
    }

    private Hostel createHostel(String code, String name, String block, HostelType type, String desc,
                                String rating, int floors, int bedsPerRoom) {
        Hostel hostel = hostelRepository.save(Hostel.builder()
                .hostelCode(code)
                .name(name)
                .blockLabel(block)
                .hostelType(type)
                .description(desc)
                .rating(new BigDecimal(rating))
                .floorsCount(floors)
                .bedsPerRoom(bedsPerRoom)
                .amenities("Free Wi-Fi,Study Hall,Laundry,Gym Access")
                .build());
        hostelService.provisionDefaultHierarchy(hostel, floors, bedsPerRoom);
        return hostel;
    }

    private User createUser(String code, String name, String email, String phone, String contact,
                            String hash, RoleName role, Hostel hostel, String club,
                            ApprovalStatus status, boolean active) {
        User user = userRepository.save(User.builder()
                .code(code)
                .name(name)
                .email(email)
                .phone(phone)
                .contact(contact)
                .passwordHash(hash)
                .primaryRole(role)
                .primaryHostel(hostel)
                .clubName(club)
                .approvalStatus(status)
                .active(active)
                .build());
        roleRepository.findByName(role).ifPresent(r ->
                userRoleRepository.save(UserRole.builder().user(user).role(r).build()));
        return user;
    }

    private Student createStudent(String code, String name, String email, String phone, Hostel hostel,
                                  String roomNo, String dept, String yearSem, MovementStatus movement, String hash) {
        String contact = email != null ? email : phone;
        User user = createUser(code, name, email, phone, contact, hash, RoleName.STUDENT, hostel, "", ApprovalStatus.APPROVED, true);
        Student student = studentRepository.save(Student.builder()
                .user(user)
                .registrationNumber(code)
                .name(name)
                .email(email)
                .phone(phone)
                .residenceType(ResidenceType.HOSTELLER)
                .hostel(hostel)
                .roomNumber(roomNo)
                .blockLabel(hostel.getBlockLabel())
                .department(dept)
                .yearSemester(yearSem)
                .movementStatus(movement)
                .active(true)
                .build());
        hostelService.allocateRoomNumberIfAvailable(student, hostel, roomNo, user);
        barcodeService.getOrIssueActiveToken(student);
        return student;
    }
}
