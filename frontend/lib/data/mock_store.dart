import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../models/models.dart';
import '../services/api_client.dart';
import '../utils/validators.dart';
import 'csv_import.dart';

part 'api_store.dart';

const _sharedAmenities = [
  Amenity('Free Wi-Fi', Icons.wifi),
  Amenity('Study Hall', Icons.menu_book),
  Amenity('Laundry', Icons.local_laundry_service),
  Amenity('Gym Access', Icons.fitness_center),
];

/// Sunrise Hostel: the default hostel in the demo.
const kHostel = Hostel(
  name: 'Sunrise Hostel',
  block: 'Block A',
  warden: 'Mr. Suresh Kumar',
  description: 'Sunrise Hostel is a secure, well-ventilated residence on the north campus. '
      'Gate access is controlled 24x7, every floor has Wi-Fi, and the mess serves '
      'three meals a day. Quiet hours run from 10 PM to 6 AM.',
  rating: 4.6,
  floors: 4,
  beds: 2,
  amenities: _sharedAmenities,
);

const kLotus = Hostel(
  name: 'Lotus Hostel',
  block: 'Block B',
  warden: 'Mrs. Anita Desai',
  description: 'Lotus Hostel is a quiet, green residence beside the library. Every room '
      'has a study desk, and the reading room stays open until 11 PM.',
  rating: 4.3,
  floors: 3,
  beds: 3,
  amenities: _sharedAmenities,
);

const kPine = Hostel(
  name: 'Pine Hostel',
  block: 'Block C',
  warden: 'Mr. Iqbal Khan',
  description: 'Pine Hostel is the newest block, with an in-house gym and a 24x7 canteen. '
      'Visitors are received in the lobby between 9 AM and 8 PM.',
  rating: 4.7,
  floors: 5,
  beds: 2,
  amenities: _sharedAmenities,
);

/// The hostels the demo starts with.
const kHostels = [kHostel, kLotus, kPine];

/// What a warden can ask to see from another hostel.
enum DataScope { roster, gateLogs, leaves }

extension DataScopeX on DataScope {
  String get label => switch (this) {
        DataScope.roster => 'Student roster',
        DataScope.gateLogs => 'Gate entry & exit logs',
        DataScope.leaves => 'Leave & late-entry requests',
      };

  IconData get icon => switch (this) {
        DataScope.roster => Icons.people_outline,
        DataScope.gateLogs => Icons.history,
        DataScope.leaves => Icons.assignment_outlined,
      };
}

/// A warden asking to read another hostel's data for a number of days.
class DataRequest {
  DataRequest({
    required this.id,
    required this.requester,
    required this.targetHostel,
    required this.scope,
    required this.days,
    required this.reason,
    required this.createdAt,
  });

  final String id;
  final AppUser requester;
  final String targetHostel;
  final DataScope scope;
  final int days;
  final String reason;
  final DateTime createdAt;
  RequestStatus status = RequestStatus.pending;

  /// Set when the request is approved: approval time plus [days].
  DateTime? expiresAt;

  bool get isActive =>
      status == RequestStatus.approved &&
      expiresAt != null &&
      expiresAt!.isAfter(DateTime.now());
}

/// A warden marked absent for a range of days, with a cover warden for the hostel.
class WardenAbsence {
  const WardenAbsence({
    required this.warden,
    required this.from,
    required this.to,
    required this.cover,
  });

  /// The absent warden.
  final AppUser warden;

  /// First and last day, date only, inclusive.
  final DateTime from;
  final DateTime to;

  /// The warden who looks after the hostel for these days.
  final AppUser cover;

  String get hostel => warden.hostel;
}

class CrossHostelDataBundle {
  const CrossHostelDataBundle({
    required this.request,
    required this.roster,
    required this.gateLogs,
    required this.leaves,
  });

  final DataRequest request;
  final List<AppUser> roster;
  final List<GateScan> gateLogs;
  final List<LeaveRequest> leaves;
}

/// Outcome of an action, with a message the screen can show.
class RequestResult {
  const RequestResult(this.ok, this.message);

  final bool ok;
  final String message;
}

/// What a Faculty / Student Affairs account can do by default.
const _adminDefaults = {
  AppPermission.approveRegistrations,
  AppPermission.uploadStudents,
  AppPermission.approveLateEntries,
  AppPermission.viewReports,
};

int _clampInt(int value, int low, int high) =>
    value < low ? low : (value > high ? high : value);

/// In-memory demo store. Each method is where a Spring Boot API call goes once
/// the backend exists; the screens only talk to this class.
///
/// Pass [clock] in tests to make time-based rules repeatable.
class MockStore extends ChangeNotifier {
  MockStore({DateTime Function()? clock}) : _clock = clock ?? DateTime.now {
    _seed();
  }

  final DateTime Function() _clock;
  final List<AppUser> _users = [];
  final List<Hostel> _hostels = [...kHostels];
  final List<LeaveRequest> _requests = [];
  final List<GateScan> _scans = []; // newest first
  final List<AuditLog> _logs = []; // newest first
  final List<DataRequest> _dataRequests = []; // newest first
  final List<WardenAbsence> _absences = [];
  final List<Registration> _registrations = [];
  final List<AppNotice> _notices = []; // newest first
  final Map<String, AttendanceStatus> _attendance = {};
  final GlobalSettings _settings = GlobalSettings();
  int _jwtKeyVersion = 3;
  int _idCounter = 100;
  AppUser? _currentUser;

  DateTime get _nowTime => _clock();

  AppUser? get currentUser => _currentUser;

  /// The hostel of the signed-in user (Sunrise when nobody is signed in).
  Hostel get hostel => hostelNamed(_currentUser?.hostel ?? kHostel.name);

  List<Hostel> get hostels => List.unmodifiable(_hostels);
  List<AppUser> get users => List.unmodifiable(_users);
  List<AppUser> get students =>
      _users.where((u) => u.role == UserRole.student).toList();
  List<AppUser> get wardens =>
      _users.where((u) => u.role == UserRole.warden).toList();
  List<AppUser> get coordinators =>
      _users.where((u) => u.role == UserRole.coordinator).toList();
  List<LeaveRequest> get requests => List.unmodifiable(_requests);
  List<GateScan> get scans => List.unmodifiable(_scans);
  List<AuditLog> get logs => List.unmodifiable(_logs);
  List<DataRequest> get dataRequests => List.unmodifiable(_dataRequests);
  List<WardenAbsence> get absences => List.unmodifiable(_absences);
  List<Registration> get registrations => List.unmodifiable(_registrations);
  List<AppNotice> get notices => List.unmodifiable(_notices);
  GlobalSettings get settings => _settings;
  int get jwtKeyVersion => _jwtKeyVersion;

  int get outsideCount => students.where(isOutside).length;
  int get insideCount => students.length - outsideCount;

  // ------------------------------------------------------------ helpers

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  DateTime get _today => _day(_nowTime);

  static String _dayKey(DateTime d) => '${d.year}-${d.month}-${d.day}';

  static bool _onOrBetween(DateTime day, DateTime from, DateTime to) {
    final d = _day(day);
    return !d.isBefore(_day(from)) && !d.isAfter(_day(to));
  }

  static bool _overlaps(
    DateTime aFrom,
    DateTime aTo,
    DateTime bFrom,
    DateTime bTo,
  ) =>
      !_day(aFrom).isAfter(_day(bTo)) && !_day(bFrom).isAfter(_day(aTo));

  AppUser _latest(AppUser user) {
    for (final u in _users) {
      if (u.id == user.id) return u;
    }
    return user;
  }

  void _log(String actor, String action) {
    _logs.insert(0, AuditLog(at: _nowTime, actor: actor, action: action));
  }

