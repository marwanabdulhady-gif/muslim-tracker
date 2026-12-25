import 'package:flutter/material.dart';

/// Spacing, radii and motion values shared across the app.
class AppSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double page = 16; // horizontal page gutter
}

class AppRadius {
  static const double sm = 10;
  static const double md = 14;
  static const double lg = 20;
  static const double xl = 28;
}

class AppMotion {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 320);
  static const Duration slow = Duration(milliseconds: 650);
  static const Duration ring = Duration(milliseconds: 900);
  static const Curve emphasized = Curves.easeOutCubic;
  static const Curve bounce = Curves.elasticOut;

  /// Delay between staggered dashboard sections.
  static const Duration stagger = Duration(milliseconds: 70);
}

/// Semantic colors for each area of the day. They stay the same across roles
/// so a user always recognises "water is blue, Quran is teal".
class CategoryColors {
  static const prayer = Color(0xFF0E7A62);
  static const quran = Color(0xFF0F766E);
  static const morning = Color(0xFFE59A12);
  static const evening = Color(0xFF5B5FD6);
  static const knowledge = Color(0xFF2563EB);
  static const fitness = Color(0xFF16A34A);
  static const selfCare = Color(0xFF9333EA);
  static const hijab = Color(0xFFD9467A);
  static const water = Color(0xFF0EA5E9);
  static const family = Color(0xFF7C3AED);
  static const tasks = Color(0xFF0D9488);
  static const household = Color(0xFFE0558A);
  static const pamper = Color(0xFFB85C9E); // women's self-care & balance

  /// Readable ink for [pamper] text. The accent itself is fine for fills and
  /// borders, but as 14px text on a 16% tint it only reaches 3.2:1 — under
  /// WCAG AA. These reach 5.4:1 (light) and 7.5:1 (dark) on that tint, which
  /// matters for the grandmother test: big, but also actually legible.
  static const pamperInk = Color(0xFF8A3C74);
  static const pamperInkDark = Color(0xFFE9A6CD);
  static const gold = Color(0xFFC9A227);

  /// Friday. The week's own day gets its own colour so it is recognisable at
  /// a glance in the strip and in the week grid, not just on the day itself.
  /// Green rather than gold because gold on the light journal paper is only
  /// 2.2:1 — pretty, and unreadable.
  static const friday = Color(0xFF0E7A62);

  /// [friday] as *text*: the green pushed darker (light) / lighter (dark) so a
  /// 14px "الجمعة" clears WCAG AA — 7.2:1 on the light paper, 10.4:1 on the
  /// dark one. Same reason [pamperInk] exists: big is not enough, it must be
  /// legible.
  static const fridayInk = Color(0xFF0B5D4A);
  static const fridayInkDark = Color(0xFF7FD8BC);
  static const streak = Color(0xFFF97316);
  static const money = Color(0xFFB7791F);
}
