import 'package:material_ui/material_ui.dart';

enum UserRole { student, coordinator, admin, warden, guard, superAdmin }

extension UserRoleX on UserRole {
  String get label => switch (this) {
        UserRole.student => 'Student',
        UserRole.coordinator => 'Student Coordinator',
        UserRole.admin => 'Faculty / Student Affairs',
        UserRole.warden => 'Hostel Warden',
        UserRole.guard => 'Gate Guard',
        UserRole.superAdmin => 'Super Admin',
      };

  String get shortLabel => switch (this) {
        UserRole.student => 'Student',
        UserRole.coordinator => 'Coordinator',
        UserRole.admin => 'Faculty',
        UserRole.warden => 'Warden',
        UserRole.guard => 'Guard',
        UserRole.superAdmin => 'Super Admin',
      };
}

/// Permissions a Super Admin can switch on for a Faculty or other account.
enum AppPermission {
  approveRegistrations,
  uploadStudents,
  approveLateEntries,
  viewReports,
  manageHostels,
  manageSettings,
}

extension AppPermissionX on AppPermission {
  String get label => switch (this) {
        AppPermission.approveRegistrations => 'Approve registrations',
        AppPermission.uploadStudents => 'Upload student CSV',
        AppPermission.approveLateEntries => 'Approve late entries',
        AppPermission.viewReports => 'View reports',
        AppPermission.manageHostels => 'Manage hostels',
        AppPermission.manageSettings => 'Manage settings',
      };
}

class AppUser {
  const AppUser({
    required this.id,
    required this.name,
    required this.code,
    required this.role,
    required this.hostel,
    this.room = '',
    this.block = '',
    this.branch = '',
    this.yearSem = '',
    this.contact = '',
    this.clubName = '',
    this.active = true,
    this.permissions = const <AppPermission>{},
  });

  final String id;
  final String name;

  /// Registration number for students, staff ID for everyone else.
  final String code;
  final UserRole role;
  final String hostel;
  final String room;
  final String block;
  final String branch;
  final String yearSem;

  /// Email or phone number.
  final String contact;

  /// Club or organization name, for Student Coordinators.
  final String clubName;
  final bool active;
  final Set<AppPermission> permissions;

  String get firstName => name.split(' ').first;

  String get initials => name
      .split(' ')
      .where((p) => p.isNotEmpty)
      .take(2)
      .map((p) => p[0].toUpperCase())
      .join();

  AppUser copyWith({
    UserRole? role,
    String? hostel,
    String? room,
    bool? active,
    Set<AppPermission>? permissions,
  }) =>
      AppUser(
        id: id,
        name: name,
        code: code,
        role: role ?? this.role,
        hostel: hostel ?? this.hostel,
        room: room ?? this.room,
        block: block,
        branch: branch,
        yearSem: yearSem,
        contact: contact,
        clubName: clubName,
        active: active ?? this.active,
        permissions: permissions ?? this.permissions,
      );

  AppUser withRole(UserRole newRole) => copyWith(role: newRole);
}

enum RequestType { permission, lateEntry, leave, outing }

extension RequestTypeX on RequestType {
  String get label => switch (this) {
        RequestType.permission => 'Permission',
        RequestType.lateEntry => 'Late Entry',
        RequestType.leave => 'Leave',
        RequestType.outing => 'Outing',
      };

  IconData get icon => switch (this) {
        RequestType.permission => Icons.assignment_outlined,
        RequestType.lateEntry => Icons.nightlight_outlined,
        RequestType.leave => Icons.event_outlined,
        RequestType.outing => Icons.directions_walk,
      };
}

enum RequestStatus { pending, approved, rejected }

extension RequestStatusX on RequestStatus {
  String get label => switch (this) {
        RequestStatus.pending => 'Pending',
        RequestStatus.approved => 'Approved',
        RequestStatus.rejected => 'Rejected',
      };
}

class LeaveRequest {
  LeaveRequest({
    required this.id,
    required this.student,
    required this.type,
    required this.from,
    required this.to,
    required this.reason,
    this.arrivalTime = '',
    this.status = RequestStatus.pending,
    DateTime? createdAt,
    this.usedThisMonth,
    this.monthlyLimit,
    this.arrivedToday = false,
    this.emergencyOverride = false,
    this.backendStatus = '',
  }) : createdAt = createdAt ?? DateTime.now();

  final String id;
  final AppUser student;
  final RequestType type;
  final DateTime from;
  final DateTime to;

  /// The mandatory purpose or note the student wrote.
  final String reason;

  /// Late entry only: the expected arrival time, e.g. "10:30 PM".
  final String arrivalTime;
  final DateTime createdAt;
  final int? usedThisMonth;
  final int? monthlyLimit;
  final bool arrivedToday;
  final bool emergencyOverride;
  final String backendStatus;
  RequestStatus status;
  String decisionNote = '';
  String decidedBy = '';
}

