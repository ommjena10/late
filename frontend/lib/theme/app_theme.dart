import 'package:material_ui/material_ui.dart';
import 'package:google_fonts/google_fonts.dart';

/// A clean, mostly white palette: navy for actions, the SOA crimson for alerts,
/// and neutral greys for everything else.
abstract final class AppColors {
  /// Base colour for screens and pushed routes.
  static const background = Color(0xFFFFFFFF);
  static const surface = Color(0xFFFFFFFF);

  /// Input fields, neutral tiles and muted chips.
  static const field = Color(0xFFF3F4F7);
  static const surfaceMuted = field;
  static const border = Color(0xFFE4E7EE);

  /// Primary actions, selected states and headings.
  static const primary = Color(0xFF1A2550);
  static const primaryDeep = Color(0xFF0C1330);
  static const primaryLight = Color(0xFF3B4C92);
  static const ink = Color(0xFF161B33);
  static const inkMuted = Color(0xFF7E8196);

  /// The SOA crimson (from the SOA logo): alerts and important highlights.
  static const accent = Color(0xFFE31D51);
  static const accentSoft = Color(0xFFFCE9EE);

  /// Quiet neutral tints for icon tiles and secondary highlights.
  static const violet = Color(0xFF5B6B8C);
  static const violetSoft = Color(0xFFF1F3F8);
  static const lavender = Color(0xFFEEF1F6);

  static const success = Color(0xFF1E9E6E);
  static const successSoft = Color(0xFFDDF4EA);
  static const warning = Color(0xFFD9822B);
  static const warningSoft = Color(0xFFFCEEDC);
  static const danger = Color(0xFFDD4A4F);
  static const dangerSoft = Color(0xFFFCE6E6);
}

abstract final class AppGradients {
  /// Page backdrop: plain white, with a barely-there grey at the bottom.
  static const backdrop = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFFF7F8FA)],
    stops: [0.0, 0.7, 1.0],
  );

  /// Primary buttons and selected chips.
  static const primary = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [AppColors.primaryLight, AppColors.primary],
  );

  /// Thin bars, progress fills and section titles: navy, to keep the app calm.
  static const accent = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [AppColors.primaryLight, AppColors.primary],
  );

  /// Developer cards on the About page: royal blue.
  static const developer = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0xFF3B6FF0), Color(0xFF1B3B9E)],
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
      textTheme: text.apply(
        bodyColor: AppColors.ink,
        displayColor: AppColors.ink,
      ),
    );
  }
}
