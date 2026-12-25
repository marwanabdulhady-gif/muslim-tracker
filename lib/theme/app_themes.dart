import 'package:flutter/material.dart';
import '../logic/seasonal_resolver.dart';
import '../models/user_role.dart';
import 'app_palette.dart';
import 'app_tokens.dart';
import 'seasonal_palettes.dart';

/// Journal-style themes.
///
/// A mix of three notebook types:
///  • lined notebook – cream paper, ruled lines, red margin
///  • bullet journal – dot grids, bullet symbols, habit grids
///  • vintage planner – kraft cover, ribbon bookmark, gold stamps
///
/// Handwriting is used almost everywhere: Aref Ruqaa (the everyday
/// Arabic hand) for headings and Marhey for body text in Arabic;
/// Caveat / Kalam for English.
class AppThemes {
  static ThemeData getTheme(
    UserRole role, {
    Brightness brightness = Brightness.light,
    SeasonalEvent season = SeasonalEvent.none,
    SeasonalPhase? phase,
    String lang = 'ar',
  }) {
    final dark = brightness == Brightness.dark && role != UserRole.child;
    var spec = switch (role) {
      UserRole.adultMale => dark ? _maleDark : _maleLight,
      UserRole.adultFemale => dark ? _femaleDark : _femaleLight,
      UserRole.child => _kid,
    };
    // Seasonal dress keeps the notebook identity while harmonizing surfaces,
    // cover gradient, decorative accent, and WCAG AA readable pen ink.
    if (season != SeasonalEvent.none && role != UserRole.child) {
      final dress = SeasonalDress.of(season, dark ? Brightness.dark : Brightness.light);
      spec = spec.copyWith(
        paper: dress.paper,
        ruled: dress.ruled,
        card: dress.card,
        cardAlt: dress.cardAlt,
        ink: dress.ink,
        pen: dress.pen,
        accent: dress.accent,
        heroGradient: dress.heroGradient,
      );
    }
    return _build(
      spec,
      dark ? Brightness.dark : Brightness.light,
      lang,
      season: season,
      phase: phase,
    );
  }

  // ---------------- Paper specs ----------------
  // muted is small-print ink, so it is held to WCAG AA (>= 4.5:1) on paper,
  // card and cardAlt in every palette and seasonal dress — the light
  // palettes used to sit at 3.3-3.8:1. test/a11y_deep_test.dart pins it.

  static const _maleLight = AppPalette(
    paper: Color(0xFFFBF6EA),
    ruled: Color(0xFFCADAE6),
    margin: Color(0xFFE59A9A),
    ink: Color(0xFF22324A),
    muted: Color(0xFF606774),
    pen: Color(0xFF1E6B57),
    highlighter: Color(0x66FFE066),
    card: Color(0xFFFFFDF7),
    cardAlt: Color(0xFFF4EEDF),
    border: Color(0xFFB9B2A2),
    kraft: Color(0xFFB98B5E),
    accent: Color(0xFFC59A2A),
    success: Color(0xFF2E8B57),
    shadow: Color(0x22553F1E),
    tapes: [Color(0xCC9ED2C6), Color(0xCCF2C78B), Color(0xCCB9C7E8), Color(0xCCE8B4B8)],
    heroGradient: [Color(0xFF6E4B2E), Color(0xFF8A603B), Color(0xFFA8784A)],
  );

  static const _maleDark = AppPalette(
    paper: Color(0xFF1C1A16),
    ruled: Color(0xFF2E3A3F),
    margin: Color(0xFF7A3F3F),
    ink: Color(0xFFEDE4D0),
    muted: Color(0xFFA59E8C),
    pen: Color(0xFF5CC9A7),
    highlighter: Color(0x55E8C547),
    card: Color(0xFF26231D),
    cardAlt: Color(0xFF2F2B24),
    border: Color(0xFF5A5446),
    kraft: Color(0xFF6B4D33),
    accent: Color(0xFFE2BC52),
    success: Color(0xFF5CC9A7),
    shadow: Color(0x66000000),
    tapes: [Color(0x995E9C8F), Color(0x99B08D55), Color(0x99707FA8), Color(0x99A86F75)],
    heroGradient: [Color(0xFF2A1E14), Color(0xFF3D2B1C), Color(0xFF4F3824)],
  );

