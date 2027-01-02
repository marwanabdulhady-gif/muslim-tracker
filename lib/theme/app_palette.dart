import 'package:flutter/material.dart';

/// Coloured light falling on the paper: which colour and how much of it.
@immutable
class PaperTint {
  final Color color;
  final double amount;
  const PaperTint(this.color, this.amount);

  @override
  bool operator ==(Object other) => other is PaperTint && other.color == color && other.amount == amount;

  @override
  int get hashCode => Object.hash(color, amount);
}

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

  /// This paper in the light of [t]. Only the paper changes, never the ink, so
  /// everything stays as easy to read.
  AppPalette under(PaperTint t) {
    Color l(Color c, double a) => Color.lerp(c, t.color, t.amount * a)!;
    return AppPalette(
      paper: l(paper, 0.85),
      ruled: Color.lerp(ruled, Color.lerp(t.color, ink, 0.18), t.amount * 0.35)!,
      margin: margin,
      ink: ink,
      muted: Color.lerp(muted, ink, 0.14)!,
      pen: pen,
      highlighter: highlighter,
      card: l(card, 0.42),
      cardAlt: l(cardAlt, 0.5),
      border: Color.lerp(border, ink, 0.06)!,
      kraft: kraft,
      accent: accent,
      success: success,
      shadow: shadow,
      tapes: tapes,
      heroGradient: heroGradient,
      isKid: isKid,
    );
  }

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
