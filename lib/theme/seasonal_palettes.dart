import 'package:flutter/material.dart';

import '../logic/seasonal_resolver.dart';

/// Seasonal dress for the notebook — palettes and ornaments, drawn in code
/// (no image assets). Each season has a light and a dark variant that keep
/// the paper identity: cream by day, deep night by evening.
///
/// [pen] is used for readable text, icons, and progress rings and is tuned to
/// maintain WCAG AA contrast (≥4.5:1) against [paper] in both light and dark
/// modes. [accent] is reserved for decorative gold stamps, glows, and motifs.
@immutable
class SeasonalDress {
  const SeasonalDress({
    required this.event,
    required this.paper,
    required this.ruled,
    required this.card,
    required this.cardAlt,
    required this.ink,
    required this.pen,
    required this.accent,
    required this.glow,
    required this.heroGradient,
    required this.ornament,
  });

  final SeasonalEvent event;

  /// Page background for this season.
  final Color paper;

  /// Ruled notebook lines tinted to harmonize with [paper].
  final Color ruled;

  /// Primary note/card surface.
  final Color card;

  /// Secondary input/tile surface.
  final Color cardAlt;

  /// Main handwriting colour.
  final Color ink;

  /// High-contrast interactive/link/ring ink (WCAG AA ≥4.5:1 on [paper]).
  final Color pen;

  /// Gold / festive accent (stamps, glows, decorative highlights).
  final Color accent;

  /// Soft glow behind ornaments (lanterns, crescent).
  final Color glow;

  /// Cover-strip gradient.
  final List<Color> heroGradient;

  /// Which ornament to draw on the hero / banners.
  final SeasonalOrnament ornament;

  static const SeasonalDress none = SeasonalDress(
    event: SeasonalEvent.none,
    paper: Color(0xFFFFF8EC),
    ruled: Color(0xFFCADAE6),
    card: Color(0xFFFFFDF7),
    cardAlt: Color(0xFFF4EEDF),
    ink: Color(0xFF2E2614),
    pen: Color(0xFF1E6B57),
    accent: Color(0xFFF5A524),
    glow: Color(0x22F5A524),
    heroGradient: [Color(0xFF3FB6A8), Color(0xFF5B8DEF), Color(0xFF9B6CF0)],
    ornament: SeasonalOrnament.none,
  );

