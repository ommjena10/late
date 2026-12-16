import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_theme.dart';
import '../widgets/app_widgets.dart';
import '../widgets/common.dart';

/// A person credited on the About page, with the ways to reach them.
class Developer {
  const Developer({
    required this.name,
    required this.role,
    required this.photo,
    required this.photoAspectRatio,
    required this.phone,
    required this.email,
    required this.linkedIn,
  });

  final String name;
  final String role;

  /// Asset path of the photo.
  final String photo;

  /// Width divided by height of [photo], so the photo keeps its proportions.
  final double photoAspectRatio;

  /// Shown as written, e.g. +91 70045 77714. Used for the call button only.
  final String phone;

  /// Used for the email button only.
  final String email;
  final String linkedIn;

  /// The phone number as a tel: link, e.g. tel:+917004577714.
  Uri get callUri => Uri(scheme: 'tel', path: phone.replaceAll(' ', ''));

  /// The email address as a mailto: link.
  Uri get mailUri => Uri(scheme: 'mailto', path: email);

  /// The LinkedIn profile page.
  Uri get linkedInUri => Uri.parse(linkedIn);

  /// Two letters for the fallback picture, e.g. "US" for Utkarsh Sinha.
  String get initials {
    final parts = name.split(' ').where((part) => part.isNotEmpty).toList();
    return parts.take(2).map((part) => part[0].toUpperCase()).join();
  }
}

/// The developers credited in the app, in the order they are shown.
const List<Developer> kDevelopers = [
  Developer(
    name: 'Sujay Jagat',
    role: 'Backend Developer · Java, Spring Boot',
    photo: 'assets/images/developers/sujay_jagat.jpg',
    photoAspectRatio: 800 / 949,
    phone: '+91 70045 77714',
    email: 'sjagat222@gmail.com',
    linkedIn: 'https://www.linkedin.com/in/sujay-jagat-7ab37b32a',
  ),
  Developer(
    name: 'Utkarsh Sinha',
    role: 'Frontend Developer · Flutter, Dart',
    photo: 'assets/images/developers/utkarsh_sinha.jpg',
    photoAspectRatio: 800 / 750,
    phone: '+91 91421 95378',
    email: 'sinhau65@gmail.com',
    linkedIn: 'https://www.linkedin.com/in/utkarshhhsinha/',
  ),
  Developer(
    name: 'Omm Prasad Jena',
    role: 'API Developer · Spring Boot, REST APIs',
    photo: 'assets/images/developers/omm_prasad_jena.jpg',
    photoAspectRatio: 1,
    phone: '+91 90785 42330',
    email: 'ommprasadjena10@gmail.com',
    linkedIn: 'https://www.linkedin.com/in/omm-prasad-jena-9306b63bb?utm_source=share_via&utm_content=profile&utm_medium=member_android',
  ),
];

/// Opened from the question-mark button on the login and profile screens.
///
/// Everything fits on one screen and nothing scrolls, on any phone and with its
/// notch and home-bar areas. Held upright, a short introduction and the three cards
/// stack under the header. Held sideways, the cards sit side by side.
class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      // Dark status-bar icons: the page is white, and the login page above it is not.
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth > constraints.maxHeight;
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _Header(wide: wide),
                    if (!wide) ...[const SizedBox(height: 12), const _Intro()],
                    const SizedBox(height: 16),
                    const SectionTitle('Built by'),
                    const SizedBox(height: 12),
                    Expanded(
                      child: wide ? const _CardsRow() : const _CardsColumn(),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Opens [uri] in the matching app (dialer, mail or browser). Shows a short
/// message when this phone cannot open it.
Future<void> _openInApp(BuildContext context, Uri uri, String what) async {
  bool opened;
  try {
    opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    opened = false;
  }
  if (!opened && context.mounted) {
    showAppMessage(context, 'Could not open $what on this phone');
  }
}

/// Back button, title and the two logos on one line.
class _Header extends StatelessWidget {
  const _Header({required this.wide});

  /// Landscape gives the logos a little more room.
  final bool wide;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleIconButton(
          icon: Icons.arrow_back_ios_new,
          onTap: () => Navigator.of(context).pop(),
        ),
        const SizedBox(width: 14),
        const Expanded(
          child: Text(
            'About',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
        _SoaBadge(size: wide ? 44 : 38),
        const SizedBox(width: 10),
        _IecLogo(width: wide ? 130 : 118),
      ],
    );
  }
}

/// One line about the app, under the header, for portrait.
class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    return const Text(
      'Hostel Stay runs hostel life for students, wardens and staff, in one app.',
      style: TextStyle(fontSize: 13, height: 1.4, color: AppColors.inkMuted),
    );
  }
}

