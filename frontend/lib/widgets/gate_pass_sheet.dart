import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

/// Bottom sheet with the student's gate barcode, shown from the home screen.
Future<void> showGatePass(BuildContext context, AppUser user) {
  final passFuture = appStore.fetchMyBarcodePass(user);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
    ),
    builder: (sheetContext) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 28),
        child: FutureBuilder<BarcodePass?>(
          future: passFuture,
          builder: (context, snapshot) {
            final payload = snapshot.data?.qrPayload ?? user.code;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: AppColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  'Gate Pass',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Show this barcode to the gate guard',
                  style: TextStyle(color: AppColors.inkMuted),
                ),
                const SizedBox(height: 24),
                Container(
                  height: 130,
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.surfaceMuted),
                  ),
                  child: CustomPaint(painter: _BarcodePainter(payload)),
                ),
                const SizedBox(height: 14),
                Text(
                  user.code,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 3,
                  ),
                ),
                const SizedBox(height: 4),
                Text(user.name, style: const TextStyle(color: AppColors.inkMuted)),
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// Draws a simple bar pattern derived from the code. Real gate passes use a
/// signed token from the backend; this is only a visual stand-in.
class _BarcodePainter extends CustomPainter {
  const _BarcodePainter(this.code);

  final String code;

  @override
  void paint(Canvas canvas, Size size) {
    final bits = <bool>[];
    for (final unit in code.codeUnits) {
      for (var i = 7; i >= 0; i--) {
        bits.add(((unit >> i) & 1) == 1);
      }
    }
    if (bits.isEmpty) return;

    final slot = size.width / bits.length;
    final paint = Paint()..color = AppColors.ink;
    for (var i = 0; i < bits.length; i++) {
      if (bits[i]) {
        canvas.drawRect(
          Rect.fromLTWH(i * slot, 0, slot * 0.7, size.height),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BarcodePainter oldDelegate) => oldDelegate.code != code;
}
