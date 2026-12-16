import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';
import 'package:hostel_frontend/screens/about_screen.dart';
import 'package:hostel_frontend/screens/login_screen.dart';
import 'package:hostel_frontend/screens/shell.dart';
import 'package:hostel_frontend/theme/app_theme.dart';
import 'package:hostel_frontend/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

/// Writes PNG screenshots of the layouts for review.
///
/// Run from the frontend folder:
///   flutter test tool/capture_layout_test.dart --dart-define=USE_MOCK_STORE=true
const _outDir = 'docs/screens';
const _arialPath = '/System/Library/Fonts/Supplemental/Arial.ttf';

Future<void> _loadPreviewFont() async {
  final file = File(_arialPath);
  if (!file.existsSync()) return;
  final loader = FontLoader('Preview');
  loader.addFont(Future.value(file.readAsBytesSync().buffer.asByteData()));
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
  for (var i = 0; i < 12; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

Finder _tabFinder() {
  if (find.byType(NavigationRail).evaluate().isNotEmpty) {
    return find.descendant(
      of: find.byType(NavigationRail),
      matching: find.byType(Icon),
    );
  }
  return find.descendant(
    of: find.byType(AppBottomNav),
    matching: find.byType(PressScale),
  );
}

Future<void> _shot(
  WidgetTester tester,
  String name,
  Size size,
  Widget page, {
  int? tab,
  int extraMs = 0,
}) async {
  tester.view.physicalSize = size * 2;
  tester.view.devicePixelRatio = 2;
  final key = GlobalKey();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(_app(RepaintBoundary(key: key, child: page)));
  await _pumpFrames(tester);
  if (extraMs > 0) await tester.pump(Duration(milliseconds: extraMs));
  if (tab != null) {
    await tester.tap(_tabFinder().at(tab));
    await _pumpFrames(tester);
  }
  // Let the photos decode before saving, so they appear in the screenshot.
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 400)),
  );
  await tester.pump();
  expect(tester.takeException(), isNull, reason: name);
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$_outDir/$name.png').writeAsBytesSync(data!.buffer.asUint8List());
  });
}

void main() {
  setUpAll(() async {
    await _loadPreviewFont();
  });

  testWidgets('capture the layouts for review', (tester) async {
    expect(
      appStore.runtimeType,
      MockStore,
      reason: 'Run with --dart-define=USE_MOCK_STORE=true',
    );
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final student = appStore.users.firstWhere(
      (u) => u.role == UserRole.student,
    );
    const phone = Size(390, 844);
    const landscape = Size(844, 390);

    await _shot(tester, 'about_portrait', phone, const AboutScreen());
    await _shot(tester, 'about_landscape', landscape, const AboutScreen());
    await _shot(
      tester,
      'login_landscape',
      landscape,
      const LoginScreen(),
      extraMs: 2200,
    );
    await _shot(
      tester,
      'student_home_portrait',
      phone,
      RoleShell(key: ValueKey(student.id), user: student),
    );
    await _shot(
      tester,
      'student_home_landscape',
      landscape,
      RoleShell(key: ValueKey(student.id), user: student),
    );
    await _shot(
      tester,
      'student_profile_portrait',
      phone,
      RoleShell(key: ValueKey(student.id), user: student),
      tab: 3,
    );
  });
}
