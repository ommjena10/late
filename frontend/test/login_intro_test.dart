import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';
import 'package:hostel_frontend/screens/login_screen.dart';
import 'package:hostel_frontend/theme/app_theme.dart';
import 'package:hostel_frontend/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

/// The opening and the sign-in page: the timeline, the fixed logos, the role popup and fit.
const _mockStoreOn = bool.fromEnvironment('USE_MOCK_STORE');

/// Loads Arial, so text is measured about as it is on a phone.
Future<void> _loadPreviewFont() async {
  final file = File('/System/Library/Fonts/Supplemental/Arial.ttf');
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader('Preview')
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

Future<void> _pumpLogin(
  WidgetTester tester, {
  bool landscape = false,
  VoidCallback? onIntroFinished,
}) async {
  await tester.runAsync(_loadPreviewFont);
  tester.view.physicalSize = landscape
      ? const Size(844, 390)
      : const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(fontFamily: 'Preview'),
      home: LoginScreen(onIntroFinished: onIntroFinished),
    ),
  );
}

void main() {
  testWidgets(
    'the opening runs for about three seconds, then reports it has finished',
    (tester) async {
      var finished = false;
      await _pumpLogin(tester, onIntroFinished: () => finished = true);

      await tester.pump(const Duration(milliseconds: 2800));
      expect(finished, isFalse);

      await tester.pump(const Duration(milliseconds: 200));
      expect(finished, isTrue);
    },
  );

  testWidgets('the SOA logo rises to the top of the header, then stays put', (
    tester,
  ) async {
    await _pumpLogin(tester);
    final logo = find.byKey(const ValueKey('intro-soa-logo'));

    // It starts in the middle of the screen.
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getCenter(logo).dy, closeTo(422, 2));

    // The rise is finished by 1.9 s, and it rests at the top centre.
    await tester.pump(const Duration(milliseconds: 1500));
    final rest = tester.getCenter(logo);
    expect(rest.dx, closeTo(195, 1));
    expect(rest.dy, closeTo(844 * 0.2, 1));

    // While the form arrives, the logo does not move again.
    await tester.pump(const Duration(milliseconds: 900));
    expect(tester.getCenter(logo), rest);

    await tester.pumpAndSettle();
  });

  testWidgets(
    'the IEC logo stays fixed at the bottom centre during the opening',
    (tester) async {
      await _pumpLogin(tester);
      final iec = find.byKey(const ValueKey('intro-iec-logo'));

      await tester.pump(const Duration(milliseconds: 400));
      final first = tester.getCenter(iec);

      await tester.pump(const Duration(milliseconds: 1500));
      expect(tester.getCenter(iec), first);
      expect(first.dx, closeTo(195, 1));
      expect(first.dy, greaterThan(844 - 120));

      await tester.pumpAndSettle();
    },
  );

  testWidgets('the replay button and the caption are gone', (tester) async {
    await _pumpLogin(tester);
    await tester.pumpAndSettle();

    expect(find.text('Replay intro'), findsNothing);
    expect(find.textContaining('Spring Boot'), findsNothing);
    expect(find.text('Sign in as'), findsOneWidget);
  });

  testWidgets('Sign in as opens a popup with the five roles, and no Student', (
    tester,
  ) async {
    await _pumpLogin(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();

    for (final label in const [
      'Coordinator',
      'Faculty',
      'Warden',
      'Guard',
      'Super Admin',
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    expect(find.text('Student'), findsNothing);
  });

  testWidgets('the sign-in page fits a phone without scrolling', (
    tester,
  ) async {
    await _pumpLogin(tester);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    expect(scrollable.position.maxScrollExtent, 0);
  });

  testWidgets('the sign-in page fits a landscape phone without scrolling', (
    tester,
  ) async {
    await _pumpLogin(tester, landscape: true);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    expect(scrollable.position.maxScrollExtent, 0);
  });

  testWidgets('choosing a role in the popup signs in as that role', (
    tester,
  ) async {
    await _pumpLogin(tester);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Guard'));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();

    expect(appStore.currentUser?.role, UserRole.guard);
    await appStore.signOutAsync();
  }, skip: !_mockStoreOn);
}