  static const _femaleLight = AppPalette(
    paper: Color(0xFFFCF4EF),
    ruled: Color(0xFFE6CFD6),
    margin: Color(0xFFE59AAE),
    ink: Color(0xFF3B2233),
    muted: Color(0xFF74626C),
    pen: Color(0xFF9E3F68),
    highlighter: Color(0x66FFB3CF),
    card: Color(0xFFFFFBF8),
    cardAlt: Color(0xFFF6EAE6),
    border: Color(0xFFC2AEB0),
    kraft: Color(0xFFC09477),
    accent: Color(0xFFC8973C),
    success: Color(0xFF2E8B57),
    shadow: Color(0x225E2240),
    tapes: [Color(0xCCF4B6C8), Color(0xCCD7C3EC), Color(0xCCF6D59B), Color(0xCCB5DCCF)],
    heroGradient: [Color(0xFF6B3A4A), Color(0xFF8A4E60), Color(0xFFA86478)],
  );

  static const _femaleDark = AppPalette(
    paper: Color(0xFF1E171A),
    ruled: Color(0xFF3A2C33),
    margin: Color(0xFF7E3E52),
    ink: Color(0xFFF3E4EA),
    muted: Color(0xFFB098A2),
    pen: Color(0xFFEB8FB4),
    highlighter: Color(0x55F07AA8),
    card: Color(0xFF281F23),
    cardAlt: Color(0xFF32272C),
    border: Color(0xFF5E4B53),
    kraft: Color(0xFF6E4B4E),
    accent: Color(0xFFE5C06A),
    success: Color(0xFF5CC9A7),
    shadow: Color(0x66000000),
    tapes: [Color(0x99A86A80), Color(0x998C79A8), Color(0x99B0925B), Color(0x99689C8E)],
    heroGradient: [Color(0xFF2E1820), Color(0xFF42232F), Color(0xFF55303E)],
  );

  static const _kid = AppPalette(
    paper: Color(0xFFFFFCF2),
    ruled: Color(0xFFBFDDF2),
    margin: Color(0xFFFF9C9C),
    ink: Color(0xFF263159),
    muted: Color(0xFF5F657F),
    pen: Color(0xFF2BA84A),
    highlighter: Color(0x77FFE45C),
    card: Color(0xFFFFFFFF),
    cardAlt: Color(0xFFF3F6FF),
    border: Color(0xFFB7BEDA),
    kraft: Color(0xFFF2A65A),
    accent: Color(0xFFF5A524),
    success: Color(0xFF2BA84A),
    shadow: Color(0x22263159),
    tapes: [Color(0xCCFF8FAB), Color(0xCC7FD1FF), Color(0xCCB4F08A), Color(0xCCFFD45C)],
    heroGradient: [Color(0xFF3FB6A8), Color(0xFF5B8DEF), Color(0xFF9B6CF0)],
    isKid: true,
  );

  // ---------------- Fonts ----------------

  static TextStyle _hand(String family, TextStyle base, FontWeight w, List<String> fallback) {
    final TextStyle s = base.copyWith(
      fontFamily: switch (family) {
        'ruqaa' => 'Aref Ruqaa',
        'marhey' => 'Marhey',
        'caveat' => 'Caveat',
        'kalam' => 'Kalam',
        'patrick' => 'Patrick Hand',
        _ => base.fontFamily,
      },
      fontWeight: w,
    );
    return s.copyWith(fontFamilyFallback: fallback);
  }

