import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/csv_import.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';

/// Every test runs at a fixed clock (15 Dec 2026, noon) so time rules are repeatable.
MockStore _storeAt([DateTime? now]) => MockStore(clock: () => now ?? DateTime(2026, 12, 15, 12));

AppUser _wardenOf(MockStore store, String hostel) =>
    store.wardens.firstWhere((w) => w.hostel == hostel);

void main() {
  group('gate rules', () {
    test('exit is blocked without an approved pass today', () {
      final store = _storeAt();
      final scan = store.scanBarcode('21EC204', entering: false, guard: 'Test Guard');
      expect(scan, isNotNull);
      expect(scan!.allowed, isFalse);
      expect(scan.reason, 'No approved outing pass for today');
      expect(scan.guard, 'Test Guard');
    });

    test('exit is allowed with an approved outing today', () {
      final store = _storeAt();
      final scan = store.scanBarcode('23EE015', entering: false); // Kavya: outing approved today
      expect(scan!.allowed, isTrue);
    });

    test('entry is allowed for a student who is outside', () {
      final store = _storeAt();
      final scan = store.scanBarcode('22ME017', entering: true); // Rahul left at 11:30
      expect(scan!.allowed, isTrue);
    });

    test('a repeat scan within two minutes is ignored', () {
      final store = _storeAt();
      store.scanBarcode('23EE015', entering: false);
      final repeat = store.scanBarcode('23EE015', entering: false);
      expect(repeat!.allowed, isFalse);
      expect(repeat.reason, 'Duplicate scan ignored');
    });

    test('entry after curfew needs an approved late entry', () {
      final store = _storeAt(DateTime(2026, 12, 15, 23));
      final scan = store.scanBarcode('22ME017', entering: true); // Rahul is outside, no late pass
      expect(scan!.allowed, isFalse);
      expect(scan.reason, 'After curfew and no approved late entry today');
    });

    test('unknown barcode returns null', () {
      expect(_storeAt().scanBarcode('NOT-A-CODE', entering: true), isNull);
    });
  });

  group('requests', () {
    test('a submitted leave request is visible to its student', () {
      final store = _storeAt();
      final student = store.students.first;
      final before = store.requestsFor(student).length;

      final result = store.submitRequest(
        student: student,
        type: RequestType.leave,
        from: DateTime(2027, 1, 1),
        to: DateTime(2027, 1, 2),
        reason: 'Test leave request',
      );

      expect(result.ok, isTrue);
      expect(store.requestsFor(student).length, before + 1);
    });

    test('a permission request needs a written note', () {
      final store = _storeAt();
      final student = store.students.first;
      final result = store.submitRequest(
        student: student,
        type: RequestType.permission,
        from: DateTime(2026, 12, 16),
        to: DateTime(2026, 12, 16),
        reason: 'short',
      );
      expect(result.ok, isFalse);
    });

    test('a student can use only five late entries a month', () {
      final store = _storeAt();
      final aarav = store.students.firstWhere((s) => s.code == '21CS101'); // two used already
      final today = DateTime(2026, 12, 15);
      expect(store.lateEntriesUsedThisMonth(aarav), 2);

      for (var i = 0; i < 3; i++) {
        final ok = store.submitRequest(
          student: aarav,
          type: RequestType.lateEntry,
          from: today,
          to: today,
          reason: 'Evening lab work $i',
          arrivalTime: '10:00 PM',
        );
        expect(ok.ok, isTrue);
      }

      final blocked = store.submitRequest(
        student: aarav,
        type: RequestType.lateEntry,
        from: today,
        to: today,
        reason: 'One more evening lab',
        arrivalTime: '10:00 PM',
      );
      expect(blocked.ok, isFalse);
      expect(blocked.message, contains('used all 5'));
      expect(store.lateEntriesRemaining(aarav), 0);
    });

    test('only the hostel coordinator decides permissions; only Faculty decides late entries', () {
      final store = _storeAt();
      final coordinator = store.coordinators.firstWhere((c) => c.hostel == 'Sunrise Hostel');
      final faculty = store.demoAccount(UserRole.admin);
      final permission = store.requests.firstWhere((r) => r.id == 'R1');
      final lateEntry = store.requests.firstWhere((r) => r.id == 'LE3');

      expect(store.decide(lateEntry, RequestStatus.approved, coordinator), isFalse);
      expect(store.decide(permission, RequestStatus.approved, faculty), isFalse);

      final alertsBefore =
          store.notices.where((n) => n.recipientKey == 'office:Sunrise Hostel').length;
      expect(store.decide(permission, RequestStatus.approved, coordinator, note: 'Enjoy the wedding'), isTrue);
      expect(permission.status, RequestStatus.approved);
      expect(permission.decisionNote, 'Enjoy the wedding');

      expect(store.decide(lateEntry, RequestStatus.approved, faculty), isTrue);
      final alertsAfter =
          store.notices.where((n) => n.recipientKey == 'office:Sunrise Hostel').length;
      expect(alertsAfter, alertsBefore + 1);
    });
  });

  group('registrations and users', () {
    test('a coordinator sign-up needs a club name, then waits for approval', () {
      final store = _storeAt();
      final missingClub = store.submitRegistration(
        role: UserRole.coordinator,
        name: 'Test Person',
        code: 'SC-9000',
        hostel: 'Pine Hostel',
        room: '',
        branch: 'CSE',
        yearSem: '2nd',
        contact: 'test@college.edu',
        clubName: '',
      );
      expect(missingClub.ok, isFalse);

      final ok = store.submitRegistration(
        role: UserRole.coordinator,
        name: 'Test Person',
        code: 'SC-9000',
        hostel: 'Pine Hostel',
        room: '',
        branch: 'CSE',
        yearSem: '2nd',
        contact: 'test@college.edu',
        clubName: 'Chess Club',
      );
      expect(ok.ok, isTrue);
      final pending = store.registrations.firstWhere((r) => r.code == 'SC-9000');
      expect(pending.status, RequestStatus.pending);

      final usersBefore = store.users.length;
      expect(store.decideRegistration(pending, true, store.demoAccount(UserRole.superAdmin)), isTrue);
      expect(store.users.length, usersBefore + 1);
      expect(store.users.any((u) => u.code == 'SC-9000' && u.clubName == 'Chess Club'), isTrue);
    });

    test('a guard cannot approve registrations', () {
      final store = _storeAt();
      final pending = store.registrations.firstWhere((r) => r.status == RequestStatus.pending);
      expect(store.decideRegistration(pending, true, store.demoAccount(UserRole.guard)), isFalse);
    });
  });

  group('attendance', () {
    test('only the warden of a hostel can save its attendance', () {
      final store = _storeAt();
      final suresh = _wardenOf(store, 'Sunrise Hostel');
      final iqbal = _wardenOf(store, 'Pine Hostel');
      final today = DateTime(2026, 12, 15);
      final aarav = store.students.firstWhere((s) => s.code == '21CS101');

      expect(
        store.saveAttendance(
          hostelName: 'Sunrise Hostel',
          day: today,
          marks: {aarav.id: AttendanceStatus.present},
          actor: iqbal,
        ),
        0,
      );
      expect(
        store.saveAttendance(
          hostelName: 'Sunrise Hostel',
          day: today,
          marks: {aarav.id: AttendanceStatus.present},
          actor: suresh,
        ),
        1,
      );
      expect(store.attendanceFor('Sunrise Hostel', today)[aarav.id], AttendanceStatus.present);
    });

    test('attendance totals count the marks in the period', () {
      final store = _storeAt();
      final aarav = store.students.firstWhere((s) => s.code == '21CS101');
      final totals = store.studentAttendance(aarav, DateTime(2026, 12, 9), DateTime(2026, 12, 14));
      expect(totals.marked, 6);
    });
  });

  test('bulk import adds valid students in batches and reports progress', () async {
    final store = _storeAt();
    final parsed = parseStudentCsv(
      sampleStudentCsv,
      hostelBlocks: {for (final h in store.hostels) h.name: h.block},
      existingCodes: {for (final u in store.users) u.code},
    );
    expect(parsed.valid.length, 3);
    expect(parsed.issues.length, 1);

    final progress = <double>[];
    final report = await store.importStudentsInBatches(
      parsed.valid,
      actor: store.demoAccount(UserRole.superAdmin),
      batchSize: 2,
      onProgress: progress.add,
    );

    expect(report.imported, 3);
    expect(progress.last, 1.0);
    expect(store.users.any((u) => u.code == '24CS901'), isTrue);
  });

  test('rotating the key increments the version and logs it', () {
    final store = _storeAt();
    final actor = store.demoAccount(UserRole.superAdmin);
    final before = store.jwtKeyVersion;

    store.rotateJwtKey(actor);

    expect(store.jwtKeyVersion, before + 1);
    expect(store.logs.first.action, contains('Rotated JWT signing key'));
  });
}