  void _notify(String recipientKey, String title, String body, NoticeKind kind) {
    _notices.insert(
      0,
      AppNotice(
        id: 'N${_idCounter++}',
        recipientKey: recipientKey,
        title: title,
        body: body,
        kind: kind,
        at: _nowTime,
      ),
    );
  }

  // ------------------------------------------------------------ sign in

  AppUser demoAccount(UserRole role) =>
      _users.firstWhere((u) => u.role == role);

  void signIn(AppUser user) {
    _currentUser = user;
    notifyListeners();
  }

  void signOut() {
    _currentUser = null;
    notifyListeners();
  }

  /// Permissions: Super Admin has all of them; Faculty have the defaults plus
  /// any granted to them; everyone else only what is granted.
  bool hasPermission(AppUser user, AppPermission perm) {
    final u = _latest(user);
    if (!u.active) return false;
    if (u.role == UserRole.superAdmin) return true;
    if (u.permissions.contains(perm)) return true;
    return u.role == UserRole.admin && _adminDefaults.contains(perm);
  }

  // ------------------------------------------------------------ hostels

  Hostel hostelNamed(String name) {
    for (final h in _hostels) {
      if (h.name == name) return h;
    }
    return _hostels.first;
  }

  void addHostel({
    required String name,
    required String block,
    required String warden,
    required AppUser actor,
  }) {
    final trimmed = name.trim();
    if (!hasPermission(actor, AppPermission.manageHostels)) return;
    if (trimmed.isEmpty || _hostels.any((h) => h.name == trimmed)) return;
    _hostels.add(
      Hostel(
        name: trimmed,
        block: block.trim(),
        warden: warden.trim(),
        description: 'Newly added hostel. Its description can be edited in hostel settings.',
        rating: 0,
        floors: 1,
        beds: 2,
        amenities: _sharedAmenities,
      ),
    );
    _log(_latest(actor).name, 'Added hostel $trimmed');
    notifyListeners();
  }

  AppUser? wardenOf(String hostelName) {
    for (final w in wardens) {
      if (w.hostel == hostelName) return w;
    }
    return null;
  }

  AppUser? coordinatorOf(String hostelName) {
    for (final c in coordinators) {
      if (c.hostel == hostelName && c.active) return c;
    }
    return null;
  }

  List<AppUser> studentsOf(String hostelName) =>
      students.where((s) => s.hostel == hostelName).toList();

  /// Room numbers in a hostel, sorted.
  List<String> roomsOf(String hostelName) {
    final rooms = studentsOf(hostelName)
        .map((s) => s.room)
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    return rooms;
  }

  List<AppUser> studentsInRoom(String hostelName, String room) =>
      studentsOf(hostelName).where((s) => s.room == room).toList();

  List<GateScan> scansFor(String hostelName) =>
      _scans.where((s) => s.student.hostel == hostelName).toList();

  int insideCountFor(String hostelName) =>
      studentsOf(hostelName).where((s) => !isOutside(s)).length;

  int outsideCountFor(String hostelName) =>
      studentsOf(hostelName).where(isOutside).length;

  int studentCountFor(String hostelName) => studentsOf(hostelName).length;

  List<LeaveRequest> pendingForHostel(String hostelName) => _requests
      .where((r) => r.status == RequestStatus.pending && r.student.hostel == hostelName)
      .toList();

  int pendingRequestsFor(String hostelName) => pendingForHostel(hostelName).length;

  List<LeaveRequest> requestsForHostel(String hostelName, {RequestStatus? status}) =>
      _requests
          .where((r) =>
              r.student.hostel == hostelName && (status == null || r.status == status))
          .toList();

  // ------------------------------------------------------------ search

  /// Finds students by name, registration number or room. Empty query returns everyone in scope.
  List<AppUser> searchStudents(String query, {String? hostel}) {
    final q = query.trim().toLowerCase();
    return students.where((s) {
      if (hostel != null && s.hostel != hostel) return false;
      if (q.isEmpty) return true;
      return s.name.toLowerCase().contains(q) ||
          s.code.toLowerCase().contains(q) ||
          s.room.toLowerCase().contains(q);
    }).toList();
  }

  // ------------------------------------------------------------ users

  /// Only a Super Admin can change roles, permissions or account status.
  void assignRole(AppUser target, UserRole role, AppUser actor) {
    if (_latest(actor).role != UserRole.superAdmin) return;
    final i = _users.indexWhere((u) => u.id == target.id);
    if (i == -1) return;
    _users[i] = _users[i].withRole(role);
    _log(_latest(actor).name, 'Assigned ${role.shortLabel} role to ${target.name}');
    notifyListeners();
  }

  void setPermission(AppUser target, AppPermission perm, bool granted, AppUser actor) {
    if (_latest(actor).role != UserRole.superAdmin) return;
    final i = _users.indexWhere((u) => u.id == target.id);
    if (i == -1) return;
    final current = _users[i];
    final perms = {...current.permissions};
    if (granted) {
      perms.add(perm);
    } else {
      perms.remove(perm);
    }
    _users[i] = current.copyWith(permissions: perms);
    _log(_latest(actor).name,
        '${granted ? 'Granted' : 'Removed'} "${perm.label}" for ${current.name}');
    notifyListeners();
  }

  void setActive(AppUser target, bool active, AppUser actor) {
    if (_latest(actor).role != UserRole.superAdmin) return;
    final i = _users.indexWhere((u) => u.id == target.id);
    if (i == -1) return;
    _users[i] = _users[i].copyWith(active: active);
    _log(_latest(actor).name, '${active ? 'Activated' : 'Deactivated'} ${target.name}');
    notifyListeners();
  }

  void rotateJwtKey(AppUser actor) {
    if (_latest(actor).role != UserRole.superAdmin) return;
    _jwtKeyVersion++;
    _log(_latest(actor).name, 'Rotated JWT signing key to v$_jwtKeyVersion');
    notifyListeners();
  }

  // ------------------------------------------------------------ requests

  List<LeaveRequest> requestsFor(AppUser student) =>
      _requests.where((r) => r.student.id == student.id).toList();

  /// Late entries this student has used in the calendar month of [on]. Rejected ones do not count.
  int lateEntriesUsedThisMonth(AppUser student, {DateTime? on}) {
    final ref = on ?? _nowTime;
    return _requests
        .where((r) =>
            r.student.id == student.id &&
            r.type == RequestType.lateEntry &&
            r.status != RequestStatus.rejected &&
            r.from.year == ref.year &&
            r.from.month == ref.month)
        .length;
  }

  int lateEntriesRemaining(AppUser student, {DateTime? on}) {
    final left = _settings.lateEntryMonthlyLimit - lateEntriesUsedThisMonth(student, on: on);
    return left < 0 ? 0 : left;
  }

  /// Students submit requests here. Rules: a written reason of at least 8
  /// characters; no past start dates; late entries need an arrival time and
  /// must stay within the monthly limit.
  RequestResult submitRequest({
    required AppUser student,
    required RequestType type,
    required DateTime from,
    required DateTime to,
    required String reason,
    String arrivalTime = '',
  }) {
    final note = reason.trim();
    if (note.length < 8) {
      return const RequestResult(false, 'Please write the reason (at least 8 characters)');
    }
    if (_day(from).isBefore(_today)) {
      return const RequestResult(false, 'The start date cannot be in the past');
    }
    if (_day(to).isBefore(_day(from))) {
      return const RequestResult(false, 'The end date cannot be before the start date');
    }
    if (type == RequestType.lateEntry) {
      if (arrivalTime.trim().isEmpty) {
        return const RequestResult(false, 'Choose your expected arrival time');
      }
      final limit = _settings.lateEntryMonthlyLimit;
      if (lateEntriesUsedThisMonth(student, on: from) >= limit) {
        return RequestResult(false, 'You have used all $limit late entries for this month');
      }
    }

    final current = _latest(student);
    _requests.insert(
      0,
      LeaveRequest(
        id: 'R${_idCounter++}',
        student: current,
        type: type,
        from: _day(from),
        to: _day(to),
        reason: note,
        arrivalTime: arrivalTime.trim(),
        createdAt: _nowTime,
      ),
    );
    _log(current.name, 'Submitted ${type.label.toLowerCase()} request');

    if (type == RequestType.lateEntry) {
      _notify(
        'approvers',
        'Late entry request',
        '${current.name} (${current.code}, room ${current.room}) expects to return at ${arrivalTime.trim()}.',
        NoticeKind.info,
      );
    } else {
      final coordinator = coordinatorOf(current.hostel);
      if (coordinator != null) {
        _notify(coordinator.id, '${type.label} request', '${current.name} asked: $note', NoticeKind.info);
      }
    }
    notifyListeners();
    return const RequestResult(true, 'Request submitted');
  }

