import 'package:flutter/material.dart';

import '../logic/seasonal_resolver.dart';

/// Seasonal dress for the notebook — palettes and ornaments, drawn in code
/// (no image assets). Each season has a light and a dark variant that keep
/// the paper identity: cream by day, deep night by evening.
///
/// Pattern proven in production Islamic apps (if12is, wolof_quran):
/// night-indigo + lantern-gold for Ramadan, warm earth for Adha, ivory +
/// emerald for Eid. Contrast is measured so text stays ≥4.5:1.
@immutable
class SeasonalDress {
  const SeasonalDress({
    required this.event,
    required this.paper,
    required this.ink,
    required this.accent,
    required this.glow,
    required this.heroGradient,
    required this.ornament,
  });

  final SeasonalEvent event;

  /// Page background for this season.
  final Color paper;

  /// Main handwriting colour.
  final Color ink;

  /// Gold / festive accent (stamps, ticks, highlights).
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
    ink: Color(0xFF2E2614),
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
                ink: Color(0xFFF3EAD8),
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
          ink: dark ? const Color(0xFFF5EFE0) : const Color(0xFF1E1B33),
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
          ink: dark ? const Color(0xFFEAF5EA) : const Color(0xFF143325),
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
          ink: dark ? const Color(0xFFF6EBD8) : const Color(0xFF2C2114),
          accent: const Color(0xFFB7791F),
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
          ink: dark ? const Color(0xFFF5ECDC) : const Color(0xFF2A2118),
          accent: const Color(0xFFC97B2A),
          glow: const Color(0x33C97B2A),
          heroGradient: dark
              ? const [Color(0xFF241810), Color(0xFF3E2A16), Color(0xFF6B4420)]
              : const [Color(0xFF9C5A1E), Color(0xFFC97B2A), Color(0xFFE8A860)],
          ornament: SeasonalOrnament.eidAdha,
        );
    }
  }
}

/// Which ornament to draw. All vector / CustomPainter — no image assets.
enum SeasonalOrnament {
  none,
  crescentStars, // Ramadan nights
  lanterns, // last ten / Ramadan hero
  eidFitr, // crescent + ketupat-ish geometry
  dhulHijjah, // simple geometric border + Arafah mark
  eidAdha, // geometric + Tashreeq ticks
}

/// Theme extension so widgets can read the season without depending on
/// where it comes from (same pattern as if12is SeasonalDecor).
@immutable
class SeasonalDecor extends ThemeExtension<SeasonalDecor> {
  const SeasonalDecor({
    required this.event,
    required this.ornament,
    required this.glow,
    required this.isSeasonal,
  });

  final SeasonalEvent event;
  final SeasonalOrnament ornament;
  final Color glow;
  final bool isSeasonal;

  static const plain = SeasonalDecor(
    event: SeasonalEvent.none,
    ornament: SeasonalOrnament.none,
    glow: Color(0x00000000),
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
    bool? isSeasonal,
  }) =>
      SeasonalDecor(
        event: event ?? this.event,
        ornament: ornament ?? this.ornament,
        glow: glow ?? this.glow,
        isSeasonal: isSeasonal ?? this.isSeasonal,
      );

  @override
  SeasonalDecor lerp(ThemeExtension<SeasonalDecor>? other, double t) {
    if (other is! SeasonalDecor) return this;
    return SeasonalDecor(
      event: t < 0.5 ? event : other.event,
      ornament: t < 0.5 ? ornament : other.ornament,
      glow: Color.lerp(glow, other.glow, t)!,
      isSeasonal: t < 0.5 ? isSeasonal : other.isSeasonal,
    );
  }
}