  static TextTheme _textTheme(TextTheme base, AppPalette p, String lang) {
    final ar = lang == 'ar';
    // Cross-script fallbacks so mixed-language text renders in handwriting too.
    final fbHead = [ar ? 'Caveat' : 'Aref Ruqaa'];
    final fbBody = [ar ? 'Kalam' : 'Marhey'];
    final head = p.isKid ? 'marhey' : (ar ? 'ruqaa' : 'caveat');
    final body = p.isKid ? (ar ? 'marhey' : 'patrick') : (ar ? 'marhey' : 'kalam');
    // Caveat runs small; Ruqaa sits a bit low — nudge sizes.
    final headScale = head == 'caveat' ? 1.25 : (head == 'ruqaa' ? 1.22 : 1.0);

    TextStyle h(TextStyle? s, FontWeight w) =>
        _hand(head, s!.copyWith(fontSize: ((s.fontSize ?? 14.0) * headScale).toDouble(), height: 1.25), w, fbHead);
    // Grandmother test: never ship body copy smaller than these floors.
    TextStyle b(TextStyle? s, FontWeight w, double minSize) {
      final raw = s?.fontSize ?? minSize;
      return _hand(body, s!.copyWith(fontSize: raw < minSize ? minSize : raw, height: 1.45), w, fbBody);
    }

    return TextTheme(
      displayLarge: h(base.displayLarge, FontWeight.w700),
      displayMedium: h(base.displayMedium, FontWeight.w700),
      displaySmall: h(base.displaySmall, FontWeight.w700),
      headlineLarge: h(base.headlineLarge, FontWeight.w700),
      headlineMedium: h(base.headlineMedium, FontWeight.w700),
      headlineSmall: h(base.headlineSmall, FontWeight.w700),
      titleLarge: h(base.titleLarge, FontWeight.w700),
      titleMedium: h(base.titleMedium, FontWeight.w700),
      titleSmall: b(base.titleSmall, FontWeight.w600, 14),
      bodyLarge: b(base.bodyLarge, FontWeight.w400, 16),
      bodyMedium: b(base.bodyMedium, FontWeight.w400, 15),
      bodySmall: b(base.bodySmall, FontWeight.w400, 13),
      labelLarge: b(base.labelLarge, FontWeight.w600, 14),
      labelMedium: b(base.labelMedium, FontWeight.w500, 13),
      labelSmall: b(base.labelSmall, FontWeight.w500, 12),
    ).apply(bodyColor: p.ink, displayColor: p.ink);
  }

  /// Honour the OS "bold text" accessibility setting.
  ///
  /// Flutter exposes it as [MediaQueryData.boldText] but does not apply it
  /// to Material text themes, so without this the setting did nothing in
  /// the app. Every style steps up two weights (capped at w900); sizes are
  /// untouched, so the 2.0 text-scale layouts keep their geometry.
  static ThemeData withBoldText(ThemeData theme, {required bool bold}) {
    if (!bold) return theme;
    TextStyle? bump(TextStyle? s) {
      if (s == null) return null;
      final w = (s.fontWeight ?? FontWeight.w400).value + 200;
      return s.copyWith(
          fontWeight: FontWeight.values[(w ~/ 100 - 1).clamp(0, 8)]);
    }

    final t = theme.textTheme;
    return theme.copyWith(
      textTheme: TextTheme(
        displayLarge: bump(t.displayLarge),
        displayMedium: bump(t.displayMedium),
        displaySmall: bump(t.displaySmall),
        headlineLarge: bump(t.headlineLarge),
        headlineMedium: bump(t.headlineMedium),
        headlineSmall: bump(t.headlineSmall),
        titleLarge: bump(t.titleLarge),
        titleMedium: bump(t.titleMedium),
        titleSmall: bump(t.titleSmall),
        bodyLarge: bump(t.bodyLarge),
        bodyMedium: bump(t.bodyMedium),
        bodySmall: bump(t.bodySmall),
        labelLarge: bump(t.labelLarge),
        labelMedium: bump(t.labelMedium),
        labelSmall: bump(t.labelSmall),
      ),
    );
  }

  // ---------------- Builder ----------------