  /// Late entries go to Faculty / Student Affairs (with approveLateEntries).
  /// Permission, leave and outing requests go to the coordinator of the student's hostel.
  bool canDecide(AppUser actor, LeaveRequest request) {
    if (request.status != RequestStatus.pending) return false;
    final who = _latest(actor);
    if (request.type == RequestType.lateEntry) {
      return who.role == UserRole.admin && hasPermission(who, AppPermission.approveLateEntries);
    }
    return who.role == UserRole.coordinator && who.hostel == request.student.hostel && who.active;
  }

  bool decide(LeaveRequest request, RequestStatus status, AppUser actor, {String note = ''}) {
    if (status == RequestStatus.pending || !canDecide(actor, request)) return false;
    final who = _latest(actor);
    request.status = status;
    request.decidedBy = who.name;
    request.decisionNote = note.trim();

    final approved = status == RequestStatus.approved;
    final suffix = note.trim().isEmpty ? '' : ' Note: ${note.trim()}';
    final typeText = request.type.label.toLowerCase();
    _log(who.name, '${approved ? 'Approved' : 'Rejected'} $typeText for ${request.student.name}');
    _notify(
      request.student.id,
      '${request.type.label} ${approved ? 'approved' : 'rejected'}',
      'Your $typeText request was ${approved ? 'approved' : 'rejected'}.$suffix',
      approved ? NoticeKind.approval : NoticeKind.rejection,
    );

    if (approved && request.type == RequestType.lateEntry) {
      final hostel = request.student.hostel;
      final body =
          '${request.student.name} (${request.student.code}, room ${request.student.room}) is expected back at ${request.arrivalTime}.';
      _notify('office:$hostel', 'Late entry approved', body, NoticeKind.alert);
      final warden = wardenOf(hostel);
      if (warden != null) {
        _notify(warden.id, 'Late entry approved', body, NoticeKind.alert);
      }
      final cover = _coverFor(hostel);
      if (cover != null && cover.id != warden?.id) {
        _notify(cover.id, 'Late entry approved', body, NoticeKind.alert);
      }
      _notify('guards:$hostel', 'Expected late entry', body, NoticeKind.info);
    }
    notifyListeners();
    return true;
  }

  /// Approved late entries that start today, for the guard's expected list.
  List<LeaveRequest> expectedLateEntriesToday(String hostelName) => _requests
      .where((r) =>
          r.type == RequestType.lateEntry &&
          r.status == RequestStatus.approved &&
          r.student.hostel == hostelName &&
          _day(r.from) == _today)
      .toList();

  bool hasArrivedToday(AppUser student) => _scans.any((s) =>
      s.student.id == student.id && s.entering && s.allowed && _day(s.at) == _today);

  // ------------------------------------------------------------ gate

  /// Latest allowed scan decides whether the student is outside.
  bool isOutside(AppUser student) {
    for (final scan in _scans) {
      if (scan.student.id == student.id && scan.allowed) {
        return !scan.entering;
      }
    }
    return false;
  }

  GateScan? _lastScanOf(AppUser student) {
    for (final scan in _scans) {
      if (scan.student.id == student.id) return scan;
    }
    return null;
  }

  /// Looks up a student by the value in their gate barcode. Null when unknown.
  GateScan? scanBarcode(String code, {required bool entering, String guard = 'Gate'}) {
    for (final s in _users) {
      if (s.role == UserRole.student && s.code == code) {
        return _recordScan(s, entering: entering, guard: guard);
      }
    }
    return null;
  }

  /// A guard records entry or exit for a student found through search.
  GateScan scanStudent(AppUser student, {required bool entering, String guard = 'Gate'}) =>
      _recordScan(_latest(student), entering: entering, guard: guard);

  /// Demo helper: scans a student whose state matches the direction.
  GateScan simulateScan({required bool entering, String guard = 'Gate'}) {
    final all = students;
    final matching = all.where((s) => isOutside(s) == entering).toList();
    final pool = matching.isEmpty ? all : matching;
    return _recordScan(pool[_scans.length % pool.length], entering: entering, guard: guard);
  }

  /// Rules, in order: duplicate within 2 minutes; already inside/outside;
  /// exit needs an approved pass today; entry after curfew needs an approved late entry.
  GateScan _recordScan(AppUser student, {required bool entering, required String guard}) {
    final now = _nowTime;
    final outside = isOutside(student);
    final last = _lastScanOf(student);

    String? reason;
    if (last != null && now.difference(last.at).inMinutes < 2) {
      reason = 'Duplicate scan ignored';
    } else if (entering && !outside) {
      reason = 'Already inside the hostel';
    } else if (!entering && outside) {
      reason = 'Already outside the hostel';
    } else if (!entering && !_hasApprovedPassToday(student)) {
      reason = 'No approved outing pass for today';
    } else if (entering && _isAfterCurfew(now) && !_hasApprovedLateToday(student)) {
      reason = 'After curfew and no approved late entry today';
    }

    final allowed = reason == null;
    final scan = GateScan(
      student: student,
      entering: entering,
      at: now,
      allowed: allowed,
      reason: reason,
      guard: guard,
    );
    _scans.insert(0, scan);
    _log(guard,
        '${entering ? 'Entry' : 'Exit'} ${allowed ? 'allowed' : 'blocked ($reason)'}: ${student.name}');
    notifyListeners();
    return scan;
  }

  bool _isAfterCurfew(DateTime now) {
    final cutoff = DateTime(now.year, now.month, now.day, _settings.curfewHour, _settings.curfewMinute)
        .add(Duration(minutes: _settings.graceMinutes));
    return now.isAfter(cutoff);
  }

  bool _hasApprovedPassToday(AppUser student) {
    final start = _today;
    final end = start.add(const Duration(days: 1));
    return _requests.any((r) =>
        r.student.id == student.id &&
        r.type != RequestType.lateEntry &&
        r.status == RequestStatus.approved &&
        r.from.isBefore(end) &&
        !r.to.isBefore(start));
  }

  bool _hasApprovedLateToday(AppUser student) => _requests.any((r) =>
      r.student.id == student.id &&
      r.type == RequestType.lateEntry &&
      r.status == RequestStatus.approved &&
      _day(r.from) == _today);

  // ------------------------------------------------------------ attendance

  String _attendanceKey(String studentId, DateTime day) => '$studentId|${_dayKey(day)}';

  /// Marks already saved for a hostel on a day, keyed by student id.
  Map<String, AttendanceStatus> attendanceFor(String hostelName, DateTime day) {
    final result = <String, AttendanceStatus>{};
    for (final s in studentsOf(hostelName)) {
      final mark = _attendance[_attendanceKey(s.id, day)];
      if (mark != null) result[s.id] = mark;
    }
    return result;
  }