/// The SOA university badge: a round logo.
class _SoaBadge extends StatelessWidget {
  const _SoaBadge({required this.size});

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

/// The IEC logo, black.
class _IecLogo extends StatelessWidget {
  const _IecLogo({required this.width});

  final double width;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/iec_logo_black.png',
      width: width,
      fit: BoxFit.contain,
      semanticLabel: 'Innovation and Entrepreneurship Cell',
      errorBuilder: (context, error, stackTrace) => const Text(
        'IEC',
        style: TextStyle(
          color: AppColors.ink,
          fontSize: 18,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// The three cards stacked, for portrait. Each takes an equal share of the height.
class _CardsColumn extends StatelessWidget {
  const _CardsColumn();

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < kDevelopers.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Expanded(child: DeveloperCard(developer: kDevelopers[i])),
        ],
      ],
    );
  }
}

/// The three cards side by side, for landscape. Each takes an equal share of the width.
class _CardsRow extends StatelessWidget {
  const _CardsRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < kDevelopers.length; i++) ...[
          if (i > 0) const SizedBox(width: 12),
          Expanded(
            child: DeveloperCard(developer: kDevelopers[i], vertical: true),
          ),
        ],
      ],
    );
  }
}

/// A white card with the photo, the name and designation, and three small
/// buttons: call, email and LinkedIn. Phone numbers and email addresses are
/// not shown as text.
class DeveloperCard extends StatelessWidget {
  const DeveloperCard({
    super.key,
    required this.developer,
    this.vertical = false,
  });

  final Developer developer;

  /// Photo on top and details below (landscape), instead of photo beside details.
  final bool vertical;

  Widget _buttons(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _IconButton(
          icon: Icons.call_outlined,
          semanticsLabel: 'Call ${developer.name}',
          onPressed: () =>
              _openInApp(context, developer.callUri, 'the phone app'),
        ),
        const SizedBox(width: 6),
        _IconButton(
          icon: Icons.mail_outline,
          semanticsLabel: 'Email ${developer.name}',
          onPressed: () =>
              _openInApp(context, developer.mailUri, 'the mail app'),
        ),
        const SizedBox(width: 6),
        _IconButton(
          icon: Icons.link,
          semanticsLabel: 'Open ${developer.name} on LinkedIn',
          onPressed: () =>
              _openInApp(context, developer.linkedInUri, 'LinkedIn'),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final decoration = BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(22),
      border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
      boxShadow: AppShadows.card,
    );

    if (vertical) {
      return Container(
        padding: const EdgeInsets.all(12),
        decoration: decoration,
        child: Column(
          children: [
            // The photo takes the space left above the text, keeping its proportions.
            Expanded(
              child: Center(child: _Photo(developer: developer)),
            ),
            const SizedBox(height: 10),
            Text(
              developer.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              developer.role,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 11,
                height: 1.3,
                color: AppColors.inkMuted,
              ),
            ),
            const SizedBox(height: 10),
            _buttons(context),
          ],
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, box) {
        // The photo keeps its proportions. It gets smaller only when the card is short,
        // for example on a small phone.
        final inner = math.max(0.0, box.maxHeight - 28 - 2);
        final photoWidth = math.min(150.0, inner * developer.photoAspectRatio);
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: decoration,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SizedBox(
                width: photoWidth,
                child: _Photo(developer: developer),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          developer.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          developer.role,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.3,
                            color: AppColors.inkMuted,
                          ),
                        ),
                      ],
                    ),
                    _buttons(context),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The photo, with its own proportions and rounded corners.
class _Photo extends StatelessWidget {
  const _Photo({required this.developer});

  final Developer developer;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: developer.photoAspectRatio,
        child: Image.asset(
          developer.photo,
          fit: BoxFit.cover,
          semanticLabel: developer.name,
          errorBuilder: (context, error, stackTrace) => ColoredBox(
            color: AppColors.field,
            child: Center(
              child: Text(
                developer.initials,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A small navy round button with an icon, in the style of the primary buttons.
class _IconButton extends StatelessWidget {
  const _IconButton({
    required this.icon,
    required this.semanticsLabel,
    required this.onPressed,
  });

  final IconData icon;
  final String semanticsLabel;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: semanticsLabel,
      child: PressScale(
        onTap: onPressed,
        child: Container(
          width: 34,
          height: 34,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            gradient: AppGradients.primary,
            shape: BoxShape.circle,
            boxShadow: AppShadows.chip,
          ),
          child: Icon(icon, size: 17, color: Colors.white),
        ),
      ),
    );
  }
}
