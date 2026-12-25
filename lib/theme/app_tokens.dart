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

  /// **The smallest a thing you are meant to tap may be.**
  ///
  /// 48dp, which is both the Material guidance and the WCAG 2.5.5 target size,
  /// and it is here as a number rather than a habit because this app is built
  /// for somebody who may be holding the phone in one hand, in a hurry, with
  /// reading glasses on. A 26dp emoji is a perfectly good target for whoever
  /// wrote the code and a coin toss for the person it was written for.
  ///
  /// Two things in the app were below it when this was added: the GPS button on
  /// the city picker — 34dp, and it is the button that answers «أنا فين؟» on the
  /// first run — and the category emoji in the bank-message list, 26dp.
  static const double touch = 48;

  /// The floor for a control that sits inside a dense row, where 48 would push
  /// the row apart. Still comfortably above the 44dp that iOS asks for, and
  /// never used for anything a grandmother has to find on her own.
  static const double touchCompact = 44;

  /// Where the red margin rule is drawn on ruled paper. See `PaperBackground`.
  static const double marginRule = 34;

  /// Where *written* content starts on a ruled page: just past the red margin,
  /// the way you actually write in a notebook.
  ///
  /// Every page in the app was choosing this by hand, and choosing differently:
  /// titles started at 46, sticky notes at 42, week strips and stat notes at 42,
  /// cards' own headings at 32, and the three onboarding steps at 48, 56 and
  /// 56 — so the whole of a first run shuffled sideways between steps, and no
  /// two things on any page shared a left edge. Six numbers for one decision.
  ///
  /// [JournalNote] deliberately does *not* use this: a taped-on paper note
  /// crosses the margin the way a photo taped into a real notebook does. That
  /// is the one exception, and it is an exception on purpose rather than an
  /// oversight, so it is written down here.
  static const double gutter = 46; // page + 30

  /// A slightly tighter gutter for things tucked under a heading rather than
  /// sitting at the top of the page. Still one value, not five.
  static const double gutterTight = 42; // page + 26

  /// The trailing gutter, for the few rows that sit inset on both sides.
  static const double gutterEnd = 26; // page + 10
}

/// Corner radii for every rounded surface in the app.
///
/// Before this was written the app contained **eighteen** different corner
/// radii — 2, 3, 4, 5, 6, 7, 8, 10, 12, 14, 16, 18, 20, 22, 24, 30 — and this
/// class, which is supposed to be the answer to that question, was referenced
/// exactly twice in thirty-five thousand lines. A card in the settings had one
/// radius, the card below it another, and nothing in between could tell you
/// why. That is what "the UI is not one system" means in practice.
///
/// The scale below was not invented and then imposed; it was read off what the
/// app was already doing, then tidied. Radii 12/14/16 were all being used for
/// *cards and tiles*, so they are now one value. 18/20/22 were all *sheet tops
/// and large cards*. 24 and 30 were both *pills*. Three roles, three numbers.
class AppRadius {
  /// Hand-drawn details — a dot in a row, a strip of tape, a thin bar.
  /// Deliberately fine-grained and not part of the surface scale below.
  static const double detail = 4;

  /// Small boxes inside a card: a counter, a badge, a thumbnail.
  static const double xs = 8;

  /// Chips, small tiles, inner boxes.
  static const double sm = 10;

  /// Cards, inputs, list rows — the radius most surfaces in the app use.
  static const double md = 14;

  /// Large cards and the tops of bottom sheets.
  static const double lg = 20;

  /// Fully rounded pills: the chat input, selection pills, title pills.
  static const double pill = 24;

  /// Hero blocks.
  static const double xl = 28;
}

class AppMotion {
  static const Duration fast = Duration(milliseconds: 180);
  static const Duration medium = Duration(milliseconds: 320);
  static const Duration slow = Duration(milliseconds: 650);
  static const Duration ring = Duration(milliseconds: 900);

  /// A whole page turning / a sheet arriving. Was hand-written as 520ms
  /// in three places (roadmap P3: one pulse, written five ways).
  static const Duration page = Duration(milliseconds: 520);
  static const Curve emphasized = Curves.easeOutCubic;
  static const Curve bounce = Curves.elasticOut;

  /// Delay between staggered dashboard sections.
  static const Duration stagger = Duration(milliseconds: 70);

  /// Whether the person using this phone has asked the system for less motion.
  ///
  /// Written after an audit found the app holding two opinions about this at
  /// once. The coach's floating note carried a five-line comment citing WCAG
  /// 2.2.2 — *nothing may move by itself for more than five seconds with no way
  /// to stop it* — and carefully obeyed it. So did the dashboard's page turn,
  /// the illustrations, the animated emoji and the Islamic pattern. Four other
  /// things did not:
  ///
  ///   * the **score ring on the home screen** rotates back and forth forever,
  ///     every 900ms, from the moment the day is complete and for as long as
  ///     the app is open;
  ///   * the **next-prayer doodle** bobs up and down forever, 1.3s a cycle;
  ///   * the **unread family cheers badge** pulses forever, 600ms a cycle;
  ///   * the **"thinking" line** in the coach chat fades in and out forever.
  ///
  /// The setting exists on every phone in accessibility options, and it is not
  /// decoration: sustained movement is genuinely unpleasant for anyone with a
  /// vestibular disorder. One helper, used everywhere, so the app cannot hold
  /// two opinions about it again.
  static bool reduced(BuildContext context) =>
      MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  /// [d] normally, and [Duration.zero] when less motion has been asked for.
  static Duration perhaps(BuildContext context, Duration d) =>
      reduced(context) ? Duration.zero : d;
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
