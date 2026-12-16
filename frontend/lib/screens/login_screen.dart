import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../data/mock_store.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/common.dart';
import 'about_screen.dart';
import 'register_screen.dart';

const double _introSeconds = 2.9;
const double _logoSize = 150;
const double _iecWidth = 170;

/// Progress of one stage of the opening, from [start] to [end] seconds, eased by [curve].
double _span(
  double seconds,
  double start,
  double end, [
  Curve curve = Curves.easeOutCubic,
]) {
  final raw = ((seconds - start) / (end - start)).clamp(0.0, 1.0);
  return curve.transform(raw);
}

/// The opening and the sign-in, on one timeline, so the SOA logo never jumps:
///
/// - 0.0 to 1.0 s: the logo pops up in the middle, and the IEC logo fades in.
/// - 1.2 to 1.9 s: the logo rises to its place at the top of the sign-in header.
/// - 1.7 to 2.5 s: the navy header unrolls behind it, like a wave.
/// - 2.1 to 2.6 s: the name and tagline settle under the logo.
/// - 2.3 to 2.9 s: the sign-in form rises into place.
///
/// The IEC logo stays fixed at the bottom centre the whole time.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.playIntro = true, this.onIntroFinished});

  /// False after signing out: the screen then appears in its final state.
  final bool playIntro;
  final VoidCallback? onIntroFinished;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _timeline = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2900),
    value: widget.playIntro ? 0 : 1,
  );
  final _idController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscure = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    if (widget.playIntro) {
      _timeline.forward().then((_) {
        if (mounted) widget.onIntroFinished?.call();
      });
    }
  }

  @override
  void dispose() {
    _timeline.dispose();
    _idController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _chooseRole() async {
    if (_submitting) return;
    final role = await showDialog<UserRole>(
      context: context,
      builder: (context) => const _RolePopup(),
    );
    if (role != null) await _signIn(role);
  }

  Future<void> _signIn(UserRole role) async {
    setState(() => _submitting = true);
    final result = await appStore.signInAsync(
      identifier: _idController.text,
      password: _passwordController.text,
      fallbackRole: role,
    );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!result.ok) {
      _showMessage(result.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      // The layout is fixed to the screen, so the logo does not move when the keyboard opens.
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, box) {
          final size = Size(box.maxWidth, box.maxHeight);
          return AnimatedBuilder(
            animation: _timeline,
            builder: (context, child) =>
                _scene(context, size, _timeline.value * _introSeconds),
          );
        },
      ),
    );
  }

  /// Everything on screen at time [s] of the opening (or at its end, once it has run).
  Widget _scene(BuildContext context, Size size, double s) {
    final media = MediaQuery.of(context);
    final landscape = size.width > size.height;
    final safeTop = media.padding.top;
    final safeBottom = media.padding.bottom;
    final keyboard = media.viewInsets.bottom;

    // Where the logo rests: top centre in portrait, centre of the navy panel in landscape.
    final panelWidth = size.width * 0.42;
    final logoRest = landscape
        ? Offset(panelWidth / 2, size.height * 0.42)
        : Offset(size.width / 2, size.height * 0.2);
    final logoStart = Offset(size.width / 2, size.height / 2);

    final pop = _span(s, 0.0, 1.0, Curves.easeOutBack);
    final appear = _span(s, 0.0, 0.5, Curves.easeOut);
    final rise = _span(s, 1.2, 1.9, Curves.easeInOutCubic);
    final reveal = _span(s, 1.7, 2.5, Curves.easeInOutCubic);
    final words = _span(s, 2.1, 2.6, Curves.easeOut);
    final form = _span(s, 2.3, 2.9, Curves.easeOutCubic);
    final logo = Offset.lerp(logoStart, logoRest, rise)!;

    final titleTop = logoRest.dy + _logoSize / 2 + 14;
    final headerHeight = math.max(size.height * 0.40, titleTop + 82);
    final headerWidth = landscape ? panelWidth : size.width;
    final iecWidth = landscape ? 130.0 : _iecWidth;
    final iecHeight = iecWidth * 284 / 1038;
    final bottomReserve = safeBottom + 14 + iecHeight + 12;

    final header = landscape
        ? Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            child: ClipRect(
              child: Align(
                alignment: Alignment.centerLeft,
                widthFactor: reveal,
                child: SizedBox(
                  width: panelWidth,
                  child: const DecoratedBox(
                    decoration: BoxDecoration(gradient: AppGradients.primary),
                    child: SizedBox.expand(),
                  ),
                ),
              ),
            ),
          )
        : Positioned(
            left: 0,
            right: 0,
            top: 0,
            height: headerHeight,
            child: IgnorePointer(
              child: CustomPaint(painter: _WavePainter(reveal)),
            ),
          );

    final title = Positioned(
      left: 0,
      top: titleTop,
      width: headerWidth,
      child: Opacity(
        opacity: words,
        child: Transform.translate(
          offset: Offset(0, (1 - words) * 12),
          child: Column(
            children: [
              const Text(
                'Hostel Stay',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Hostel management, made simple.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    final badge = Positioned(
      left: logo.dx - _logoSize / 2,
      top: logo.dy - _logoSize / 2,
      width: _logoSize,
      height: _logoSize,
      child: Opacity(
        opacity: appear,
        child: Transform.scale(
          scale: 0.3 + 0.7 * pop,
          child: const _SoaBadge(
            key: ValueKey('intro-soa-logo'),
            size: _logoSize,
          ),
        ),
      ),
    );

    final about = Positioned(
      top: safeTop + 8,
      right: 16,
      child: Opacity(
        opacity: appear,
        child: Tooltip(
          message: 'About',
          child: CircleIconButton(
            icon: Icons.help_outline,
            onTap: () => openPage(context, const AboutScreen()),
          ),
        ),
      ),
    );

    // Fixed at the bottom centre of the white area, in both orientations.
    final iec = Positioned(
      left: landscape ? panelWidth : 0,
      right: 0,
      bottom: safeBottom + 14,
      child: Opacity(
        opacity: appear,
        child: Center(
          child: Image.asset(
            'assets/images/iec_logo_black.png',
            key: const ValueKey('intro-iec-logo'),
            width: iecWidth,
            semanticLabel: 'Innovation and Entrepreneurship Cell',
            errorBuilder: (context, error, stackTrace) => const Text(
              'IEC',
              style: TextStyle(
                color: AppColors.ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ),
    );

    final formBox = Positioned(
      left: landscape ? panelWidth + 28 : 24,
      right: landscape ? 28 : 24,
      top: landscape ? safeTop + 12 : headerHeight + 18,
      bottom: keyboard > 0 ? keyboard + 12 : bottomReserve,
      child: IgnorePointer(
        ignoring: form < 1,
        child: Opacity(
          opacity: form,
          child: Transform.translate(
            offset: Offset(0, (1 - form) * 24),
            child: _formBody(context, landscape),
          ),
        ),
      ),
    );

    // In landscape the sign-up link sits in the navy panel, so the form has room.
    final panelLink = Positioned(
      left: 0,
      width: panelWidth,
      bottom: safeBottom + 24,
      child: Opacity(
        opacity: words,
        child: Center(child: _createAccountLink(context, onNavy: true)),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Light status-bar icons while the navy header is showing.
      value: reveal > 0.5
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Stack(
        children: [
          header,
          title,
          badge,
          about,
          iec,
          formBox,
          if (landscape) panelLink,
        ],
      ),
    );
  }

  /// "New here? Create an account", dark on white or light on the navy panel.
  Widget _createAccountLink(BuildContext context, {required bool onNavy}) {
    return TextButton(
      onPressed: () => openPage(context, const RegisterScreen()),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'New here? ',
              style: TextStyle(
                color: onNavy
                    ? Colors.white.withValues(alpha: 0.8)
                    : AppColors.inkMuted,
              ),
            ),
            TextSpan(
              text: 'Create an account',
              style: TextStyle(
                color: onNavy ? Colors.white : AppColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _formBody(BuildContext context, bool landscape) {
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Welcome back',
            style: TextStyle(
              fontSize: landscape ? 22 : 28,
              fontWeight: FontWeight.w700,
              color: AppColors.ink,
            ),
          ),
          if (!landscape) ...[
            const SizedBox(height: 2),
            const Text(
              'Sign in to continue.',
              style: TextStyle(fontSize: 14, color: AppColors.inkMuted),
            ),
          ],
          SizedBox(height: landscape ? 12 : 18),
          _LoginField(
            label: 'Roll no. or staff ID',
            controller: _idController,
            hint: 'Enter your roll no. or staff ID',
            icon: Icons.badge_outlined,
          ),
          SizedBox(height: landscape ? 10 : 12),
          _LoginField(
            label: 'Password',
            controller: _passwordController,
            hint: 'Enter your password',
            icon: Icons.lock_outline,
            obscure: _obscure,
            action: GestureDetector(
              onTap: () =>
                  _showMessage('Ask the hostel office to reset your password.'),
              child: const Text(
                'Forgot password?',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.accent,
                ),
              ),
            ),
            suffix: IconButton(
              tooltip: _obscure ? 'Show password' : 'Hide password',
              icon: Icon(
                _obscure
                    ? Icons.visibility_outlined
                    : Icons.visibility_off_outlined,
                color: AppColors.inkMuted,
              ),
              onPressed: () => setState(() => _obscure = !_obscure),
            ),
          ),
          SizedBox(height: landscape ? 12 : 18),
          PrimaryButton(
            label: _submitting ? 'Signing in...' : 'Sign in as',
            icon: Icons.login,
            onPressed: _submitting ? null : _chooseRole,
          ),
          if (!landscape) ...[
            const SizedBox(height: 4),
            Center(child: _createAccountLink(context, onNavy: false)),
          ],
        ],
      ),
    );
  }
}

/// A label, an optional action beside it, and a text field.
class _LoginField extends StatelessWidget {
  const _LoginField({
    required this.label,
    required this.controller,
    required this.hint,
    required this.icon,
    this.obscure = false,
    this.suffix,
    this.action,
  });

  final String label;
  final TextEditingController controller;
  final String hint;
  final IconData icon;
  final bool obscure;
  final Widget? suffix;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppColors.inkMuted,
                ),
              ),
            ),
            ?action,
          ],
        ),
        const SizedBox(height: 6),
        AppTextField(
          controller: controller,
          hint: hint,
          icon: icon,
          obscure: obscure,
          suffix: suffix,
          fill: AppColors.field,
        ),
      ],
    );
  }
}

