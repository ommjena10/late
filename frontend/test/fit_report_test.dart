import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';
import 'package:hostel_frontend/screens/shell.dart';
import 'package:hostel_frontend/theme/app_theme.dart';
import 'package:hostel_frontend/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

/// Prints, for every role and every tab, whether the tab scrolls and whether it throws a
/// layout error, at a phone in portrait and in landscape. Runs only with
/// --dart-define=USE_MOCK_STORE=true. Loads Arial first, so text is measured about as it
/// is on a phone (the test's default font is far wider and taller).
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

Finder _visibleTab(WidgetTester tester) {
  final stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
  return find.byWidget(stack.children[stack.index ?? 0]);
}

/// The first line of an exception, so the cause is easy to find.
String _describe(Object error) {
  final text = error.toString().replaceAll(RegExp(r'\s+'), ' ');
  return text.length > 300 ? text.substring(0, 300) : text;
}

void main() {
  setUpAll(_loadPreviewFont);

  if (!_mockStoreOn) {
    test(
      'fit report needs --dart-define=USE_MOCK_STORE=true',
      () {},
      skip: true,
    );
    return;
  }

  for (final entry in _sizes.entries) {
    testWidgets('report: which tabs scroll or fail at ${entry.key}', (
      tester,
    ) async {
      tester.view.physicalSize = entry.value;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final lines = <String>[];
      for (final role in UserRole.values) {
        final user = appStore.users.firstWhere((u) => u.role == role);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(
          _app(RoleShell(key: ValueKey(user.id), user: user)),
        );
        await _pumpFrames(tester);
        final tabCount = _tabFinder().evaluate().length;

        for (var tab = 0; tab < tabCount; tab++) {
          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(
            _app(RoleShell(key: ValueKey(user.id), user: user)),
          );
          await _pumpFrames(tester);
          await tester.tap(_tabFinder().at(tab));
          await _pumpFrames(tester);
          final error = tester.takeException();

          final scrollables = find.descendant(
            of: _visibleTab(tester),
            matching: find.byType(Scrollable),
          );
          var maxExtent = 0.0;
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
          lines.add('${role.name} tab $tab: $scrollText$errorText');
        }
      }
      // ignore: avoid_print
      print('FIT REPORT ${entry.key}\n${lines.join('\n')}');
    });
  }
}
