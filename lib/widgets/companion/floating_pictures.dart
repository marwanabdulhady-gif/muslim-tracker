import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/docs/moments.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/coach_look.dart';
import '../../logic/day_story.dart';
import '../../logic/period_summary.dart' show westernDigits;
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../services/floating_coach.dart';
import '../../services/offscreen.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_themes.dart';
import '../illustrations/base.dart';
import '../illustrations/figures.dart';
import '../journal/ink_text.dart';
import '../journal/doodle_icons.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import 'companion_card.dart' show momentText;

/// Draws what the floating coach shows (its circle, today's page and the two
/// buttons) and hands it to the phone. Does nothing while it is off.
Future<void> updateFloatingCoach(WidgetRef ref, {bool force = false}) async {
  if (!FloatingCoach.supported) return;
  final role = ref.read(userRoleProvider);
  if (role == UserRole.child) {
    if (await FloatingCoach.isOn()) await FloatingCoach.clear();
    return;
  }
  final today = DateTime.now();
  final lang = ref.read(localeProvider).languageCode;
  // Another day is open: what was drawn for today still holds.
  if (!force && !DateUtils.isSameDay(ref.read(currentDateProvider), today)) return;
  final l10n = AppLocalizations(Locale(lang));
  final story = DateUtils.isSameDay(ref.read(currentDateProvider), today)
      ? dayStory(
          ref.read(dailyEntryProvider),
          l10n,
          role: role,
          moments: ref.read(momentsProvider).on(dayKey(today)),
          tell: (m) => momentText(m, lang, l10n),
        )
      : const <({String emoji, String text})>[];
  final name = ref.read(companionPrefsProvider).name.trim();
  if (!force && !await FloatingCoach.isOn()) return;

  final look = ref.read(coachLookProvider);
  final ratio = floatingRatio();
  final date = westernDigits(DateFormat(lang == 'ar' ? 'EEEE، d MMMM' : 'EEEE, d MMMM', lang).format(today));
  final page = FloatingPage(role: role, title: _title(l10n, story.isEmpty, name), date: date, lines: story, look: look);
  final blank = FloatingPage(role: role, title: _title(l10n, true, name), date: '', lines: const [], look: look);
  final key = [dayKey(today), lang, role.name, name, ratio, look.encode(), for (final s in story) '${s.emoji}${s.text}'].join('\n');

  await FloatingCoach.save(force ? '$key\n${today.microsecondsSinceEpoch}' : key, () async {
    Future<Uint8List> draw(Widget w, Size most) => drawFloating(w, most, role: role, lang: lang, ratio: ratio);
    return {
      'orb': await draw(FloatingOrb(role: role, look: look), const Size.square(FloatingOrb.size)),
      'day': await draw(page, const Size(FloatingPage.width, 4000)),
      'new_day': await draw(blank, const Size(FloatingPage.width, 4000)),
      'open': await draw(FloatingButtonLabel(l10n.get('floatOpen'), filled: true), const Size(200, 48)),
      'hide': await draw(FloatingButtonLabel(l10n.get('floatHide')), const Size(200, 48)),
      'words': {
        'date': dayKey(today),
        'dayWords': page.words,
        'newDayWords': blank.words,
        'orbLabel': l10n.get('floatOrb'),
        'openLabel': l10n.get('floatOpen'),
        'hideLabel': l10n.get('floatHide'),
        'asksChannel': l10n.get('floatAsksOn'),
        'noteTitle': l10n.get('floatNote'),
        'hidden': l10n.get('floatHidden'),
      },
    };
  });
}

String _title(AppLocalizations l10n, bool empty, String name) =>
    l10n.fmt(empty ? 'floatEmpty' : 'floatTitle', {'n': name.isEmpty ? '' : l10n.fmt('floatName', {'n': name})});

/// How sharp the pictures are, for this phone's screen.
double floatingRatio() => WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio.clamp(1.0, 3.5);

Future<Uint8List> drawFloating(Widget w, Size most, {required UserRole role, required String lang, required double ratio}) =>
    renderWidgetToPng(_themed(w, role, lang), size: most, pixelRatio: ratio, shrink: true);

/// Always on light paper, so it reads the same over any app.
Widget _themed(Widget child, UserRole role, String lang) => Theme(
      data: AppThemes.getTheme(role, lang: lang),
      child: Directionality(
        textDirection: lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
        child: Material(type: MaterialType.transparency, child: child),
      ),
    );

/// The coach's face in a circle.
Widget floatingFace(UserRole role, CoachMood mood, double size, Color color, CoachLook look) => ClipOval(
      child: Illustration(
        painter: coachPainter(role == UserRole.adultFemale ? FigureStyle.woman : FigureStyle.man, mood: mood, look: look, close: true),
        color: color,
        size: size,
      ),
    );

/// The coach's round seal. It says nothing about the day.
class FloatingOrb extends StatelessWidget {
  static const size = 60.0;
  final UserRole role;
  final CoachLook look;
  const FloatingOrb({super.key, required this.role, this.look = const CoachLook()});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.all(3),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: p.card,
          boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 3, offset: const Offset(0, 1))],
        ),
        child: SketchRing(
          progress: 1,
          size: size - 6,
          stroke: 2.6,
          color: p.accent,
          track: p.border,
          seed: 24,
          child: floatingFace(role, CoachMood.calm, size - 18, p.accent, look),
        ),
      ),
    );
  }
}

/// The page that opens from the button: what was done today.
class FloatingPage extends StatelessWidget {
  static const width = 330.0;
  final UserRole role;
  final String title, date;
  final List<({String emoji, String text})> lines;
  final CoachLook look;
  const FloatingPage({super.key, this.look = const CoachLook(), required this.role, required this.title, required this.date, required this.lines});

  /// The same, for a screen reader.
  String get words => [title, for (final l in lines) l.text].join('\n');

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: width,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: PaperBackground(
          margin: false,
          spacing: 34,
          child: SketchBorder(
            color: p.border,
            width: 1.6,
            seed: 52,
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(children: [
                  floatingFace(role, lines.isEmpty ? CoachMood.calm : CoachMood.happy, 58, p.accent, look),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: context.text.titleLarge?.copyWith(color: p.pen, height: 1.3)),
                        if (date.isNotEmpty) Text(date, style: context.text.labelMedium?.copyWith(color: p.muted)),
                      ],
                    ),
                  ),
                ]),
                if (lines.isNotEmpty) const SizedBox(height: 10),
                for (final l in lines)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      EmojiGlyph(l.emoji, size: 24, color: p.ink),
                      const SizedBox(width: 10),
                      Expanded(child: InkText(l.text, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.35))),
                    ]),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The face of a button under the page. The phone makes it work.
class FloatingButtonLabel extends StatelessWidget {
  final String label;
  final bool filled;
  const FloatingButtonLabel(this.label, {super.key, this.filled = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 48,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: SketchBorder(
          color: filled ? p.pen : p.border,
          width: 1.8,
          seed: label.length + 60,
          fill: filled ? p.pen : p.card,
          padding: const EdgeInsets.symmetric(horizontal: 18),
          child: Center(
            widthFactor: 1,
            child: Text(label, maxLines: 1, style: context.text.titleSmall?.copyWith(color: filled ? Colors.white : p.ink, fontWeight: FontWeight.w800, height: 1.25)),
          ),
        ),
      ),
    );
  }
}
