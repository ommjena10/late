import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';

AppUser _warden(MockStore store, String hostel) =>
    store.wardens.firstWhere((w) => w.hostel == hostel);

void main() {
  test('cover suggestions put the nearest block first and skip the absent warden', () {
    final store = MockStore();
    final suresh = _warden(store, kHostel.name);
    final today = DateTime.now();

    final covers = store.suggestCovers(suresh, today, today.add(const Duration(days: 1)));

    expect(covers.any((w) => w.id == suresh.id), isFalse);
    // Block B (Lotus) is one block from Block A; Block C (Pine) is two.
    expect(covers.first.hostel, kLotus.name);
  });

  test('a cover warden manages the absent hostel only for the absence dates', () {
    final store = MockStore();
    final suresh = _warden(store, kHostel.name);
    final anita = _warden(store, kLotus.name);
    final today = DateTime.now();

    store.markAbsent(
      warden: suresh,
      from: today,
      to: today.add(const Duration(days: 1)),
      cover: anita,
      actor: suresh,
    );

    expect(store.managedHostels(anita), containsAll([kLotus.name, kHostel.name]));
    expect(store.managedHostels(suresh), isEmpty);
    expect(store.canManageHostel(anita, kHostel.name), isTrue);

    final later = today.add(const Duration(days: 3));
    expect(store.canManageHostel(anita, kHostel.name, on: later), isFalse);
    expect(store.managedHostels(suresh, on: later), [kHostel.name]);
  });

  test('a warden who is already covering is not offered again in the same window', () {
    final store = MockStore();
    final suresh = _warden(store, kHostel.name);
    final anita = _warden(store, kLotus.name);
    final iqbal = _warden(store, kPine.name);
    final today = DateTime.now();

    store.markAbsent(
      warden: suresh,
      from: today,
      to: today,
      cover: anita,
      actor: suresh,
    );

    final covers = store.suggestCovers(iqbal, today, today);
    expect(covers.any((w) => w.id == anita.id), isFalse);
  });

  test('only a warden who manages the hostel can approve its data requests', () {
    final store = MockStore();
    final suresh = _warden(store, kHostel.name);
    final iqbal = _warden(store, kPine.name);
    final pending = store.dataRequests.firstWhere((r) => r.id == 'D2');

    expect(store.decideDataRequest(pending, RequestStatus.approved, iqbal), isFalse);
    expect(pending.status, RequestStatus.pending);

    expect(store.decideDataRequest(pending, RequestStatus.approved, suresh), isTrue);
    expect(pending.isActive, isTrue);
    expect(store.hasDataAccess(iqbal, kHostel.name), isTrue);
  });

  test('approved data access ends when it expires', () {
    final store = MockStore();
    final suresh = _warden(store, kHostel.name);
    // D1: Suresh asked Lotus for its roster; approved earlier for 2 days.
    final roster = store.dataRequests.firstWhere((r) => r.id == 'D1');

    expect(store.hasDataAccess(suresh, kLotus.name), isTrue);

    roster.expiresAt = DateTime.now().subtract(const Duration(minutes: 1));
    expect(store.hasDataAccess(suresh, kLotus.name), isFalse);
  });
}
