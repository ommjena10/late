import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/utils/format.dart';

void main() {
  test('formats dates and ranges', () {
    final a = DateTime(2026, 12, 15);
    final b = DateTime(2026, 12, 17);
    expect(formatDate(a), '15 Dec 2026');
    expect(formatRange(a, b), '15 Dec - 17 Dec');
    expect(formatRange(a, a), '15 Dec');
  });

  test('formats times on a 12-hour clock', () {
    expect(formatTime(DateTime(2026, 1, 1, 0, 5)), '12:05 AM');
    expect(formatTime(DateTime(2026, 1, 1, 12, 0)), '12:00 PM');
    expect(formatTime(DateTime(2026, 1, 1, 21, 30)), '9:30 PM');
  });

  test('greeting follows the time of day', () {
    expect(greeting(DateTime(2026, 1, 1, 9)), 'Good Morning');
    expect(greeting(DateTime(2026, 1, 1, 14)), 'Good Afternoon');
    expect(greeting(DateTime(2026, 1, 1, 20)), 'Good Evening');
  });
}