  /// Dress for [event] under [brightness]. Falls back to the plain notebook.
  static SeasonalDress of(SeasonalEvent event, Brightness brightness) {
    final dark = brightness == Brightness.dark;
    switch (event) {
      case SeasonalEvent.none:
        return dark
            ? const SeasonalDress(
                event: SeasonalEvent.none,
                paper: Color(0xFF1A1610),
                ruled: Color(0xFF2E3A3F),
                card: Color(0xFF26231D),
                cardAlt: Color(0xFF2F2B24),
                ink: Color(0xFFF3EAD8),
                pen: Color(0xFF5CC9A7),
                accent: Color(0xFFF5A524),
                glow: Color(0x33F5A524),
                heroGradient: [Color(0xFF2A4A5A), Color(0xFF3D5A9E), Color(0xFF6B5BB5)],
                ornament: SeasonalOrnament.none,
              )
            : none;

      case SeasonalEvent.ramadan:
      case SeasonalEvent.lastTenNights:
        // Night indigo + lantern gold. The last ten dial the glow up.
        final glowBoost = event == SeasonalEvent.lastTenNights;
        return SeasonalDress(
          event: event,
          paper: dark ? const Color(0xFF12102A) : const Color(0xFFFDF6E7),
          ruled: dark ? const Color(0xFF26224D) : const Color(0xFFD9D0E8),
          card: dark ? const Color(0xFF1B173B) : const Color(0xFFFFFCF5),
          cardAlt: dark ? const Color(0xFF24204D) : const Color(0xFFF3ECFA),
          ink: dark ? const Color(0xFFF5EFE0) : const Color(0xFF1E1B33),
          // Deep royal indigo by day (8.28:1 / 10.47:1), warm gold by night (10.15:1 / 12.85:1).
          pen: dark
              ? (glowBoost ? const Color(0xFFFFD166) : const Color(0xFFE9B949))
              : (glowBoost ? const Color(0xFF3B2F78) : const Color(0xFF4A3D8F)),
          accent: glowBoost ? const Color(0xFFFFD166) : const Color(0xFFE9B949),
          glow: glowBoost ? const Color(0x55FFD166) : const Color(0x33E9B949),
          heroGradient: dark
              ? const [Color(0xFF1B1740), Color(0xFF2E2566), Color(0xFF4A3D8F)]
              : const [Color(0xFF2D2A5E), Color(0xFF4A4390), Color(0xFF7B6FC0)],
          ornament: glowBoost
              ? SeasonalOrnament.lanterns
              : SeasonalOrnament.crescentStars,
        );

      case SeasonalEvent.eidFitr:
        return SeasonalDress(
          event: event,
          paper: dark ? const Color(0xFF0F1F1A) : const Color(0xFFF2F9F1),
          ruled: dark ? const Color(0xFF1F3B32) : const Color(0xFFC8E0D1),
          card: dark ? const Color(0xFF162C25) : const Color(0xFFFAFEFA),
          cardAlt: dark ? const Color(0xFF1E3930) : const Color(0xFFE8F4EA),
          ink: dark ? const Color(0xFFEAF5EA) : const Color(0xFF143325),
          // Deep emerald by day (6.01:1), festive gold by night (7.05:1).
          pen: dark ? const Color(0xFFC9A227) : const Color(0xFF1B6B4F),
          accent: const Color(0xFFC9A227),
          glow: const Color(0x33C9A227),
          heroGradient: dark
              ? const [Color(0xFF0E2B22), Color(0xFF1A4436), Color(0xFF2D6B52)]
              : const [Color(0xFF1B7A5A), Color(0xFF2FA07A), Color(0xFF6FCFA5)],
          ornament: SeasonalOrnament.eidFitr,
        );

      case SeasonalEvent.dhulHijjah:
        return SeasonalDress(
          event: event,
          paper: dark ? const Color(0xFF1A140C) : const Color(0xFFFBF3E4),
          ruled: dark ? const Color(0xFF33281A) : const Color(0xFFE2D3B8),
          card: dark ? const Color(0xFF241C11) : const Color(0xFFFFFBF2),
          cardAlt: dark ? const Color(0xFF2E2417) : const Color(0xFFF3E8D3),
          ink: dark ? const Color(0xFFF6EBD8) : const Color(0xFF2C2114),
          // Deep ochre by day (5.57:1), bright warm gold by night (9.56:1).
          pen: dark ? const Color(0xFFE5B454) : const Color(0xFF8A5610),
          accent: dark ? const Color(0xFFE5B454) : const Color(0xFFB7791F),
          glow: const Color(0x33B7791F),
          heroGradient: dark
              ? const [Color(0xFF2A1E10), Color(0xFF4A3418), Color(0xFF7A5A28)]
              : const [Color(0xFF8B6914), Color(0xFFB7791F), Color(0xFFD4A843)],
          ornament: SeasonalOrnament.dhulHijjah,
        );

      case SeasonalEvent.eidAdha:
        return SeasonalDress(
          event: event,
          paper: dark ? const Color(0xFF14100C) : const Color(0xFFFAF4EA),
          ruled: dark ? const Color(0xFF2E241C) : const Color(0xFFE0D1BF),
          card: dark ? const Color(0xFF1E1812) : const Color(0xFFFFFBF5),
          cardAlt: dark ? const Color(0xFF292018) : const Color(0xFFF2E7D8),
          ink: dark ? const Color(0xFFF5ECDC) : const Color(0xFF2A2118),
          // Deep terracotta by day (6.16:1), warm amber by night (8.81:1).
          pen: dark ? const Color(0xFFE9A258) : const Color(0xFF8E4914),
          accent: dark ? const Color(0xFFE9A258) : const Color(0xFFC97B2A),
          glow: const Color(0x33C97B2A),
          heroGradient: dark
              ? const [Color(0xFF241810), Color(0xFF3E2A16), Color(0xFF6B4420)]
              : const [Color(0xFF9C5A1E), Color(0xFFC97B2A), Color(0xFFE8A860)],
          ornament: SeasonalOrnament.eidAdha,
        );

      case SeasonalEvent.muharram:
        // Fresh Hijri year — sage green + soft silver-green.
        return SeasonalDress(
          event: event,
          paper: dark ? const Color(0xFF121812) : const Color(0xFFF3F6F0),
          ruled: dark ? const Color(0xFF243028) : const Color(0xFFC9D6C6),
          card: dark ? const Color(0xFF1A221B) : const Color(0xFFFBFDF9),
          cardAlt: dark ? const Color(0xFF222C23) : const Color(0xFFE8EFE6),
          ink: dark ? const Color(0xFFEAF2EA) : const Color(0xFF1C2B21),
          pen: dark ? const Color(0xFF7DCAA8) : const Color(0xFF1A5C40),
          accent: dark ? const Color(0xFF9EDCBE) : const Color(0xFF1A5C40),
          glow: const Color(0x331A5C40),
          heroGradient: dark
              ? const [Color(0xFF12241C), Color(0xFF1B4436), Color(0xFF2D6B52)]
              : const [Color(0xFF2F6B4F), Color(0xFF4A9B72), Color(0xFF7FC9A0)],
          ornament: SeasonalOrnament.muharram,
        );

      case SeasonalEvent.israMiraj:
        // Night sky — deep indigo + star silver.
        return SeasonalDress(
          event: event,
          paper: dark ? const Color(0xFF0F1224) : const Color(0xFFF0F2FA),
          ruled: dark ? const Color(0xFF232748) : const Color(0xFFCFD4EC),
          card: dark ? const Color(0xFF171A33) : const Color(0xFFFAFBFF),
          cardAlt: dark ? const Color(0xFF1E2240) : const Color(0xFFE4E7F7),
          ink: dark ? const Color(0xFFE8EAF8) : const Color(0xFF171A2E),
          pen: dark ? const Color(0xFF9BA0F0) : const Color(0xFF3D3F8F),
          accent: dark ? const Color(0xFFC5C8FA) : const Color(0xFF3D3F8F),
          glow: const Color(0x333D3F8F),
          heroGradient: dark
              ? const [Color(0xFF12152E), Color(0xFF252A5C), Color(0xFF3D3F8F)]
              : const [Color(0xFF3A3D8A), Color(0xFF5B5FB8), Color(0xFF8B8FD4)],
          ornament: SeasonalOrnament.israMiraj,
        );
    }
  }
}