  /// Saves marks for a hostel's day. Only a warden who manages the hostel may save.
  int saveAttendance({
    required String hostelName,
    required DateTime day,
    required Map<String, AttendanceStatus> marks,
    required AppUser actor,
  }) {
    if (!canManageHostel(actor, hostelName, on: day)) return 0;
    for (final entry in marks.entries) {
      _attendance[_attendanceKey(entry.key, day)] = entry.value;
    }
    _log(_latest(actor).name,
        'Saved ${marks.length} attendance mark(s) for $hostelName on ${_dayKey(day)}');
    notifyListeners();
    return marks.length;
  }

  /// Imports attendance rows. Registration numbers that are not in the hostel are reported.
  ImportReport importAttendance({
    required String hostelName,
    required DateTime day,
    required List<AttendanceImportRow> rows,
    required AppUser actor,
  }) {
    final report = ImportReport();
    final byCode = {for (final s in studentsOf(hostelName)) s.code: s};
    final marks = <String, AttendanceStatus>{};
    for (final row in rows) {
      final student = byCode[row.code];
      if (student == null) {
        report.issues.add(ImportIssue(row: row.row, message: '${row.code} is not a student of $hostelName'));
        continue;
      }
      marks[student.id] = row.status;
    }
    report.imported = saveAttendance(hostelName: hostelName, day: day, marks: marks, actor: actor);
    return report;
  }

  AttendanceTotals studentAttendance(AppUser student, DateTime from, DateTime to) {
    var totals = const AttendanceTotals();
    var day = _day(from);
    final end = _day(to);
    while (!day.isAfter(end)) {
      final mark = _attendance[_attendanceKey(student.id, day)];
      totals = totals +
          switch (mark) {
            null => const AttendanceTotals(),
            AttendanceStatus.present => const AttendanceTotals(present: 1),
            AttendanceStatus.absent => const AttendanceTotals(absent: 1),
            AttendanceStatus.onLeave => const AttendanceTotals(onLeave: 1),
          };
      day = day.add(const Duration(days: 1));
    }
    return totals;
  }

  AttendanceTotals totalsFor(Iterable<AppUser> people, DateTime from, DateTime to) {
    var sum = const AttendanceTotals();
    for (final person in people) {
      sum = sum + studentAttendance(person, from, to);
    }
    return sum;
  }

  // ------------------------------------------------------------ registrations

  RequestResult submitRegistration({
    required UserRole role,
    required String name,
    required String code,
    required String hostel,
    required String room,
    required String branch,
    required String yearSem,
    required String contact,
    required String clubName,
  }) {
    final cleanName = name.trim();
    final cleanCode = code.trim().toUpperCase();
    final isStudent = role == UserRole.student;
    if (cleanName.length < 3) return const RequestResult(false, 'Enter your full name');
    if (cleanCode.isEmpty) {
      return RequestResult(false, isStudent ? 'Enter your registration number' : 'Enter your staff ID');
    }
    if (!_hostels.any((h) => h.name == hostel)) return const RequestResult(false, 'Choose your hostel');
    if (isStudent && room.trim().isEmpty) return const RequestResult(false, 'Enter your room number');
    if (role == UserRole.coordinator && clubName.trim().isEmpty) {
      return const RequestResult(false, 'Enter your club or organization name');
    }
    if (!isValidContact(contact)) {
      return const RequestResult(false, 'Enter a valid email or phone number');
    }
    if (_users.any((u) => u.code == cleanCode) ||
        _registrations.any((r) => r.code == cleanCode && r.status == RequestStatus.pending)) {
      return const RequestResult(false, 'This registration number is already registered or pending');
    }

    _registrations.insert(
      0,
      Registration(
        id: 'G${_idCounter++}',
        role: role,
        name: cleanName,
        code: cleanCode,
        hostel: hostel,
        room: room.trim(),
        branch: branch.trim(),
        yearSem: yearSem.trim(),
        contact: contact.trim(),
        clubName: clubName.trim(),
        submittedAt: _nowTime,
      ),
    );
    _notify(
      'approvers',
      'New ${role.shortLabel.toLowerCase()} registration',
      '$cleanName ($cleanCode) asked to join $hostel.',
      NoticeKind.info,
    );
    _log(cleanName, 'Submitted ${role.shortLabel.toLowerCase()} registration');
    notifyListeners();
    return const RequestResult(true, 'Registration submitted. A Super Admin or Faculty will approve it.');
  }

  bool decideRegistration(Registration reg, bool approve, AppUser actor) {
    if (reg.status != RequestStatus.pending) return false;
    if (!hasPermission(actor, AppPermission.approveRegistrations)) return false;
    final who = _latest(actor);
    reg.decidedBy = who.name;
    if (!approve) {
      reg.status = RequestStatus.rejected;
      _log(who.name, 'Rejected registration of ${reg.name}');
      notifyListeners();
      return true;
    }
    reg.status = RequestStatus.approved;
    _users.add(
      AppUser(
        id: 'u${_idCounter++}',
        name: reg.name,
        code: reg.code,
        role: reg.role,
        hostel: reg.hostel,
        room: reg.room,
        block: hostelNamed(reg.hostel).block,
        branch: reg.branch,
        yearSem: reg.yearSem,
        contact: reg.contact,
        clubName: reg.clubName,
      ),
    );
    _log(who.name, 'Approved registration of ${reg.name} as ${reg.role.shortLabel}');
    notifyListeners();
    return true;
  }

  // ------------------------------------------------------------ notifications

  bool _visibleTo(AppNotice n, AppUser user) {
    if (n.recipientKey == user.id) return true;
    if (n.recipientKey == 'approvers') {
      return user.role == UserRole.superAdmin || user.role == UserRole.admin;
    }
    if (n.recipientKey.startsWith('office:')) {
      if (user.role == UserRole.superAdmin) return true;
      return user.role == UserRole.admin && n.recipientKey == 'office:${user.hostel}';
    }
    if (n.recipientKey.startsWith('guards:')) {
      return user.role == UserRole.guard && n.recipientKey == 'guards:${user.hostel}';
    }
    return false;
  }

  List<AppNotice> noticesFor(AppUser user) =>
      _notices.where((n) => _visibleTo(n, user)).toList();

  int unreadCountFor(AppUser user) =>
      _notices.where((n) => !n.read && _visibleTo(n, user)).length;

  void markAllRead(AppUser user) {
    for (final n in _notices) {
      if (_visibleTo(n, user)) n.read = true;
    }
    notifyListeners();
  }

  void markRead(AppNotice notice) {
    notice.read = true;
    notifyListeners();
  }

  // ------------------------------------------------------------ settings

  void updateSettings({
    required AppUser actor,
    int? lateLimit,
    int? curfewHour,
    int? curfewMinute,
    int? graceMinutes,
    bool? pushNotifications,
    bool? maintenanceMode,
  }) {
    if (!hasPermission(actor, AppPermission.manageSettings)) return;
    if (lateLimit != null) _settings.lateEntryMonthlyLimit = _clampInt(lateLimit, 1, 10);
    if (curfewHour != null) _settings.curfewHour = _clampInt(curfewHour, 0, 23);
    if (curfewMinute != null) _settings.curfewMinute = _clampInt(curfewMinute, 0, 59);
    if (graceMinutes != null) _settings.graceMinutes = _clampInt(graceMinutes, 0, 60);
    if (pushNotifications != null) _settings.pushNotifications = pushNotifications;
    if (maintenanceMode != null) _settings.maintenanceMode = maintenanceMode;
    _log(_latest(actor).name,
        'Updated settings: late-entry limit ${_settings.lateEntryMonthlyLimit}, curfew ${_settings.curfewLabel}');
    notifyListeners();
  }

  // ------------------------------------------------------------ warden cover and data access

