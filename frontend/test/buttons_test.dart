import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/data/mock_store.dart';
import 'package:hostel_frontend/models/models.dart';
import 'package:hostel_frontend/screens/shell.dart';
import 'package:hostel_frontend/theme/app_theme.dart';
import 'package:hostel_frontend/widgets/common.dart';
import 'package:material_ui/material_ui.dart';

const _arialPath = '/System/Library/Fonts/Supplemental/Arial.ttf';

/// These tests need the demo data, so they run only with --dart-define=USE_MOCK_STORE=true.
const _mockStoreOn = bool.fromEnvironment('USE_MOCK_STORE');

/// How far down each tab is scrolled before its buttons are tapped (0 = top of the list).
const _maxScrollPages = 4;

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

/// Counts pushed routes (dialogs, sheets and pages) so a tap that opens something is seen.
class _RouteCounter extends NavigatorObserver {
  int pushes = 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushes++;
  }
}

_RouteCounter _counter = _RouteCounter();

Widget _app(Widget home) {
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: AppTheme.light(fontFamily: 'Preview'),
    navigatorObservers: [_counter],
    home: home,
  );
}

Future<void> _pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

/// Starts from a clean screen: unmounts everything (closing any dialog or sheet) and mounts the shell.
Future<void> _mount(WidgetTester tester, AppUser user) async {
  _counter = _RouteCounter();
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(_app(RoleShell(key: ValueKey(user.id), user: user)));
  await _pumpFrames(tester);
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

/// The content of the tab that is on screen.
Finder _visibleTabContent(WidgetTester tester) {
  final stack = tester.widget<IndexedStack>(find.byType(IndexedStack));
  return find.byWidget(stack.children[stack.index ?? 0]);
}

/// Scrolls the visible tab's main list down by [pages] steps.
Future<void> _scrollDown(WidgetTester tester, int pages) async {
  for (var i = 0; i < pages; i++) {
    final scrollables = tester
        .widgetList<Scrollable>(
          find.descendant(
            of: _visibleTabContent(tester),
            matching: find.byType(Scrollable),
          ),
        )
        .where((s) => s.axisDirection == AxisDirection.down)
        .toList();
    if (scrollables.isEmpty) return;
    await tester.drag(find.byWidget(scrollables.first), const Offset(0, -350));
    await _pumpFrames(tester);
  }
}

bool _isTappable(Widget widget) {
  return widget is PrimaryButton ||
      widget is SecondaryButton ||
      widget is CircleIconButton ||
      widget is AppChoiceChip ||
      widget is PressScale ||
      widget is IconButton ||
      widget is TextButton ||
      widget is FilledButton ||
      widget is OutlinedButton ||
      widget is Switch;
}

bool _isEnabled(Widget widget) {
  return switch (widget) {
    PrimaryButton(:final onPressed) => onPressed != null,
    SecondaryButton(:final onPressed) => onPressed != null,
    CircleIconButton(:final onTap) => onTap != null,
    AppChoiceChip(:final onTap) => onTap != null,
    PressScale(:final onTap) => onTap != null,
    IconButton(:final onPressed) => onPressed != null,
    TextButton(:final onPressed) => onPressed != null,
    FilledButton(:final onPressed) => onPressed != null,
    OutlinedButton(:final onPressed) => onPressed != null,
    Switch(:final onChanged) => onChanged != null,
    _ => false,
  };
}

/// Enabled buttons of the visible tab that are on screen. Nested duplicates (a button
/// inside a button) are dropped by their centre point.
List<Finder> _targets(WidgetTester tester) {
  final screen = tester.view.physicalSize / tester.view.devicePixelRatio;
  final candidates = find.descendant(
    of: _visibleTabContent(tester),
    matching: find.byWidgetPredicate(_isTappable),
  );
  final seen = <String>{};
  final result = <Finder>[];
  final count = candidates.evaluate().length;
  for (var i = 0; i < count; i++) {
    final finder = candidates.at(i);
    final widget = finder.evaluate().first.widget;
    if (!_isEnabled(widget)) continue;
    final center = tester.getCenter(finder);
    final onScreen =
        center.dx >= 0 &&
        center.dy >= 0 &&
        center.dx <= screen.width &&
        center.dy <= screen.height;
    if (!onScreen) continue;
    if (!seen.add('${center.dx.round()},${center.dy.round()}')) continue;
    result.add(finder);
  }
  return result;
}

String _labelOf(WidgetTester tester, Finder finder) {
  final widget = finder.evaluate().first.widget;
  if (widget is PrimaryButton) return widget.label;
  if (widget is SecondaryButton) return widget.label;
  if (widget is AppChoiceChip) return widget.label;
  final texts = find.descendant(of: finder, matching: find.byType(Text));
  if (texts.evaluate().isNotEmpty) {
    return tester.widget<Text>(texts.first).data ??
        widget.runtimeType.toString();
  }
  return widget.runtimeType.toString();
}

/// What the user can see: text, switch positions, chip selections and pushed routes.
String _snapshot(WidgetTester tester) {
  final texts = tester
      .widgetList<Text>(find.byType(Text))
      .map((t) => t.data ?? '')
      .join('|');
  final switches = tester
      .widgetList<Switch>(find.byType(Switch))
      .map((s) => s.value ? '1' : '0')
      .join();
  final chips = tester
      .widgetList<AppChoiceChip>(find.byType(AppChoiceChip))
      .map((c) => c.selected ? '1' : '0')
      .join();
  return '${_counter.pushes}#$texts#$switches#$chips';
}

void main() {
  if (!_mockStoreOn) {
    test(
      'button tests need --dart-define=USE_MOCK_STORE=true',
      () {},
      skip: true,
    );
    return;
  }

  setUpAll(() async {
    await _loadPreviewFont();
  });

  testWidgets('every visible button on every tab responds without errors', (
    tester,
  ) async {
    _requireMockStore();
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final errors = <String>[];
    final silent = <String>{};
    var tested = 0;

    for (final role in UserRole.values) {
      final user = appStore.users.firstWhere((u) => u.role == role);
      await _mount(tester, user);
      final tabCount = _tabFinder().evaluate().length;

      for (var tab = 0; tab < tabCount; tab++) {
        for (var page = 0; page <= _maxScrollPages; page++) {
          await _mount(tester, user);
          await tester.tap(_tabFinder().at(tab));
          await _pumpFrames(tester);
          await _scrollDown(tester, page);
          final targetCount = _targets(tester).length;

          for (var index = 0; index < targetCount; index++) {
            await _mount(tester, user);
            await tester.tap(_tabFinder().at(tab));
            await _pumpFrames(tester);
            await _scrollDown(tester, page);
            final targets = _targets(tester);
            if (index >= targets.length) break;

            final target = targets[index];
            final label = _labelOf(tester, target);
            final before = _snapshot(tester);
            await tester.tap(target);
            await _pumpFrames(tester);
            tested++;

            final error = tester.takeException();
            if (error != null) {
              errors.add(
                '${role.name}, tab $tab, scroll $page, "$label": $error',
              );
            }
            if (_snapshot(tester) == before) {
              silent.add('${role.name}, tab $tab, "$label"');
            }
          }
        }
      }
    }

    // ignore: avoid_print
    print(
      'Tapped $tested buttons.\nNo visible change after the tap (review these):\n${silent.join('\n')}',
    );
    expect(errors, isEmpty, reason: errors.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 30)));
}
