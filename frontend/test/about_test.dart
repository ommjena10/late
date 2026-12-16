import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/screens/about_screen.dart';
import 'package:hostel_frontend/theme/app_theme.dart';
import 'package:material_ui/material_ui.dart';

/// Loads Arial, so text is measured about as it is on a phone.
Future<void> _loadPreviewFont() async {
  final file = File('/System/Library/Fonts/Supplemental/Arial.ttf');
  if (!file.existsSync()) return;
  final bytes = file.readAsBytesSync();
  final loader = FontLoader('Preview')
    ..addFont(Future.value(ByteData.view(Uint8List.fromList(bytes).buffer)));
  await loader.load();
}

/// Pumps the About page at [size], with the phone's notch and home-bar areas in [padding].
Future<void> _pumpAbout(
  WidgetTester tester, {
  required Size size,
  EdgeInsets padding = EdgeInsets.zero,
}) async {
  await tester.runAsync(_loadPreviewFont);
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(
    top: padding.top,
    bottom: padding.bottom,
    left: padding.left,
    right: padding.right,
  );
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPadding);

  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(fontFamily: 'Preview'),
      home: const AboutScreen(),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('the three developers are shown in order', (tester) async {
    await _pumpAbout(tester, size: const Size(390, 2400));

    final names = [for (final developer in kDevelopers) developer.name];
    expect(names, ['Sujay Jagat', 'Utkarsh Sinha', 'Omm Prasad Jena']);

    final tops = [
      for (final name in names) tester.getTopLeft(find.text(name)).dy,
    ];
    expect(tops[0], lessThan(tops[1]));
    expect(tops[1], lessThan(tops[2]));
  });

  test('each developer has the right phone, mail and LinkedIn links', () {
    final sujay = kDevelopers[0];
    expect(sujay.callUri.toString(), 'tel:+917004577714');
    expect(sujay.mailUri.toString(), 'mailto:sjagat222@gmail.com');
    expect(
      sujay.linkedInUri.toString(),
      'https://www.linkedin.com/in/sujay-jagat-7ab37b32a',
    );

    final utkarsh = kDevelopers[1];
    expect(utkarsh.callUri.toString(), 'tel:+919142195378');
    expect(utkarsh.mailUri.toString(), 'mailto:sinhau65@gmail.com');
    expect(
      utkarsh.linkedInUri.toString(),
      'https://www.linkedin.com/in/utkarshhhsinha/',
    );

    final omm = kDevelopers[2];
    expect(omm.callUri.toString(), 'tel:+919078542330');
    expect(omm.mailUri.toString(), 'mailto:ommprasadjena10@gmail.com');
    expect(omm.linkedInUri.host, 'www.linkedin.com');
  });

  testWidgets('the About page fits one phone screen without scrolling', (
    tester,
  ) async {
    await _pumpAbout(tester, size: const Size(390, 844));

    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsNothing);
    // The last card's buttons are on screen, not cut off below the bottom edge.
    expect(
      tester.getBottomLeft(find.byIcon(Icons.link).last).dy,
      lessThan(844),
    );
  });

  testWidgets(
    'the About page fits a current iPhone with its notch and home bar',
    (tester) async {
      await _pumpAbout(
        tester,
        size: const Size(393, 852),
        padding: const EdgeInsets.only(top: 62, bottom: 34),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(Scrollable), findsNothing);
      expect(
        tester.getBottomLeft(find.byIcon(Icons.link).last).dy,
        lessThan(852 - 34),
      );
    },
  );

  testWidgets('the About page fits a small phone without overflowing', (
    tester,
  ) async {
    await _pumpAbout(
      tester,
      size: const Size(375, 667),
      padding: const EdgeInsets.only(top: 20),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsNothing);
  });

  testWidgets('the About page fits a landscape phone without scrolling', (
    tester,
  ) async {
    await _pumpAbout(tester, size: const Size(844, 390));

    expect(tester.takeException(), isNull);
    expect(find.byType(Scrollable), findsNothing);
  });

  test('each developer has the designation shown on the About page', () {
    expect(
      [for (final developer in kDevelopers) developer.role],
      [
        'Backend Developer · Java, Spring Boot',
        'Frontend Developer · Flutter, Dart',
        'API Developer · Spring Boot, REST APIs',
      ],
    );
  });

  testWidgets('each developer photo is bundled with the app', (tester) async {
    for (final developer in kDevelopers) {
      final data = await tester.runAsync(
        () => rootBundle.load(developer.photo),
      );
      expect(data!.lengthInBytes, greaterThan(0), reason: developer.photo);
    }
  });
}