  WardenAbsence? activeAbsenceOf(AppUser warden, {DateTime? on}) {
    final day = on ?? _nowTime;
    for (final a in _absences) {
      if (a.warden.id == warden.id && _onOrBetween(day, a.from, a.to)) return a;
    }
    return null;
  }

  bool isAbsentOn(AppUser warden, {DateTime? on}) => activeAbsenceOf(warden, on: on) != null;

  AppUser? _coverFor(String hostelName) {
    for (final a in _absences) {
      if (a.hostel == hostelName && _onOrBetween(_nowTime, a.from, a.to)) return a.cover;
    }
    return null;
  }

  /// Hostels this warden manages on [on]: their own (unless absent), plus any they cover.
  List<String> managedHostels(AppUser warden, {DateTime? on}) {
    final day = on ?? _nowTime;
    final managed = <String>[];
    if (!isAbsentOn(warden, on: day)) managed.add(warden.hostel);
    for (final a in _absences) {
      if (a.cover.id == warden.id &&
          _onOrBetween(day, a.from, a.to) &&
          !managed.contains(a.hostel)) {
        managed.add(a.hostel);
      }
    }
    return managed;
  }

  bool canManageHostel(AppUser warden, String hostelName, {DateTime? on}) =>
      managedHostels(_latest(warden), on: on).contains(hostelName);

  /// Whether a warden may read a hostel's data now: they manage it, or an approved,
  /// unexpired request gives them access.
  bool hasDataAccess(AppUser warden, String hostelName) {
    if (canManageHostel(warden, hostelName)) return true;
    return _dataRequests.any((r) =>
        r.requester.id == warden.id && r.targetHostel == hostelName && r.isActive);
  }

  /// Picks cover wardens for an absence, best first:
  /// 1. Not absent in the window, and not already covering another hostel then.
  /// 2. Nearest block first (Block B is closer to Block A than Block C is).
  /// 3. Least busy hostel first (fewest pending requests).
  List<AppUser> suggestCovers(AppUser absent, DateTime from, DateTime to) {
    final candidates = wardens.where((w) {
      if (w.id == absent.id) return false;
      final absentInWindow = _absences.any(
        (a) => a.warden.id == w.id && _overlaps(a.from, a.to, from, to),
      );
      final coveringInWindow = _absences.any(
        (a) => a.cover.id == w.id && _overlaps(a.from, a.to, from, to),
      );
      return !absentInWindow && !coveringInWindow;
    }).toList();

    final home = _blockIndex(hostelNamed(absent.hostel).block);
    candidates.sort((x, y) {
      final distanceX = (_blockIndex(hostelNamed(x.hostel).block) - home).abs();
      final distanceY = (_blockIndex(hostelNamed(y.hostel).block) - home).abs();
      final byBlock = distanceX.compareTo(distanceY);
      if (byBlock != 0) return byBlock;
      final byLoad = pendingRequestsFor(x.hostel).compareTo(pendingRequestsFor(y.hostel));
      if (byLoad != 0) return byLoad;
      return x.name.compareTo(y.name);
    });
    return candidates;
  }

  /// "Block A" -> 0, "Block B" -> 1, and so on.
  int _blockIndex(String block) => block.codeUnitAt(block.length - 1) - 'A'.codeUnitAt(0);

  void markAbsent({
    required AppUser warden,
    required DateTime from,
    required DateTime to,
    required AppUser cover,
    required AppUser actor,
  }) {
    if (cover.id == warden.id) return;
    _absences.insert(
      0,
      WardenAbsence(warden: warden, from: _day(from), to: _day(to), cover: cover),
    );
    _log(_latest(actor).name, '${warden.name} is absent; ${cover.name} covers ${warden.hostel}');
    notifyListeners();
  }

  void submitDataRequest({
    required AppUser requester,
    required String targetHostel,
    required DataScope scope,
    required int days,
    required String reason,
  }) {
    _dataRequests.insert(
      0,
      DataRequest(
        id: 'D${_idCounter++}',
        requester: requester,
        targetHostel: targetHostel,
        scope: scope,
        days: days,
        reason: reason,
        createdAt: _nowTime,
      ),
    );
    _log(requester.name,
        'Requested ${scope.label.toLowerCase()} from $targetHostel for $days day(s)');
    notifyListeners();
  }

  /// Approves or rejects a data request. Only a warden who manages the target hostel today
  /// can decide it. Returns false when they cannot.
  bool decideDataRequest(DataRequest request, RequestStatus status, AppUser actor) {
    if (!canManageHostel(actor, request.targetHostel)) return false;
    request.status = status;
    if (status == RequestStatus.approved) {
      request.expiresAt = DateTime.now().add(Duration(days: request.days));
    }
    final verb = status == RequestStatus.approved ? 'Approved' : 'Rejected';
    _log(_latest(actor).name,
        '$verb ${request.scope.label.toLowerCase()} request from ${request.requester.name} for ${request.targetHostel}');
    notifyListeners();
    return true;
  }

  // ------------------------------------------------------------ bulk student upload

  /// Imports validated student rows in batches, yielding between batches so the
  /// screen stays responsive. [onProgress] receives a value from 0 to 1.
  Future<ImportReport> importStudentsInBatches(
    List<StudentImportRow> rows, {
    required AppUser actor,
    int batchSize = 500,
    void Function(double progress)? onProgress,
  }) async {
    final report = ImportReport();
    if (!hasPermission(actor, AppPermission.uploadStudents)) {
      report.issues.add(const ImportIssue(row: 0, message: 'You do not have permission to upload students'));
      return report;
    }

    final seen = {for (final u in _users) u.code};
    final total = rows.length;
    for (var start = 0; start < total; start += batchSize) {
      final end = start + batchSize < total ? start + batchSize : total;
      for (final row in rows.sublist(start, end)) {
        if (seen.contains(row.code)) {
          report.issues.add(ImportIssue(row: row.row, message: 'Registration ${row.code} already exists'));
          continue;
        }
        seen.add(row.code);
        _users.add(
          AppUser(
            id: 'imp${_idCounter++}',
            name: row.name,
            code: row.code,
            role: UserRole.student,
            hostel: row.hostel,
            room: row.room,
            block: row.block,
            branch: row.branch,
            yearSem: row.yearSem,
            contact: row.contact,
          ),
        );
        report.imported++;
      }
      onProgress?.call(end / total);
      await Future<void>.delayed(Duration.zero);
    }

    _log(_latest(actor).name,
        'Bulk imported ${report.imported} student(s); ${report.failed} failed');
    notifyListeners();
    return report;
  }

  // ------------------------------------------------------------ seed data