  static ThemeData _build(
    AppPalette p,
    Brightness b,
    String lang, {
    SeasonalEvent season = SeasonalEvent.none,
    SeasonalPhase? phase,
  }) {
    final scheme = ColorScheme.fromSeed(
      seedColor: p.pen,
      brightness: b,
      primary: p.pen,
      secondary: p.accent,
      surface: p.card,
      onSurface: p.ink,
    );
    final base = ThemeData(brightness: b).textTheme;
    final textTheme = _textTheme(base, p, lang);
    final dress = SeasonalDress.of(season, b);
    final decor = SeasonalDecor(
      event: season,
      ornament: dress.ornament,
      glow: dress.glow,
      accent: dress.accent,
      isSeasonal: season != SeasonalEvent.none,
      isArafah: phase?.isArafah ?? false,
      tashreeqDay: phase?.tashreeqDay ?? false,
    );

    return ThemeData(
      useMaterial3: true,
      brightness: b,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.paper,
      textTheme: textTheme,
      extensions: [p, decor],
      splashFactory: InkRipple.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PageTurnTransitionsBuilder(),
          TargetPlatform.iOS: PageTurnTransitionsBuilder(),
          TargetPlatform.linux: PageTurnTransitionsBuilder(),
          TargetPlatform.macOS: PageTurnTransitionsBuilder(),
          TargetPlatform.windows: PageTurnTransitionsBuilder(),
          TargetPlatform.fuchsia: PageTurnTransitionsBuilder(),
        },
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        hintStyle: textTheme.bodyMedium?.copyWith(color: p.muted),
        labelStyle: textTheme.bodyMedium?.copyWith(color: p.muted),
        // Writing on the line, like in a notebook.
        border: UnderlineInputBorder(borderSide: BorderSide(color: p.ruled, width: 1.4)),
        enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: p.ruled, width: 1.4)),
        focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: p.pen, width: 2)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.ink,
          foregroundColor: p.paper,
          // Grandmother test: every filled button ≥48dp tall.
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
          textStyle: textTheme.titleMedium,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.pen,
          minimumSize: const Size(64, 48),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          side: BorderSide(color: p.border),
          textStyle: textTheme.titleSmall,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.pen,
          minimumSize: const Size(48, 48),
          textStyle: textTheme.titleSmall?.copyWith(fontSize: (textTheme.titleSmall?.fontSize ?? 14.0) + 1.0),
        ),
      ),
      sliderTheme: SliderThemeData(
        trackHeight: 4,
        activeTrackColor: p.pen,
        inactiveTrackColor: p.ruled,
        thumbColor: p.pen,
        overlayColor: p.pen.withValues(alpha: 0.12),
        showValueIndicator: ShowValueIndicator.onDrag,
        valueIndicatorColor: p.ink,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: p.border,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: textTheme.titleLarge,
        contentTextStyle: textTheme.bodyMedium,
      ),
      datePickerTheme: DatePickerThemeData(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        headerBackgroundColor: p.kraft,
        headerForegroundColor: Colors.white,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.ink,
        // Bigger line so the undo word is easy to hit and read.
        contentTextStyle: textTheme.bodyLarge?.copyWith(color: p.paper),
        insetPadding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      ),
      dividerTheme: DividerThemeData(color: p.ruled, space: 24),
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.transparent,
        surfaceTintColor: Colors.transparent,
        foregroundColor: p.ink,
        elevation: 0,
        titleTextStyle: textTheme.headlineSmall,
      ),
      iconTheme: IconThemeData(color: p.ink),
    );
  }
}

/// Route transition that looks like turning a notebook page.
class PageTurnTransitionsBuilder extends PageTransitionsBuilder {
  const PageTurnTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return PageTurn(animation: animation, child: child);
  }
}

/// Rotates [child] around its leading edge in 3D, like a page being turned in.
class PageTurn extends StatelessWidget {
  final Animation<double> animation;
  final Widget child;
  const PageTurn({super.key, required this.animation, required this.child});

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final curved = CurvedAnimation(parent: animation, curve: AppMotion.emphasized);
    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final t = curved.value;
        final angle = (1 - t) * (rtl ? -1.2 : 1.2);
        return Transform(
          alignment: rtl ? Alignment.centerRight : Alignment.centerLeft,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0012)
            ..rotateY(angle),
          child: Stack(
            children: [
              child!,
              // page shading while turning
              IgnorePointer(
                child: Container(color: Colors.black.withValues(alpha: (1 - t) * 0.25)),
              ),
            ],
          ),
        );
      },
    );
  }
}