/// The popup that asks which role to sign in as. Students are not offered for now.
class _RolePopup extends StatelessWidget {
  const _RolePopup();

  static const List<UserRole> _roles = [
    UserRole.coordinator,
    UserRole.admin,
    UserRole.warden,
    UserRole.guard,
    UserRole.superAdmin,
  ];

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.surface,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Sign in as',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              const Text(
                'Choose the role for this sign-in.',
                style: TextStyle(fontSize: 14, color: AppColors.inkMuted),
              ),
              const SizedBox(height: 18),
              for (final role in _roles) ...[
                _RoleOption(
                  role: role,
                  onTap: () => Navigator.of(context).pop(role),
                ),
                const SizedBox(height: 10),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleOption extends StatelessWidget {
  const _RoleOption({required this.role, required this.onTap});

  final UserRole role;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return PressScale(
      onTap: onTap,
      child: AppCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconThumb(icon: _roleIcon(role), size: 44),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    role.shortLabel,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _roleDescription(role),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: AppColors.inkMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: AppColors.inkMuted),
          ],
        ),
      ),
    );
  }
}

IconData _roleIcon(UserRole role) => switch (role) {
  UserRole.coordinator => Icons.groups_2_outlined,
  UserRole.admin => Icons.school_outlined,
  UserRole.warden => Icons.apartment_outlined,
  UserRole.guard => Icons.shield_outlined,
  UserRole.superAdmin => Icons.admin_panel_settings_outlined,
  UserRole.student => Icons.person_outline,
};

