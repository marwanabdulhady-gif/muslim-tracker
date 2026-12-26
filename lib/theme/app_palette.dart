import 'package:flutter/material.dart';

/// Journal design colors. Read with `context.palette`.
///
/// The app is drawn like a real notebook: cream [paper] with [ruled] lines
/// and a red [margin], fountain-pen [ink], a [pen] color for ticks,
/// [tapes] for washi tape, a [kraft] cover color and a gold [accent] for stamps.
@immutable
class AppPalette extends ThemeExtension<AppPalette> {
  final Color paper; // page background
  final Color ruled; // ruled lines / dots
  final Color margin; // red margin line
  final Color ink; // main handwriting
  final Color muted; // pencil / faded ink
  final Color pen; // accent ink for ticks & highlights
  final Color highlighter; // translucent marker
  final Color card; // paper note on the page
  final Color cardAlt; // slightly darker paper (inputs, tiles)
  final Color border; // pencil outline
  final Color kraft; // cover / ribbon / polaroid back
  final Color accent; // gold stamps
  final Color success;
  final Color shadow;
  final List<Color> tapes;
  final List<Color> heroGradient; // cover strip
  final bool isKid;

  const AppPalette({
    required this.paper,
    required this.ruled,
    required this.margin,
    required this.ink,
    required this.muted,
    required this.pen,
    required this.highlighter,
    required this.card,
    required this.cardAlt,
    required this.border,
    required this.kraft,
    required this.accent,
    required this.success,
    required this.shadow,
    required this.tapes,
    required this.heroGradient,
    this.isKid = false,
  });

  @override
  AppPalette copyWith({
    Color? pen,
    Color? paper,
    Color? ruled,
    Color? ink,
    Color? card,
    Color? cardAlt,
    Color? accent,
    List<Color>? heroGradient,
    bool? isKid,
  }) =>
      AppPalette(
        paper: paper ?? this.paper,
        ruled: ruled ?? this.ruled,
        margin: margin,
        ink: ink ?? this.ink,
        muted: muted,
        pen: pen ?? this.pen,
        highlighter: highlighter,
        card: card ?? this.card,
        cardAlt: cardAlt ?? this.cardAlt,
        border: border,
        kraft: kraft,
        accent: accent ?? this.accent,
        success: success,
        shadow: shadow,
        tapes: tapes,
        heroGradient: heroGradient ?? this.heroGradient,
        isKid: isKid ?? this.isKid,
      );

  @override
  AppPalette lerp(ThemeExtension<AppPalette>? other, double t) {
    if (other is! AppPalette) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppPalette(
      paper: l(paper, other.paper),
      ruled: l(ruled, other.ruled),
      margin: l(margin, other.margin),
      ink: l(ink, other.ink),
      muted: l(muted, other.muted),
      pen: l(pen, other.pen),
      highlighter: l(highlighter, other.highlighter),
      card: l(card, other.card),
      cardAlt: l(cardAlt, other.cardAlt),
      border: l(border, other.border),
      kraft: l(kraft, other.kraft),
      accent: l(accent, other.accent),
      success: l(success, other.success),
      shadow: l(shadow, other.shadow),
      tapes: t < 0.5 ? tapes : other.tapes,
      heroGradient: t < 0.5 ? heroGradient : other.heroGradient,
      isKid: t < 0.5 ? isKid : other.isKid,
    );
  }
}

extension PaletteContext on BuildContext {
  AppPalette get palette => Theme.of(this).extension<AppPalette>()!;
  ColorScheme get colors => Theme.of(this).colorScheme;
  TextTheme get text => Theme.of(this).textTheme;
  bool get isDark => Theme.of(this).brightness == Brightness.dark;
}

/// Choosing an ink that can actually be read on a given surface.
///
/// Written after auditing every screen from onboarding to settings and finding
/// the same mistake in three different places: a colour was picked for text,
/// and separately a colour was picked for the thing the text sits on, and
/// nobody ever checked the two against each other.
///
/// The bottom navigation tabs were the worst of it. Their background is
/// `Color.alphaBlend(tape, card)` — a washi-tape tint over the page's card
/// colour — and their label was a fixed near-black. In light mode that is
/// fine (7.6–12.6:1). In dark mode the blended tape is itself dark, and the
/// three words you use to get anywhere in the app were being drawn at:
///
///     #2B2B2B on #664464  ->  1.74:1
///     #2B2B2B on #4C5242  ->  1.75:1
///     #2B2B2B on #72565E  ->  2.16:1
///
/// WCAG AA wants 4.5:1. They were not dim, they were gone.
///
/// So this picks the ink *from the surface*, the same way [NoteInk] does for
/// paper notes. Given the fifteen tab surfaces the five palettes actually
/// produce, the worst case is now 5.51:1.
class AppInk {
  /// Near-black, for light surfaces. Slightly off pure black so it sits with
  /// the fountain-pen look of the rest of the app rather than punching a hole
  /// in the page.
  static const Color dark = Color(0xFF1A1A1A);

  /// White, for dark surfaces.
  static const Color light = Color(0xFFFFFFFF);

  /// Whichever of [dark] and [light] is legible on [surface].
  ///
  /// The threshold is not the naive 0.5: contrast is not symmetric around mid
  /// grey, and white reaches 4.5:1 on a darker surface than black does. 0.32
  /// is where the two curves cross for AA purposes, so anything lighter than
  /// that gets dark ink and anything darker gets white.
  static Color on(Color surface) =>
      surface.computeLuminance() > 0.32 ? dark : light;

  /// WCAG contrast ratio between two opaque colours, 1.0 to 21.0.
  ///
  /// Kept in the app rather than in the tests alone so a widget can assert its
  /// own legibility in debug builds if it wants to.
  static double contrastRatio(Color a, Color b) {
    final la = a.computeLuminance(), lb = b.computeLuminance();
    final hi = la > lb ? la : lb, lo = la > lb ? lb : la;
    return (hi + 0.05) / (lo + 0.05);
  }
}