  void _seed() {
    final now = _nowTime;
    final today = _today;
    DateTime day(int offset) => today.add(Duration(days: offset));
    final sunrise = kHostel.name;
    final lotus = kLotus.name;
    final pine = kPine.name;

    final aarav = AppUser(id: 's1', name: 'Aarav Sharma', code: '21CS101', role: UserRole.student, hostel: sunrise, room: '204', block: 'Block A', branch: 'CSE', yearSem: '3rd / 6', contact: 'aarav@college.edu');
    final priya = AppUser(id: 's2', name: 'Priya Nair', code: '21EC204', role: UserRole.student, hostel: sunrise, room: '112', block: 'Block A', branch: 'ECE', yearSem: '3rd / 6', contact: 'priya@college.edu');
    final rahul = AppUser(id: 's3', name: 'Rahul Verma', code: '22ME017', role: UserRole.student, hostel: sunrise, room: '118', block: 'Block A', branch: 'ME', yearSem: '2nd / 4', contact: '9876501234');
    final sneha = AppUser(id: 's4', name: 'Sneha Patil', code: '22IT042', role: UserRole.student, hostel: sunrise, room: '204', block: 'Block A', branch: 'IT', yearSem: '2nd / 4', contact: 'sneha@college.edu');
    final ishita = AppUser(id: 's5', name: 'Ishita Joshi', code: '23EE011', role: UserRole.student, hostel: lotus, room: '301', block: 'Block B', branch: 'EE', yearSem: '1st / 2', contact: 'ishita@college.edu');
    final kavya = AppUser(id: 's6', name: 'Kavya Rao', code: '23EE015', role: UserRole.student, hostel: lotus, room: '301', block: 'Block B', branch: 'EE', yearSem: '1st / 2', contact: '9123456780');
    final dev = AppUser(id: 's7', name: 'Dev Malhotra', code: '23ME031', role: UserRole.student, hostel: pine, room: '410', block: 'Block C', branch: 'ME', yearSem: '1st / 2', contact: 'dev@college.edu');

    final firstNames = ['Arjun', 'Diya', 'Kabir', 'Ananya', 'Yash', 'Tara', 'Ira', 'Dhruv'];
    final lastNames = ['Mehta', 'Kapoor', 'Sethi', 'Bansal', 'Rawat'];
    final generated = <AppUser>[];
    for (var i = 0; i < 40; i++) {
      final name = '${firstNames[i % firstNames.length]} ${lastNames[(i ~/ firstNames.length) % lastNames.length]}';
      generated.add(
        AppUser(
          id: 'g$i',
          name: name,
          code: '24CS${(101 + i).toString()}',
          role: UserRole.student,
          hostel: sunrise,
          room: '${100 + (i % 6) * 100 + (i % 8) + 1}',
          block: 'Block A',
          branch: 'CSE',
          yearSem: '1st / 2',
          contact: 'student$i@college.edu',
        ),
      );
    }
    final arjun = generated.first;

    final suresh = AppUser(id: 'w1', name: 'Mr. Suresh Kumar', code: 'WD-07', role: UserRole.warden, hostel: sunrise, contact: 'warden.sunrise@college.edu');
    final anita = AppUser(id: 'w2', name: 'Mrs. Anita Desai', code: 'WD-08', role: UserRole.warden, hostel: lotus, contact: 'warden.lotus@college.edu');
    final iqbal = AppUser(id: 'w3', name: 'Mr. Iqbal Khan', code: 'WD-09', role: UserRole.warden, hostel: pine, contact: 'warden.pine@college.edu');
    final rohan = AppUser(id: 'c1', name: 'Rohan Mehta', code: 'SC-2026-01', role: UserRole.coordinator, hostel: sunrise, clubName: 'Robotics Club', contact: 'rohan@college.edu');
    final kiran = AppUser(id: 'c2', name: 'Kiran Shah', code: 'SC-2026-03', role: UserRole.coordinator, hostel: lotus, clubName: 'Literary Society', contact: 'kiran@college.edu');
    final meera = AppUser(id: 'a1', name: 'Dr. Meera Iyer', code: 'FA-0412', role: UserRole.admin, hostel: sunrise, contact: 'meera.iyer@college.edu');
    final ramesh = AppUser(id: 'g1', name: 'Ramesh Yadav', code: 'GD-03', role: UserRole.guard, hostel: sunrise, contact: 'gate.sunrise@college.edu');
    final vikram = AppUser(id: 'sa1', name: 'Vikram Rao', code: 'SA-001', role: UserRole.superAdmin, hostel: sunrise, contact: 'admin@college.edu');

    _users.addAll([
      aarav,
      priya,
      rahul,
      sneha,
      ishita,
      kavya,
      dev,
      ...generated,
      rohan,
      kiran,
      meera,
      suresh,
      anita,
      iqbal,
      ramesh,
      vikram,
    ]);

    _requests.addAll([
      LeaveRequest(id: 'R1', student: aarav, type: RequestType.permission, from: day(1), to: day(2), reason: 'Family function at home, need permission to leave on Saturday.', createdAt: now),
      LeaveRequest(id: 'R2', student: priya, type: RequestType.lateEntry, from: today, to: today, reason: 'Evening lab session runs until 9:30 PM.', arrivalTime: '9:45 PM', createdAt: now),
      LeaveRequest(id: 'R3', student: rahul, type: RequestType.outing, from: today, to: today, reason: 'City library visit for a project.', status: RequestStatus.approved, createdAt: now),
      LeaveRequest(id: 'R4', student: sneha, type: RequestType.leave, from: day(3), to: day(6), reason: 'Medical checkup in my hometown.', status: RequestStatus.rejected, createdAt: now),
      LeaveRequest(id: 'R5', student: aarav, type: RequestType.lateEntry, from: day(-1), to: day(-1), reason: 'Hackathon finals ran until midnight.', arrivalTime: '11:30 PM', status: RequestStatus.approved, createdAt: now),
      LeaveRequest(id: 'R6', student: priya, type: RequestType.outing, from: day(-1), to: day(-1), reason: 'Bookstore trip for course material.', status: RequestStatus.approved, createdAt: now),
      LeaveRequest(id: 'R7', student: kavya, type: RequestType.outing, from: today, to: today, reason: 'Group study at the city library.', status: RequestStatus.approved, createdAt: now),
      LeaveRequest(id: 'R8', student: dev, type: RequestType.permission, from: day(2), to: day(2), reason: 'Visit to the hospital for a checkup.', createdAt: now),
      LeaveRequest(id: 'LE1', student: aarav, type: RequestType.lateEntry, from: today, to: today, reason: 'Project review meeting with the professor in the evening.', arrivalTime: '10:30 PM', status: RequestStatus.approved, createdAt: now),
      LeaveRequest(id: 'LE2', student: ishita, type: RequestType.lateEntry, from: today, to: today, reason: 'Library event that runs late tonight.', arrivalTime: '11:00 PM', status: RequestStatus.approved, createdAt: now),
      LeaveRequest(id: 'LE3', student: arjun, type: RequestType.lateEntry, from: today, to: today, reason: 'Hospital visit for a family member, returning late.', arrivalTime: '10:15 PM', createdAt: now),
      LeaveRequest(id: 'P1', student: arjun, type: RequestType.permission, from: day(3), to: day(4), reason: "Attending a cousin's wedding in the city, need two days off.", createdAt: now),
    ]);

    _scans.addAll([
      GateScan(student: rahul, entering: false, at: now.subtract(const Duration(minutes: 30)), allowed: true, guard: 'Ramesh Yadav'),
      GateScan(student: ishita, entering: true, at: now.subtract(const Duration(minutes: 20)), allowed: true, guard: 'Savita Pal'),
      GateScan(student: aarav, entering: true, at: now.subtract(const Duration(hours: 1)), allowed: true, guard: 'Ramesh Yadav'),
      GateScan(student: dev, entering: false, at: now.subtract(const Duration(minutes: 50)), allowed: false, reason: 'No approved outing pass for today', guard: 'Ramesh Yadav'),
      GateScan(student: priya, entering: false, at: now.subtract(const Duration(hours: 2)), allowed: false, reason: 'No approved outing pass for today', guard: 'Ramesh Yadav'),
      GateScan(student: sneha, entering: true, at: now.subtract(const Duration(hours: 3)), allowed: true, guard: 'Ramesh Yadav'),
    ]);

    // Attendance for the six days before today, for Sunrise students.
    final sunriseStudents = studentsOf(sunrise);
    for (var i = 0; i < sunriseStudents.length; i++) {
      for (var d = 1; d <= 6; d++) {
        final status = (i + d) % 9 == 0
            ? AttendanceStatus.absent
            : (i + d) % 13 == 0
                ? AttendanceStatus.onLeave
                : AttendanceStatus.present;
        _attendance[_attendanceKey(sunriseStudents[i].id, day(-d))] = status;
      }
    }

    _registrations.addAll([
      Registration(id: 'G1', role: UserRole.student, name: 'Tanvi Bose', code: '24EE002', hostel: lotus, room: '305', branch: 'EE', yearSem: '1st / 2', contact: 'tanvi@college.edu', clubName: '', submittedAt: now.subtract(const Duration(hours: 5))),
      Registration(id: 'G2', role: UserRole.coordinator, name: 'Mohit Arora', code: 'SC-2026-02', hostel: pine, room: '', branch: 'ME', yearSem: '3rd / 6', contact: '9988776655', clubName: 'Debate Club', submittedAt: now.subtract(const Duration(hours: 2))),
    ]);

    _dataRequests.addAll([
      // Approved by Lotus Hostel's warden earlier today: Suresh can read Lotus's roster for 2 days.
      DataRequest(
        id: 'D1',
        requester: suresh,
        targetHostel: lotus,
        scope: DataScope.roster,
        days: 2,
        reason: 'Checking room allotments for the joint inspection.',
        createdAt: now.subtract(const Duration(hours: 4)),
      )
        ..status = RequestStatus.approved
        ..expiresAt = now.add(const Duration(days: 2)),
      // Pending: Iqbal asks Sunrise for its leave and late-entry requests.
      DataRequest(
        id: 'D2',
        requester: iqbal,
        targetHostel: sunrise,
        scope: DataScope.leaves,
        days: 1,
        reason: 'Need to see late-entry approvals for the visitor policy review.',
        createdAt: now.subtract(const Duration(hours: 1)),
      ),
    ]);

    _notices.addAll([
      AppNotice(id: 'N1', recipientKey: 'office:$sunrise', title: 'Late entry approved', body: 'Aarav Sharma (21CS101, room 204) is expected back at 10:30 PM.', kind: NoticeKind.alert, at: now.subtract(const Duration(minutes: 15))),
      AppNotice(id: 'N2', recipientKey: suresh.id, title: 'Late entry approved', body: 'Aarav Sharma (21CS101, room 204) is expected back at 10:30 PM.', kind: NoticeKind.alert, at: now.subtract(const Duration(minutes: 15))),
      AppNotice(id: 'N3', recipientKey: 'guards:$sunrise', title: 'Expected late entry', body: 'Aarav Sharma is expected back at 10:30 PM.', kind: NoticeKind.info, at: now.subtract(const Duration(minutes: 15))),
      AppNotice(id: 'N4', recipientKey: aarav.id, title: 'Late entry approved', body: 'Your late-entry request for tonight was approved. Note: Be back before 11 PM.', kind: NoticeKind.approval, at: now.subtract(const Duration(minutes: 15))),
      AppNotice(id: 'N5', recipientKey: 'approvers', title: 'New student registration', body: 'Tanvi Bose (24EE002) asked to join Lotus Hostel.', kind: NoticeKind.info, at: now.subtract(const Duration(hours: 5))),
      AppNotice(id: 'N6', recipientKey: rohan.id, title: 'Permission request', body: 'Arjun Mehta asked: Attending a cousin\'s wedding in the city, need two days off.', kind: NoticeKind.info, at: now.subtract(const Duration(hours: 1))),
      AppNotice(id: 'N7', recipientKey: priya.id, title: 'Late entry pending', body: 'Your late-entry request for tonight is waiting for approval.', kind: NoticeKind.info, at: now.subtract(const Duration(hours: 1))),
    ]);

    _logs.addAll([
      AuditLog(at: now.subtract(const Duration(minutes: 40)), actor: 'Rohan Mehta', action: 'Approved outing for Rahul Verma'),
      AuditLog(at: now.subtract(const Duration(minutes: 15)), actor: 'Dr. Meera Iyer', action: 'Approved late entry for Aarav Sharma'),
      AuditLog(at: now.subtract(const Duration(hours: 2)), actor: 'Gate', action: 'Exit blocked (No approved outing pass for today): Priya Nair'),
      AuditLog(at: now.subtract(const Duration(hours: 4)), actor: 'Mr. Suresh Kumar', action: 'Requested student roster from Lotus Hostel for 2 day(s)'),
      AuditLog(at: now.subtract(const Duration(hours: 5)), actor: 'Vikram Rao', action: 'Rotated JWT signing key to v3'),
      AuditLog(at: now.subtract(const Duration(days: 1)), actor: 'Dr. Meera Iyer', action: 'Approved late entry for Aarav Sharma'),
    ]);
  }

