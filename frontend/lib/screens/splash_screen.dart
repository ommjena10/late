import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Opening animation, about two seconds, on every fresh start:
/// 1. the ring draws itself while it turns into place,
/// 2. two magenta pills pop into the gap at the top,
/// 3. a light runs around the ring,
/// 4. the name appears beside the mark, one letter at a time,
/// 5. the screen fades into the login or the home screen.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onFinished});

  final VoidCallback onFinished;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

/// Progress of one stage that runs from [start] to [end] on the 0 to 1 timeline.
double _stage(double t, double start, double end, [Curve curve = Curves.easeOutCubic]) {
  final raw = (t - start) / (end - start);
  final p = raw < 0 ? 0.0 : (raw > 1 ? 1.0 : raw);
  return curve.transform(p);
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  @override
  void initState() {
    super.initState();
    _controller.forward().then((_) {
      if (mounted) widget.onFinished();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(gradient: AppGradients.backdrop),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final t = _controller.value;
          final glow = _stage(t, 0.0, 0.45, Curves.easeOut);
          final ring = _stage(t, 0.0, 0.36, Curves.easeInOutCubic);
          final pills = _stage(t, 0.30, 0.52, Curves.easeOutBack);
          final shine = _stage(t, 0.50, 0.74, Curves.easeInOut);
          final reveal = _stage(t, 0.42, 0.80, Curves.easeInOutCubic);
          final exit = _stage(t, 0.90, 1.0, Curves.easeIn);

          return Opacity(
            opacity: 1 - exit,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Soft magenta glow behind the mark.
                Container(
                  width: 330,
                  height: 330,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        AppColors.accent.withValues(alpha: 0.30 * glow),
                        AppColors.accent.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 92,
                      height: 92,
                      child: CustomPaint(
                        painter: _MarkPainter(ring: ring, dots: pills, shine: shine),
                      ),
                    ),
                    ClipRect(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        widthFactor: reveal,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 14),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: _LetterReveal(text: 'Hostel Stay', t: t),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// Each letter fades and rises in, one after another.
class _LetterReveal extends StatelessWidget {
  const _LetterReveal({required this.text, required this.t});

  final String text;
  final double t;

  static const _start = 0.46;
  static const _step = 0.028;
  static const _span = 0.16;

  Widget _letter(BuildContext context, String char, int index) {
    final from = _start + index * _step;
    final p = _stage(t, from, from + _span, Curves.easeOut);
    // The font comes from the theme, so the app's own font is used.
    final base = Theme.of(context).textTheme.headlineMedium ?? const TextStyle();
    return Opacity(
      opacity: p,
      child: Transform.translate(
        offset: Offset(0, (1 - p) * 14),
        child: Text(
          char,
          style: base.copyWith(
            fontSize: 34,
            fontWeight: FontWeight.w600,
            letterSpacing: -0.5,
            color: AppColors.primary,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final letters = text.split('');
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < letters.length; i++) _letter(context, letters[i], i),
      ],
    );
  }
}

/// Draws the navy ring with a gap at the top, a light running round it,
/// and two magenta pills in the gap.
class _MarkPainter extends CustomPainter {
  const _MarkPainter({required this.ring, required this.dots, required this.shine});

  /// 0 to 1: how much of the ring is drawn.
  final double ring;

  /// 0 to 1: how tall the two pills are.
  final double dots;

  /// 0 to 1: where the light is on the ring; outside 0 to 1 nothing is drawn.
  final double shine;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.15;
    final center = Offset(size.width / 2, size.height * 0.56);
    final radius = size.width * 0.36;
    const gap = 0.95; // radians left open at the top
    final rect = Rect.fromCircle(center: center, radius: radius);
    const sweep = 2 * math.pi - gap;

    if (ring > 0) {
      // The ring turns into place while it draws.
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate((1 - ring) * -0.9);
      canvas.translate(-center.dx, -center.dy);
      canvas.drawArc(
        rect,
        -math.pi / 2 + gap / 2,
        sweep * ring,
        false,
        Paint()
          ..color = AppColors.primary
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
      canvas.restore();
    }

    if (shine > 0 && shine < 1) {
      // A light that runs once around the ring, brightest in the middle of its trip.
      final fade = 1 - (2 * shine - 1).abs();
      canvas.drawArc(
        rect,
        -math.pi / 2 + gap / 2 + sweep * shine - 0.35,
        0.7,
        false,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.75 * fade)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke * 0.5
          ..strokeCap = StrokeCap.round,
      );
    }

    if (dots > 0) {
      final paint = Paint()..color = AppColors.accent;
      final height = stroke * 1.7 * dots;
      for (final dx in [-radius * 0.28, radius * 0.28]) {
        final pill = Rect.fromCenter(
          center: Offset(center.dx + dx, center.dy - radius - stroke * 0.25),
          width: stroke * 0.8,
          height: height,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(pill, Radius.circular(stroke * 0.4)),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_MarkPainter oldDelegate) =>
      oldDelegate.ring != ring || oldDelegate.dots != dots || oldDelegate.shine != shine;
}