/// How strongly the ornament should glow / fill (0..1) for this phase.
/// Pure function so tests can pin the curve without painting.
double seasonalIntensity(SeasonalEvent event, SeasonalPhase? phase) {
  double clamp01(num v) => v.toDouble().clamp(0.0, 1.0).toDouble();
  switch (event) {
    case SeasonalEvent.none:
      return 0;
    case SeasonalEvent.ramadan:
      final d = (phase?.ramadanDay ?? 1).clamp(1, 20).toInt();
      return clamp01(0.35 + (d / 20) * 0.5);
    case SeasonalEvent.lastTenNights:
      final n = (phase?.lastTenNight ?? 21).clamp(21, 30).toInt();
      var v = 0.7 + ((n - 21) / 9) * 0.25;
      if (phase?.oddNight == true) v += 0.15;
      return clamp01(v);
    case SeasonalEvent.eidFitr:
    case SeasonalEvent.eidAdha:
      return 0.9;
    case SeasonalEvent.dhulHijjah:
      final d = (phase?.hijriDay ?? 1).clamp(1, 9).toInt();
      return clamp01(0.4 + d / 9 * 0.5 + (phase?.isArafah == true ? 0.1 : 0.0));
    case SeasonalEvent.muharram:
      final d = (phase?.hijriDay ?? 1).clamp(1, 10).toInt();
      final v = 0.9 - (d - 1) * 0.05;
      return v.clamp(0.4, 1.0).toDouble();
    case SeasonalEvent.israMiraj:
      return 1.0;
  }
}