  // ------------------------------------------------------------ async API contract (overridden by ApiStore)

  bool get isRemoteMode => false;
  bool get isBusy => false;
  String get apiBaseUrl => '';

  Future<void> loadPublicHostels() async {}

  Future<void> refreshSessionData() async {}

  Future<RequestResult> signInAsync({
    required String identifier,
    required String password,
    UserRole? fallbackRole,
  }) async {
    final cleanId = identifier.trim();
    if (cleanId.isNotEmpty) {
      final match = _users.where((u) => u.code.toUpperCase() == cleanId.toUpperCase() || u.contact.toLowerCase() == cleanId.toLowerCase()).toList();
      if (match.isNotEmpty) {
        signIn(match.first);
        return const RequestResult(true, 'Signed in');
      }
      return const RequestResult(false, 'User not found in offline demo');
    }
    if (fallbackRole != null) {
      signIn(demoAccount(fallbackRole));
      return const RequestResult(true, 'Signed in');
    }
    return const RequestResult(false, 'Enter roll no / staff ID and password');
  }

  Future<void> signOutAsync() async => signOut();

  Future<RequestResult> changePasswordAsync({
    required String currentPassword,
    required String newPassword,
  }) async {
    return const RequestResult(true, 'Password updated (offline demo mode)');
  }

  Future<RequestResult> submitRegistrationAsync({
    required UserRole role,
    required String name,
    required String code,
    required String hostel,
    required String room,
    required String branch,
    required String yearSem,
    required String contact,
    required String clubName,
    required String password,
  }) async {
    if (password.length < 6) {
      return const RequestResult(false, 'Password must be at least 6 characters');
    }
    return submitRegistration(
      role: role,
      name: name,
      code: code,
      hostel: hostel,
      room: room,
      branch: branch,
      yearSem: yearSem,
      contact: contact,
      clubName: clubName,
    );
  }

  Future<RequestResult> decideRegistrationAsync(Registration reg, bool approve, AppUser actor) async {
    final ok = decideRegistration(reg, approve, actor);
    return RequestResult(
      ok,
      !ok
          ? 'You cannot decide this registration'
          : approve
              ? '${reg.name} approved'
              : '${reg.name} rejected',
    );
  }

  Future<RequestResult> addHostelAsync({
    required String name,
    required String block,
    required String warden,
    required AppUser actor,
  }) async {
    final before = _hostels.length;
    addHostel(name: name, block: block, warden: warden, actor: actor);
    if (_hostels.length > before) {
      return RequestResult(true, 'Added hostel ${name.trim()}');
    }
    return const RequestResult(false, 'Could not add hostel');
  }

  Future<RequestResult> assignRoleAsync(AppUser target, UserRole role, AppUser actor) async {
    assignRole(target, role, actor);
    return RequestResult(true, 'Assigned ${role.shortLabel} role');
  }

  Future<RequestResult> setPermissionAsync(AppUser target, AppPermission perm, bool granted, AppUser actor) async {
    setPermission(target, perm, granted, actor);
    return const RequestResult(true, 'Updated permission');
  }

  Future<RequestResult> setActiveAsync(AppUser target, bool active, AppUser actor) async {
    setActive(target, active, actor);
    return RequestResult(true, active ? 'Account activated' : 'Account deactivated');
  }

  Future<RequestResult> rotateJwtKeyAsync(AppUser actor) async {
    rotateJwtKey(actor);
    return RequestResult(true, 'Signing key rotated to v$_jwtKeyVersion');
  }

