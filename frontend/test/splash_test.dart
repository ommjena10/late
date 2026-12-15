import 'package:flutter_test/flutter_test.dart';
import 'package:hostel_frontend/screens/splash_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('splash runs for about two seconds, then reports it has finished', (tester) async {
    var finished = false;
    await tester.pumpWidget(
      MaterialApp(
        home: SplashScreen(onFinished: () => finished = true),
      ),
    );

    await tester.pump(const Duration(milliseconds: 1500));
    expect(finished, isFalse);

    await tester.pump(const Duration(milliseconds: 700));
    expect(finished, isTrue);
  });
}
