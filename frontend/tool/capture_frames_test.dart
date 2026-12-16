import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/screens/login_screen.dart';
import 'package:hostel_frontend/screens/shell.dart';
import 'package:hostel_frontend/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Writes PNG screenshots of the splash frames and the main screens into docs/.
/// Not part of the normal test run. Run it with:
///   flutter test tool/capture_frames_test.dart
const _fontFiles = [
  '/System/Library/Fonts/Supplemental/Arial.ttf',
  '/System/Library/Fonts/Supplemental/Arial Bold.ttf',
];

Future<void> _loadPreviewFont() async {
  for (final path in _fontFiles) {
    final file = File(path);
    if (file.existsSync()) {
      final bytes = file.readAsBytesSync();
      final loader = FontLoader(
        'Preview',
      )..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
      await loader.load();
      return;
    }
  }
}

void _usePhoneSize(WidgetTester tester) {
  tester.view.physicalSize = const Size(780, 1688);
  tester.view.devicePixelRatio = 2.0;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

Future<void> _savePng(WidgetTester tester, GlobalKey key, String path) async {
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1.0);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    File(path).writeAsBytesSync(data!.buffer.asUint8List());
  });
}

Widget _app(Widget home) => MaterialApp(
  debugShowCheckedModeBanner: false,
  theme: AppTheme.light(fontFamily: 'Preview'),
  home: home,
);

void main() {
  testWidgets('capture the splash frames', (tester) async {
    await tester.runAsync(_loadPreviewFont);
    _usePhoneSize(tester);
    Directory('docs/splash_frames').createSync(recursive: true);

    final key = GlobalKey();
    var finished = false;
    await tester.pumpWidget(
      _app(
        RepaintBoundary(
          key: key,
          child: LoginScreen(onIntroFinished: () => finished = true),
        ),
      ),
    );

    var last = 0;
    for (final ms in const [
      0,
      150,
      300,
      450,
      600,
      750,
      900,
      1050,
      1200,
      1350,
      1500,
      1650,
      1800,
      1950,
      2100,
      2250,
      2400,
      2550,
      2700,
      2900,
    ]) {
      await tester.pump(Duration(milliseconds: ms - last));
      last = ms;
      await _savePng(
        tester,
        key,
        'docs/splash_frames/t${ms.toString().padLeft(4, '0')}.png',
      );
    }
    await tester.pump(const Duration(milliseconds: 200));
    expect(finished, isTrue);
  });

  testWidgets('capture the main screens', (tester) async {
    await tester.runAsync(_loadPreviewFont);
    _usePhoneSize(tester);
    Directory('docs/screens').createSync(recursive: true);

    final key = GlobalKey();

    await tester.pumpWidget(
      _app(RepaintBoundary(key: key, child: const LoginScreen())),
    );
    await tester.pump(const Duration(milliseconds: 3200));
    await _savePng(tester, key, 'docs/screens/login.png');

    final student = appStore.students.first;
    await tester.pumpWidget(
      _app(
        RepaintBoundary(
          key: key,
          child: RoleShell(key: ValueKey(student.id), user: student),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await _savePng(tester, key, 'docs/screens/student_home.png');

    final warden = appStore.wardens.first;
    await tester.pumpWidget(
      _app(
        RepaintBoundary(
          key: key,
          child: RoleShell(key: ValueKey(warden.id), user: warden),
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await _savePng(tester, key, 'docs/screens/warden_home.png');
  });
}