  Future<RequestResult> updateSettingsAsync({
    required AppUser actor,
    int? lateLimit,
    int? curfewHour,
    int? curfewMinute,
    int? graceMinutes,
    bool? pushNotifications,
    bool? maintenanceMode,
  }) async {
    updateSettings(
      actor: actor,
      lateLimit: lateLimit,
      curfewHour: curfewHour,
      curfewMinute: curfewMinute,
      graceMinutes: graceMinutes,
      pushNotifications: pushNotifications,
      maintenanceMode: maintenanceMode,
    );
    return const RequestResult(true, 'Settings saved');
  }

  Future<BarcodePass?> fetchMyBarcodePass(AppUser user) async => BarcodePass(
        registrationNumber: user.code,
        studentName: user.name,
        hostelName: user.hostel,
        roomNumber: user.room,
        qrPayload: user.code,
        issuedAt: _nowTime,
      );

  Future<RequestResult> submitRequestAsync({
    required AppUser student,
    required RequestType type,
    required DateTime from,
    required DateTime to,
    required String reason,
    String arrivalTime = '',
    int? arrivalHour,
    int? arrivalMinute,
    bool emergencyOverride = false,
    String overrideReason = '',
  }) async {
    return submitRequest(
      student: student,
      type: type,
      from: from,
      to: to,
      reason: reason,
      arrivalTime: arrivalTime,
    );
  }

  Future<RequestResult> cancelRequestAsync(LeaveRequest request) async {
    if (request.status != RequestStatus.pending) {
      return const RequestResult(false, 'Only pending requests can be cancelled');
    }
    request.status = RequestStatus.rejected;
    request.decisionNote = 'Cancelled by student';
    notifyListeners();
    return const RequestResult(true, 'Request cancelled');
  }

  Future<RequestResult> decideRequestAsync(
    LeaveRequest request,
    RequestStatus status,
    AppUser actor, {
    String note = '',
    bool emergencyOverride = false,
    String overrideReason = '',
  }) async {
    final ok = decide(request, status, actor, note: note);
    return RequestResult(
      ok,
      !ok
          ? 'You cannot decide this request'
          : status == RequestStatus.approved
              ? 'Approved for ${request.student.name}'
              : 'Rejected. ${request.student.name} has been told.',
    );
  }

  Future<({GateScan? scan, String? error})> scanBarcodeAsync(
    String code, {
    required bool entering,
    String guard = 'Gate',
  }) async {
    final scan = scanBarcode(code, entering: entering, guard: guard);
    return (scan: scan, error: scan == null ? 'Unknown barcode' : null);
  }

  Future<({GateScan? scan, String? error})> scanStudentAsync(
    AppUser student, {
    required bool entering,
    String guard = 'Gate',
    String? correctionReason,
  }) async {
    final scan = scanStudent(student, entering: entering, guard: guard);
    return (scan: scan, error: null);
  }

  Future<({GateScan? scan, String? error})> simulateScanAsync({
    required bool entering,
    String guard = 'Gate',
  }) async {
    final scan = simulateScan(entering: entering, guard: guard);
    return (scan: scan, error: null);
  }

  Future<List<AppUser>> searchStudentsAsync(String query, {String? hostel}) async {
    return searchStudents(query, hostel: hostel);
  }

  Future<void> loadAttendanceSessionAsync(String hostelName, DateTime day) async {}

  Future<Map<String, AttendanceTotals>> fetchAttendanceReportAsync({
    required String hostelName,
    required String view,
    required DateTime from,
    required DateTime to,
  }) async {
    if (view == 'hostel') {
      final result = <String, AttendanceTotals>{};
      for (final name in _currentUser == null ? <String>[] : managedHostels(_currentUser!)) {
        result[name] = totalsFor(studentsOf(name), from, to);
      }
      return result;
    }
    if (view == 'room') {
      return {
        for (final room in roomsOf(hostelName))
          'Room $room': totalsFor(studentsInRoom(hostelName, room), from, to),
      };
    }
    return {
      for (final st in studentsOf(hostelName))
        '${st.name} · ${st.code}': studentAttendance(st, from, to),
    };
  }

  Future<RequestResult> saveAttendanceAsync({
    required String hostelName,
    required DateTime day,
    required Map<String, AttendanceStatus> marks,
    required AppUser actor,
    String? correctionReason,
  }) async {
    final saved = saveAttendance(hostelName: hostelName, day: day, marks: marks, actor: actor);
    return RequestResult(
      saved > 0,
      saved == 0
          ? 'Only the warden of this hostel can save attendance'
          : 'Saved $saved attendance records',
    );
  }

  Future<ImportReport> importAttendanceAsync({
    required String hostelName,
    required DateTime day,
    required List<AttendanceImportRow> rows,
    required AppUser actor,
  }) async {
    return importAttendance(hostelName: hostelName, day: day, rows: rows, actor: actor);
  }

  Future<ImportReport> importStudentsCsvAsync({
    required String fileName,
    required String csvContent,
    required List<StudentImportRow> fallbackRows,
    required AppUser actor,
    void Function(double progress)? onProgress,
  }) async {
    return importStudentsInBatches(fallbackRows, actor: actor, onProgress: onProgress);
  }

  Future<List<AppUser>> fetchCoverSuggestionsAsync(
    AppUser absent,
    DateTime from,
    DateTime to,
  ) async {
    return suggestCovers(absent, from, to);
  }

  Future<RequestResult> markAbsentAsync({
    required AppUser warden,
    required DateTime from,
    required DateTime to,
    required AppUser cover,
    required AppUser actor,
    String? reason,
  }) async {
    markAbsent(warden: warden, from: from, to: to, cover: cover, actor: actor);
    return RequestResult(true, '${cover.name} will cover ${warden.hostel}');
  }

  Future<RequestResult> submitDataRequestAsync({
    required AppUser requester,
    required String targetHostel,
    required DataScope scope,
    required int days,
    required String reason,
  }) async {
    submitDataRequest(
      requester: requester,
      targetHostel: targetHostel,
      scope: scope,
      days: days,
      reason: reason,
    );
    return const RequestResult(true, 'Data request submitted');
  }

  Future<RequestResult> decideDataRequestAsync(
    DataRequest request,
    RequestStatus status,
    AppUser actor,
  ) async {
    final ok = decideDataRequest(request, status, actor);
    return RequestResult(
      ok,
      !ok
          ? 'You cannot decide this request'
          : status == RequestStatus.approved
              ? 'Access granted for ${request.days} day(s)'
              : 'Request rejected',
    );
  }

  Future<CrossHostelDataBundle?> fetchCrossHostelDataAsync(DataRequest request) async {
    return CrossHostelDataBundle(
      request: request,
      roster: studentsOf(request.targetHostel),
      gateLogs: scansFor(request.targetHostel),
      leaves: requestsForHostel(request.targetHostel),
    );
  }

  Future<String?> exportAuditLogsCsvAsync({String query = ''}) async => null;

  Future<String?> exportAttendanceReportCsvAsync({
    required String hostelName,
    required String view,
    required DateTime from,
    required DateTime to,
  }) async =>
      null;

  Future<String?> exportReportsCsvAsync() async => null;

  String? get lastImportJobId => null;

  Future<String?> fetchImportErrorsCsvAsync([String? jobId]) async => null;

  Future<void> markAllReadAsync(AppUser user) async => markAllRead(user);

  Future<void> markReadAsync(AppNotice notice) async => markRead(notice);
}

const bool _useMockStore = bool.fromEnvironment('USE_MOCK_STORE');

/// The store used by the app. Tests create their own [MockStore] with a fixed clock.
final MockStore appStore = _useMockStore ? MockStore() : ApiStore();
