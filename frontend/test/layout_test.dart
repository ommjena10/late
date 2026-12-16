import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';
import 'package:hostel_frontend/screens/about_screen.dart';
import 'package:hostel_frontend/screens/login_screen.dart';
import 'package:hostel_frontend/screens/register_screen.dart';
import 'package:hostel_frontend/screens/shell.dart';
import 'package:hostel_frontend/theme/app_theme.dart';
import 'package:hostel_frontend/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

/// Phones in portrait and landscape, small and large, plus tablets.
const Map<String, Size> _sizes = {
  'small phone 360x640': Size(360, 640),
  'phone 390x844': Size(390, 844),
  'large phone 430x932': Size(430, 932),
  'phone landscape 844x390': Size(844, 390),
  'small landscape 667x375': Size(667, 375),
  'tablet portrait 768x1024': Size(768, 1024),
  'tablet landscape 1024x768': Size(1024, 768),
};

const _arialPath = '/System/Library/Fonts/Supplemental/Arial.ttf';

/// These tests need the demo data, so they run only with --dart-define=USE_MOCK_STORE=true.
const _mockStoreOn = bool.fromEnvironment('USE_MOCK_STORE');

/// Uses a real font so text widths match the device closely. Google Fonts cannot download in tests.
Future<void> _loadPreviewFont() async {
  final file = File(_arialPath);
  if (!file.existsSync()) return;
  final loader = FontLoader('Preview');
  loader.addFont(Future.value(file.readAsBytesSync().buffer.asByteData()));
  await loader.load();
}

void _requireMockStore() {
  expect(
    appStore.runtimeType,
    MockStore,
    reason: 'Run these tests with --dart-define=USE_MOCK_STORE=true',
  );
}

Widget _app(Widget home, {double textScale = 1}) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(fontFamily: 'Preview'),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: home,
  );
}

void _setSize(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
}

/// Lets animations and layout settle for about a second of simulated time.
Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// The tab buttons: side rail on wide screens, bottom bar on phones in portrait.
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

void main() {
  if (!_mockStoreOn) {
    test(
      'layout tests need --dart-define=USE_MOCK_STORE=true',
      () {},
      skip: true,
    );
    return;
  }

  setUpAll(() async {
    await _loadPreviewFont();
  });

  testWidgets('every role and every tab fits at each screen size', (
    tester,
  ) async {
    _requireMockStore();
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final entry in _sizes.entries) {
      _setSize(tester, entry.value);
      for (final role in UserRole.values) {
        final user = appStore.users.firstWhere((u) => u.role == role);
        await tester.pumpWidget(
          _app(RoleShell(key: ValueKey(user.id), user: user)),
        );
        await _pumpFrames(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: '${role.name} first screen at ${entry.key}',
        );

        final tabs = _tabFinder();
        final count = tabs.evaluate().length;
        expect(
          count,
          greaterThanOrEqualTo(2),
          reason: '${role.name} has tabs at ${entry.key}',
        );
        for (var i = 0; i < count; i++) {
          await tester.tap(_tabFinder().at(i));
          await _pumpFrames(tester);
          expect(
            tester.takeException(),
            isNull,
            reason: '${role.name} tab $i at ${entry.key}',
          );
        }
      }
    }
  });

  testWidgets('every role and tab still fits with larger text', (tester) async {
    _requireMockStore();
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    const bigText = {
      'phone 390x844': Size(390, 844),
      'phone landscape 844x390': Size(844, 390),
    };
    for (final entry in bigText.entries) {
      _setSize(tester, entry.value);
      for (final role in UserRole.values) {
        final user = appStore.users.firstWhere((u) => u.role == role);
        await tester.pumpWidget(
          _app(RoleShell(key: ValueKey(user.id), user: user), textScale: 1.3),
        );
        await _pumpFrames(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: '${role.name} at ${entry.key} with 130% text',
        );
      }
    }
  });

  testWidgets('login, about and register fit at each screen size', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final entry in _sizes.entries) {
      _setSize(tester, entry.value);
      for (final page in const <Widget>[
        LoginScreen(),
        AboutScreen(),
        RegisterScreen(),
      ]) {
        await tester.pumpWidget(_app(page));
        await _pumpFrames(tester);
        expect(
          tester.takeException(),
          isNull,
          reason: '${page.runtimeType} at ${entry.key}',
        );
      }
    }
  });

  testWidgets('turning the phone keeps the open tab', (tester) async {
    _requireMockStore();
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final student = appStore.users.firstWhere(
      (u) => u.role == UserRole.student,
    );
    _setSize(tester, const Size(390, 844));
    await tester.pumpWidget(
      _app(RoleShell(key: ValueKey(student.id), user: student)),
    );
    await _pumpFrames(tester);

    // Open the History tab in portrait.
    await tester.tap(_tabFinder().at(2));
    await _pumpFrames(tester);
    expect(
      find.descendant(
        of: find.byType(AppBottomNav),
        matching: find.text('History'),
      ),
      findsOneWidget,
    );

    // Turn the phone to landscape: the side rail should keep History selected.
    _setSize(tester, const Size(844, 390));
    await tester.pump();
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationRail), findsOneWidget);
    final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
    expect(rail.selectedIndex, 2);
    expect(
      find.descendant(
        of: find.byType(NavigationRail),
        matching: find.text('History'),
      ),
      findsOneWidget,
    );

    // And back to portrait.
    _setSize(tester, const Size(390, 844));
    await tester.pump();
    await _pumpFrames(tester);
    expect(tester.takeException(), isNull);
    expect(find.byType(AppBottomNav), findsOneWidget);
  });
}