class Amenity {
  const Amenity(this.label, this.icon);

  final String label;
  final IconData icon;
}

class Hostel {
  const Hostel({
    required this.name,
    required this.block,
    required this.warden,
    required this.description,
    required this.rating,
    required this.floors,
    required this.beds,
    required this.amenities,
  });

  final String name;
  final String block;
  final String warden;
  final String description;
  final double rating;
  final int floors;
  final int beds;
  final List<Amenity> amenities;
}

class GateScan {
  const GateScan({
    required this.student,
    required this.entering,
    required this.at,
    required this.allowed,
    this.reason,
    this.guard = 'Gate',
    this.statusColor = '',
  });

  final AppUser student;

  /// true = entering the hostel, false = leaving it.
  final bool entering;
  final DateTime at;
  final bool allowed;
  final String? reason;

  /// The guard who recorded the scan.
  final String guard;

  /// GREEN (allowed), ORANGE (approved late entry / warning), RED (blocked).
  final String statusColor;
}

class BarcodePass {
  const BarcodePass({
    required this.registrationNumber,
    required this.studentName,
    required this.hostelName,
    required this.roomNumber,
    required this.qrPayload,
    required this.issuedAt,
  });

  final String registrationNumber;
  final String studentName;
  final String hostelName;
  final String roomNumber;
  final String qrPayload;
  final DateTime issuedAt;
}

class AuditLog {
  const AuditLog({required this.at, required this.actor, required this.action});

  final DateTime at;
  final String actor;
  final String action;
}

enum NoticeKind { info, approval, rejection, alert }

/// An in-app notification. [recipientKey] is a user id, or a group key such as
/// `office:` plus the hostel name, `guards:` plus the hostel name, or `approvers`.
class AppNotice {
  AppNotice({
    required this.id,
    required this.recipientKey,
    required this.title,
    required this.body,
    required this.kind,
    required this.at,
  });

  final String id;
  final String recipientKey;
  final String title;
  final String body;
  final NoticeKind kind;
  final DateTime at;
  bool read = false;
}

/// A student or coordinator who asked to join; waits for approval.
class Registration {
  Registration({
    required this.id,
    required this.role,
    required this.name,
    required this.code,
    required this.hostel,
    required this.room,
    required this.branch,
    required this.yearSem,
    required this.contact,
    required this.clubName,
    required this.submittedAt,
  });

  final String id;
  final UserRole role;
  final String name;
  final String code;
  final String hostel;
  final String room;
  final String branch;
  final String yearSem;
  final String contact;
  final String clubName;
  final DateTime submittedAt;
  RequestStatus status = RequestStatus.pending;
  String decidedBy = '';
}

enum AttendanceStatus { present, absent, onLeave }

extension AttendanceStatusX on AttendanceStatus {
  String get label => switch (this) {
        AttendanceStatus.present => 'Present',
        AttendanceStatus.absent => 'Absent',
        AttendanceStatus.onLeave => 'On leave',
      };

  String get code => switch (this) {
        AttendanceStatus.present => 'P',
        AttendanceStatus.absent => 'A',
        AttendanceStatus.onLeave => 'L',
      };
}

/// Counts of attendance marks over a period.
class AttendanceTotals {
  const AttendanceTotals({this.present = 0, this.absent = 0, this.onLeave = 0});

  final int present;
  final int absent;
  final int onLeave;

  int get marked => present + absent + onLeave;

  /// Share of marked days that were present, 0 to 100.
  double get percent => marked == 0 ? 0 : present * 100 / marked;

  AttendanceTotals operator +(AttendanceTotals other) => AttendanceTotals(
        present: present + other.present,
        absent: absent + other.absent,
        onLeave: onLeave + other.onLeave,
      );
}

/// College-wide settings a Super Admin can change.
class GlobalSettings {
  GlobalSettings({
    this.lateEntryMonthlyLimit = 5,
    this.curfewHour = 22,
    this.curfewMinute = 0,
    this.graceMinutes = 10,
    this.pushNotifications = true,
    this.maintenanceMode = false,
  });

  int lateEntryMonthlyLimit;
  int curfewHour;
  int curfewMinute;
  int graceMinutes;
  bool pushNotifications;
  bool maintenanceMode;

  String get curfewLabel {
    final hour12 = curfewHour % 12 == 0 ? 12 : curfewHour % 12;
    final minute = curfewMinute.toString().padLeft(2, '0');
    return '$hour12:$minute ${curfewHour < 12 ? 'AM' : 'PM'}';
  }
}

class ImportIssue {
  const ImportIssue({required this.row, required this.message});

  /// Line number in the file (the header is line 1).
  final int row;
  final String message;
}

/// Outcome of a bulk import or a batch save.
class ImportReport {
  ImportReport({this.imported = 0, List<ImportIssue>? issues})
      : issues = issues ?? <ImportIssue>[];

  int imported;
  final List<ImportIssue> issues;

  int get failed => issues.length;
}
