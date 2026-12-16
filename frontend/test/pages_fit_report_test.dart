import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';
import 'package:hostel_frontend/screens/admin/bulk_upload_screen.dart';
import 'package:hostel_frontend/screens/admin/hostels_screen.dart';
import 'package:hostel_frontend/screens/admin/settings_screen.dart';
import 'package:hostel_frontend/screens/notifications_screen.dart';
import 'package:hostel_frontend/screens/register_screen.dart';
import 'package:hostel_frontend/screens/staff/attendance_reports_screen.dart';
import 'package:hostel_frontend/screens/staff/attendance_upload_screen.dart';
import 'package:hostel_frontend/screens/staff/hostel_data_screen.dart';
import 'package:hostel_frontend/screens/student/hostel_detail_screen.dart';
import 'package:hostel_frontend/screens/student/new_request_screen.dart';
import 'package:hostel_frontend/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Prints, for each pushed page, whether it scrolls or throws a layout error, at a phone in
/// portrait and in landscape. Runs only with --dart-define=USE_MOCK_STORE=true.
const _mockStoreOn = bool.fromEnvironment('USE_MOCK_STORE');

const _sizes = {
  'portrait 390x844': Size(390, 844),
  'landscape 844x390': Size(844, 390),
};

Future<void> _loadPreviewFont() async {
  final file = File('/System/Library/Fonts/Supplemental/Arial.ttf');
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader('Preview')
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Widget _app(Widget home) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(fontFamily: 'Preview'),
    home: home,
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

String _describe(Object error) {
  final text = error.toString().replaceAll(RegExp(r'\s+'), ' ');
  return text.length > 240 ? text.substring(0, 240) : text;
}

void main() {
  setUpAll(_loadPreviewFont);

  if (!_mockStoreOn) {
    test(
      'pages fit report needs --dart-define=USE_MOCK_STORE=true',
      () {},
      skip: true,
    );
    return;
  }

  AppUser firstWith(UserRole role) =>
      appStore.users.firstWhere((u) => u.role == role);

  final student = firstWith(UserRole.student);
  final warden = firstWith(UserRole.warden);
  final admin = firstWith(UserRole.admin);
  final superAdmin = firstWith(UserRole.superAdmin);

  final pages = <String, Widget Function()>{
    'notifications': () => NotificationsScreen(user: student),
    'hostel detail': () => HostelDetailScreen(user: student),
    'new request': () => NewRequestScreen(user: student),
    'register': () => const RegisterScreen(),
    'hostels': () => HostelsScreen(user: superAdmin),
    'settings': () => SettingsScreen(user: superAdmin),
    'attendance reports': () =>
        AttendanceReportsScreen(user: warden, hostelName: warden.hostel),
    'attendance upload': () => AttendanceUploadScreen(
      user: warden,
      hostelName: warden.hostel,
      day: DateTime.now(),
    ),
    'bulk upload': () => BulkUploadScreen(user: superAdmin),
    'bulk upload tab': () => BulkUploadTab(user: admin),
    if (appStore.dataRequests.isNotEmpty)
      'hostel data': () =>
          HostelDataScreen(request: appStore.dataRequests.first),
  };

  for (final entry in _sizes.entries) {
    testWidgets('pages report at ${entry.key}', (tester) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final lines = <String>[];
      for (final page in pages.entries) {
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(page.value()));
        await _pumpFrames(tester);
        final error = tester.takeException();

        var maxExtent = 0.0;
        final scrollables = find.byType(Scrollable);
        for (var i = 0; i < scrollables.evaluate().length; i++) {
          final state = tester.state<ScrollableState>(scrollables.at(i));
          if (state.position.axis == Axis.vertical &&
              state.position.maxScrollExtent > maxExtent) {
            maxExtent = state.position.maxScrollExtent;
          }
        }
        final scrollText = maxExtent > 0
            ? 'SCROLLS by ${maxExtent.round()} px'
            : 'fits';
        final errorText = error == null
            ? ''
            : ' | LAYOUT ERROR: ${_describe(error)}';
        lines.add('${page.key}: $scrollText$errorText');
      }
      // ignore: avoid_print
      print('PAGES FIT REPORT ${entry.key}\n${lines.join('\n')}');
    });
  }
}