/// Which ornament to draw. All vector / CustomPainter — no image assets.
enum SeasonalOrnament {
  none,
  crescentStars, // Ramadan nights
  lanterns, // last ten / Ramadan hero
  eidFitr, // crescent + geometric border
  dhulHijjah, // simple geometric border + Arafah mark
  eidAdha, // geometric + Tashreeq ticks
  muharram, // crescent + new-year spark
  israMiraj, // night sky + mi‘raj arc
}

/// Theme extension so widgets can read the season without depending on
/// where it comes from (same pattern as if12is SeasonalDecor).
@immutable
class SeasonalDecor extends ThemeExtension<SeasonalDecor> {
  const SeasonalDecor({
    required this.event,
    required this.ornament,
    required this.glow,
    required this.accent,
    required this.isSeasonal,
    this.isArafah = false,
    this.tashreeqDay = false,
    this.intensity = 0,
    this.oddNight = false,
  });

  final SeasonalEvent event;
  final SeasonalOrnament ornament;
  final Color glow;
  final Color accent;
  final bool isSeasonal;
  final bool isArafah;
  final bool tashreeqDay;

  /// 0..1 — how far into the season we are (lanterns light up, stars multiply).
  final double intensity;

  /// Odd night of the last ten — ornaments glow a little brighter.
  final bool oddNight;

  static const plain = SeasonalDecor(
    event: SeasonalEvent.none,
    ornament: SeasonalOrnament.none,
    glow: Color(0x00000000),
    accent: Color(0xFFF5A524),
    isSeasonal: false,
  );

  static SeasonalDecor of(BuildContext context) {
    final ext = Theme.of(context).extension<SeasonalDecor>();
    assert(ext != null, 'SeasonalDecor missing — build theme via AppThemes.');
    return ext!;
  }

  @override
  SeasonalDecor copyWith({
    SeasonalEvent? event,
    SeasonalOrnament? ornament,
    Color? glow,
    Color? accent,
    bool? isSeasonal,
    bool? isArafah,
    bool? tashreeqDay,
    double? intensity,
    bool? oddNight,
  }) =>
      SeasonalDecor(
        event: event ?? this.event,
        ornament: ornament ?? this.ornament,
        glow: glow ?? this.glow,
        accent: accent ?? this.accent,
        isSeasonal: isSeasonal ?? this.isSeasonal,
        isArafah: isArafah ?? this.isArafah,
        tashreeqDay: tashreeqDay ?? this.tashreeqDay,
        intensity: intensity ?? this.intensity,
        oddNight: oddNight ?? this.oddNight,
      );

  @override
  SeasonalDecor lerp(ThemeExtension<SeasonalDecor>? other, double t) {
    if (other is! SeasonalDecor) return this;
    return SeasonalDecor(
      event: t < 0.5 ? event : other.event,
      ornament: t < 0.5 ? ornament : other.ornament,
      glow: Color.lerp(glow, other.glow, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      isSeasonal: t < 0.5 ? isSeasonal : other.isSeasonal,
      isArafah: t < 0.5 ? isArafah : other.isArafah,
      tashreeqDay: t < 0.5 ? tashreeqDay : other.tashreeqDay,
      intensity: intensity + (other.intensity - intensity) * t,
      oddNight: t < 0.5 ? oddNight : other.oddNight,
    );
  }
}