String _roleDescription(UserRole role) => switch (role) {
  UserRole.coordinator => 'Club and event requests for your hostel',
  UserRole.admin => 'Late-entry approvals, registrations and reports',
  UserRole.warden => 'Attendance, students and hostel oversight',
  UserRole.guard => 'Gate scans and entry and exit logs',
  UserRole.superAdmin => 'Users, approvals and audit logs',
  UserRole.student => 'Student dashboard',
};

/// The navy header. It unrolls from the top with a gently curved bottom edge.
class _WavePainter extends CustomPainter {
  const _WavePainter(this.progress);

  /// 0 hides the header, 1 shows it in full.
  final double progress;

  static const double _curve = 28;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0) return;
    final depth = progress * (size.height - _curve);
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, depth)
      ..quadraticBezierTo(size.width / 2, depth + 2 * _curve, 0, depth)
      ..close();
    canvas.drawPath(
      path,
      Paint()..shader = AppGradients.primary.createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(_WavePainter oldDelegate) =>
      oldDelegate.progress != progress;
}

/// The SOA university badge: a round logo, clipped to a circle.
class _SoaBadge extends StatelessWidget {
  const _SoaBadge({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        boxShadow: AppShadows.card,
      ),
      child: ClipOval(
        child: Image.asset(
          'assets/images/soa_logo.jpg',
          fit: BoxFit.cover,
          semanticLabel: 'Siksha O Anusandhan',
          errorBuilder: (context, error, stackTrace) =>
              const ColoredBox(color: Colors.white),
        ),
      ),
    );
  }
}
