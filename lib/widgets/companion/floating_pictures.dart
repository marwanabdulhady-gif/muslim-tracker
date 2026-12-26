import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/cities.dart';
import '../../data/docs/moments.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/day_story.dart';
import '../../logic/period_summary.dart' show westernDigits;
import '../../logic/prayer_schedule.dart';
import '../../logic/seasonal_resolver.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../providers/seasonal_provider.dart';
import '../../services/floating_coach.dart';
import '../../services/offscreen.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_themes.dart';
import '../journal/ink_text.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import 'companion_card.dart' show momentText;
import 'floating_acts.dart';

/// Draws what the floating coach shows (itself standing still, today's page and the two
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
  final page = FloatingPage(title: _title(l10n, story.isEmpty, name), date: date, lines: story);
  final blank = FloatingPage(title: _title(l10n, true, name), date: '', lines: const []);
  final habits = ref.read(habitsProvider);
  final dry = jsonEncode(ref.read(restingProvider) ? const <int>[] : fastingHours(ref.read(cityProvider), today, offsetDays: ref.read(hijriOffsetProvider)));
  final prayers = ref.read(restingProvider) ? '[]' : jsonEncode(comingPrayers(ref.read(cityProvider), today, l10n));
  String gendered(String key) => quietWord(l10n, key, her: role == UserRole.adultFemale);
  final colors = AppThemes.getTheme(role, lang: lang).extension<AppPalette>()!;
  final key = [dry, prayers, if (habits.contains(Habit.water)) 'water', ref.read(dailyEntryProvider).waterIntake, dayKey(today), lang, role.name, name, ratio, look.encode(), for (final s in story) '${s.emoji}${s.text}'].join('\n');

  await FloatingCoach.save(force ? '$key\n${today.microsecondsSinceEpoch}' : key, () async {
    Future<Uint8List> draw(Widget w, Size most) => drawFloating(w, most, role: role, lang: lang, ratio: ratio);
    return {
      'orb': await drawStill(her: role == UserRole.adultFemale, look: look, ratio: ratio),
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
        'cups': '${ref.read(dailyEntryProvider).waterIntake}',
        'quick': [if (habits.contains(Habit.water)) 'water', 'azkar', 'talk'].join(','),
        'quick_water': l10n.get('quickWater'),
        'quick_azkar': l10n.get('quickAzkar'),
        'quick_talk': l10n.get('quickTalk'),
        'more': l10n.get('floatMore'),
        'now_water': l10n.get('nowWater'),
        'now_azkar': l10n.get('nowAzkar'),
        'now_talk': l10n.get('nowTalk'),
        'dry': dry,
        'prayers': prayers,
        'comingUp': l10n.get('comingUp'),
        'locale': lang == 'ar' ? 'ar-EG-u-nu-latn' : lang,
        'undo': l10n.get('floatUndo'),
        for (final MapEntry(key: name, value: word) in quietWords.entries) name: gendered(word),
        'paper': [colors.paper, colors.ruled, colors.border].map((c) => c.toARGB32().toSigned(32)).join(','),
      },
    };
  });
}

/// What the coach says when it is held down, by the names the phone knows them by.
const quietWords = {
  'quiet': 'quietAsk',
  'quiet_hour': 'quietHour',
  'quiet_day': 'quietDay',
  'quiet_prayer': 'quietPrayer',
  'quiet_ok': 'quietOk',
  'quiet_still': 'quietStill',
  'quiet_end': 'quietEnd',
};

String quietWord(AppLocalizations l10n, String key, {required bool her}) =>
    her && l10n.locale.languageCode == 'ar' && const {'quietOk', 'quietStill', 'quietEnd'}.contains(key) ? l10n.get('${key}_her') : l10n.get(key);

/// The prayers of the next two weeks: when, which, and its name.
List<List<Object>> comingPrayers(City city, DateTime now, AppLocalizations l10n) => [
      for (var i = 0; i < 14; i++)
        if (PrayerSchedule.of(city, DateTime(now.year, now.month, now.day + i)) case final s)
          for (final (key, at) in [('fajr', s.fajr), ('dhuhr', s.dhuhr), ('asr', s.asr), ('maghrib', s.maghrib), ('isha', s.isha)])
            [at.millisecondsSinceEpoch, key, l10n.get(key)],
    ];

/// Ramadan's days in the coming weeks, from Fajr to Maghrib: the coach neither
/// drinks nor offers a drink then.
List<List<int>> fastingHours(City city, DateTime now, {int offsetDays = 0}) => [
      for (var i = 0; i < 40; i++)
        if (PrayerSchedule.of(city, DateTime(now.year, now.month, now.day + i)) case final s
            when SeasonalResolver.isFastingTime(s.dhuhr, fajr: s.fajr, maghrib: s.maghrib, offsetDays: offsetDays))
          [s.fajr.millisecondsSinceEpoch, s.maghrib.millisecondsSinceEpoch],
    ];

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

/// The page that opens from the button: what was done today.
class FloatingPage extends StatelessWidget {
  static const width = 306.0; // inside the sheet the phone draws
  final String title, date;
  final List<({String emoji, String text})> lines;
  const FloatingPage({super.key, required this.title, required this.date, required this.lines});

  /// The same, for a screen reader.
  String get words => [title, for (final l in lines) l.text].join('\n');

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: width,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The coach stands on the page itself (see FloatingCoach.kt).
            Text(title, textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: p.pen, height: 1.3)),
            if (date.isNotEmpty) Text(date, textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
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
