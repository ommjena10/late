import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palette for the app: deep indigo-navy for primary actions, a vivid magenta
/// accent, violet for depth, and a lavender backdrop.
abstract final class AppColors {
  /// Base colour for screens and pushed routes.
  static const background = Color(0xFFF5F4FA);
  static const surface = Color(0xFFFFFFFF);

  /// Input fields, neutral tiles and muted chips.
  static const field = Color(0xFFF0EFF6);
  static const surfaceMuted = field;
  static const border = Color(0xFFE5E2EE);

  /// Primary actions, selected states and headings.
  static const primary = Color(0xFF1A2550);
  static const primaryDeep = Color(0xFF0C1330);
  static const primaryLight = Color(0xFF3B4C92);
  static const ink = Color(0xFF161B33);
  static const inkMuted = Color(0xFF7E8196);

  /// Magenta accent: prices, favourites, progress and highlights.
  static const accent = Color(0xFFE0579F);
  static const accentSoft = Color(0xFFFCE6F1);

  /// Violet for depth and secondary highlights.
  static const violet = Color(0xFF7C5CEB);
  static const violetSoft = Color(0xFFEEE9FD);
  static const lavender = Color(0xFFEAE5FB);

  static const success = Color(0xFF1E9E6E);
  static const successSoft = Color(0xFFDDF4EA);
  static const warning = Color(0xFFD9822B);
  static const warningSoft = Color(0xFFFCEEDC);
  static const danger = Color(0xFFDD4A4F);
  static const dangerSoft = Color(0xFFFCE6E6);
}

abstract final class AppGradients {
  /// Soft backdrop: near-white at the top, lilac and blue-lilac at the bottom.
  static const backdrop = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      Color(0xFFFAF9FD),
      Color(0xFFF3F0FA),
      Color(0xFFEBDCF3),
      Color(0xFFCBD2F1),
    ],
    stops: [0.0, 0.45, 0.78, 1.0],
  );

  /// Primary buttons and selected chips.
  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primaryLight, AppColors.primary],
  );

  /// Thin accent bars, progress fills and highlights.
  static const accent = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.accent, AppColors.violet],
  );
}

abstract final class AppShadows {
  /// Cards and panels.
  static const card = [
    BoxShadow(color: Color(0x14161B33), blurRadius: 22, offset: Offset(0, 8)),
  ];

  /// Kept for existing screens; same as [card].
  static const soft = card;

  /// Chips, icon buttons and secondary controls.
  static const chip = [
    BoxShadow(color: Color(0x0F161B33), blurRadius: 10, offset: Offset(0, 4)),
  ];

  /// Primary buttons and the selected tab.
  static const lift = [
    BoxShadow(color: Color(0x331A2550), blurRadius: 16, offset: Offset(0, 8)),
  ];
}

abstract final class AppTheme {
  /// [fontFamily] is for tests and screenshots, where Google Fonts cannot be downloaded.
  static ThemeData light({String? fontFamily}) {
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        surface: AppColors.surface,
      ),
      scaffoldBackgroundColor: AppColors.background,
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          for (final platform in TargetPlatform.values)
            platform: const FadeUpwardsPageTransitionsBuilder(),
        },
      ),
    );

    final text = fontFamily == null
        ? GoogleFonts.outfitTextTheme(base.textTheme)
        : base.textTheme.apply(fontFamily: fontFamily);

    return base.copyWith(
      textTheme: text.apply(bodyColor: AppColors.ink, displayColor: AppColors.ink),
    );
  }
}
