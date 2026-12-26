import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/heart.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/encouragements.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/floating_asks.dart';
import '../../logic/floating_talk.dart';
import '../../logic/prayer_schedule.dart';
import '../../models/daily_entry.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/gamification_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../services/floating_coach.dart';
import '../../theme/app_palette.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import 'floating_acts.dart';
import 'floating_pictures.dart';
import 'floating_things.dart';

/// Change this when the pictures below look different, so phones draw them again.
const _artVersion = 6;

/// Around a rest from the prayer questions, in the order the phone expects.
const _restWords = ['restAsk', 'rest1', 'rest3', 'rest7', 'restEnd'];

/// Hands the phone what the coach should ask in the coming days. Returns
/// whether it is asking.
Future<bool> updateFloatingAsks(WidgetRef ref) async {
  if (!FloatingCoach.supported) return false;
  final role = ref.read(userRoleProvider);
  final prefs = ref.read(companionPrefsProvider);
  if (role == UserRole.child || !prefs.asks || !await FloatingCoach.isOn()) {
    await FloatingCoach.plan(null);
    if (role != UserRole.child && await FloatingCoach.isOn()) _drawArt(ref, role);
    return false;
  }
  final now = DateTime.now(), her = role == UserRole.adultFemale;
  final lang = ref.read(localeProvider).languageCode, name = prefs.name.trim();
  final l10n = AppLocalizations(Locale(lang));
  final city = ref.read(cityProvider);
  final open = ref.read(currentDateProvider), page = ref.read(dailyEntryProvider);
  final notifier = ref.read(dailyEntryProvider.notifier);
  final yesterday = DateTime(now.year, now.month, now.day - 1);
  final asks = planAsks(
    scheduleOf: (day) => PrayerSchedule.of(city, day),
    now: now,
    level: ref.read(remindersProvider).talk,
    today: DateUtils.isSameDay(open, now) ? page : notifier.pageOf(now),
    yesterday: DateUtils.isSameDay(open, yesterday) ? page : notifier.pageOf(yesterday),
    habits: ref.read(habitsProvider),
  ).where((a) => a.about == 'azkar' || !ref.read(openRestProvider)).toList();
  List<String> lines(String key) => askLines(key, what: askName(l10n, key), name: name, lang: lang, her: her);
  await FloatingCoach.plan(
    [
      for (final a in asks)
        {
          'id': a.id,
          'key': a.key,
          'about': a.about,
          'times': [for (final t in a.times) t.millisecondsSinceEpoch],
          'until': a.until.millisecondsSinceEpoch,
          'words': lines(a.key),
          'yes': l10n.get(_yes(a.about)),
          'later': l10n.get('askLater'),
          'together': l10n.get(_together(a.about)),
          // A woman may not be praying these days, and needn't say why.
          'skip': a.about != 'prayer' ? l10n.get('askSkip') : (her ? l10n.get('askSkipPrayer') : ''),
          'warnings': [for (final e in a.warnings) e.id],
          'verses': [for (final e in a.encouragement) if (!(her && e.id == 'isha_group')) e.id],
        },
    ],
    // After a low mood it stays gentle, however long it waits.
    gentle: moodScore(ref.read(heartProvider).lastMood(dayKey(now)) ?? '') == 1,
    rest: her ? [for (final k in _restWords) l10n.get(k)] : const [],
    // A sound when the phone isn't in use, for those who asked for reminders.
    notices: ref.read(remindersProvider).prayers || ref.read(remindersProvider).companion,
  );
  // The questions are already set: these can take a while on a slow phone.
  const note = Size(FloatingPage.width, 4000), button = Size(200, 48);
  final pictures = <String, (Widget, Size)>{
    for (final k in askKeys) ...{
      for (final (tone, words) in lines(k).indexed) 'ask_${k}_$tone': (FloatingQuestion(words: words), note),
      for (final (tone, say) in doneReplies.indexed)
        'done_${k}_$tone': (
          FloatingQuestion(words: say.of(lang, her: her).replaceAll('{p}', askName(l10n, k)), done: true),
          note
        ),
    },
    for (final (tone, say) in laterReplies.indexed)
      'later_$tone': (FloatingQuestion(words: say.of(lang, her: her)), note),
    for (final e in encouragements) 'verse_${e.id}': (FloatingVerse(e, lang: lang), note),
    for (final about in const ['prayer', 'azkar', 'quran']) 'yes_$about': (FloatingButtonLabel(l10n.get(_yes(about)), filled: true), button),
    'not_yet': (FloatingButtonLabel(l10n.get('askLater')), button),
    for (final about in const ['prayer', 'azkar', 'quran']) 'together_$about': (FloatingButtonLabel(l10n.get(_together(about))), button),
    if (her) ...{
      'skip_prayer': (FloatingButtonLabel(l10n.get('askSkipPrayer')), button),
      'rest': (FloatingQuestion(words: l10n.get('restAsk')), note),
      'rest_1': (FloatingButtonLabel(l10n.get('rest1')), button),
      'rest_3': (FloatingButtonLabel(l10n.get('rest3')), button),
      'rest_7': (FloatingButtonLabel(l10n.get('rest7')), button),
      'rest_ok': (FloatingQuestion(words: l10n.get('restOk')), note),
    },
    'skip': (FloatingButtonLabel(l10n.get('askSkip')), button),
  };
  // What the next question needs comes first.
  DateTime? soonest(FloatingAsk a) => a.times.where((t) => t.isAfter(now)).firstOrNull;
  final next = (asks.where((a) => soonest(a) != null).toList()..sort((a, b) => soonest(a)!.compareTo(soonest(b)!))).firstOrNull?.key;
  bool soon(String name) =>
      name.startsWith('ask_${next}_') || name.startsWith('done_${next}_') || !['ask_', 'done_', 'verse_'].any(name.startsWith);
  _drawArt(ref, role, {
    for (final first in [true, false])
      for (final MapEntry(:key, :value) in pictures.entries)
        if (soon(key) == first) key: value,
  });
  return true;
}

/// Draws the coach's acts and what it holds, then the questions, if it asks any.
void _drawArt(WidgetRef ref, UserRole role, [Map<String, (Widget, Size)> questions = const {}]) {
  final her = role == UserRole.adultFemale, look = ref.read(coachLookProvider), ratio = floatingRatio();
  final lang = ref.read(localeProvider).languageCode, l10n = AppLocalizations(Locale(lang));
  final name = ref.read(companionPrefsProvider).name.trim();
  const button = Size(200, 48);
  final things = <String, (Widget, Size)>{
    for (final about in const ['prayer', 'azkar', 'quran']) 'sign_$about': (FloatingSign(about), const Size.square(FloatingSign.size)),
    'tail': (const FloatingTail(), FloatingTail.size),
    'quick_water': (FloatingQuick('water', l10n.get('quickWater')), FloatingQuick.size),
    'quick_azkar': (FloatingQuick('azkar', l10n.get('quickAzkar')), FloatingQuick.size),
    'quick_talk': (FloatingQuick('talk', l10n.get('quickTalk')), FloatingQuick.size),
    'now_water': (FloatingNow('water', l10n.get('nowWater')), FloatingNow.size),
    'now_azkar': (FloatingNow('azkar', l10n.get('nowAzkar')), FloatingNow.size),
    'now_talk': (FloatingNow('talk', l10n.get('nowTalk')), FloatingNow.size),
    'more': (FloatingButtonLabel(l10n.get('floatMore')), button),
    'undo': (FloatingButtonLabel(l10n.get('floatUndo')), button),
    'undo_cup': (const FloatingUndo(), const Size.square(FloatingUndo.size)),
    for (final MapEntry(key: name, value: word) in quietWords.entries)
      name: const {'quiet', 'quiet_ok', 'quiet_still'}.contains(name)
          ? (FloatingQuestion(words: quietWord(l10n, word, her: her)), const Size(FloatingPage.width, 4000))
          : (FloatingButtonLabel(quietWord(l10n, word, her: her), filled: name == 'quiet_end'), button),
    if (her) 'rest_end': (FloatingButtonLabel(l10n.get('restEnd')), button),
  };
  // Many frames to an act: a little less sharp keeps them light to carry.
  final acts = ratio.clamp(1.0, 2.5);
  Future<Uint8List> draw((Widget, Size) it) => drawFloating(it.$1, it.$2, role: role, lang: lang, ratio: ratio);
  unawaited(FloatingCoach.drawArt([_artVersion, lang, role.name, name, ratio, look.encode()].join(' '), {
    'act_wave': () => drawAct(FloatingAct.wave, her: her, look: look, ratio: acts),
    for (final MapEntry(:key, :value) in things.entries) key: () => draw(value),
    for (final act in FloatingAct.values)
      if (act != FloatingAct.wave) 'act_${act.name}': () => drawAct(act, her: her, look: look, ratio: acts),
    for (final MapEntry(:key, :value) in questions.entries) key: () => draw(value),
  }));
}

String _yes(String about) => switch (about) { 'azkar' => 'askYesAzkar', 'quran' => 'askYesQuran', _ => 'askYesPrayer' };

/// Doing it with the coach, in the app.
String _together(String about) => switch (about) { 'azkar' => 'askTogether', 'quran' => 'tgQuran', _ => 'tgPrayer' };

String askName(AppLocalizations l10n, String key) =>
    l10n.get(switch (key) { 'azkar_morning' => 'morningAzkar', 'azkar_evening' => 'eveningAzkar', _ => key });

bool _writing = false;

/// Writes in the journal what the user answered outside the app.
Future<void> writeFloatingAnswers(WidgetRef ref) async {
  if (!FloatingCoach.supported || _writing) return;
  _writing = true;
  try {
    final answers = await FloatingCoach.answers();
    if (answers.isEmpty) return;
    // The page may still be on its way from the cloud and would cover ours.
    await ref.read(dailyEntryProvider.notifier).ready.timeout(const Duration(seconds: 20), onTimeout: () {});
    final written = <String>[];
    for (final a in answers) {
      final notifier = ref.read(dailyEntryProvider.notifier);
      final open = DateUtils.isSameDay(ref.read(currentDateProvider), a.day);
      final page = open ? ref.read(dailyEntryProvider) : notifier.pageOf(a.day);
      // A cup from the coach's page: "water.<when>", each one its own answer.
      if (a.key.startsWith('water.')) {
        if (open) {
          notifier.updateWaterIntake((page!.waterIntake + 1).clamp(0, 30));
        } else if (!await notifier.writeOn(a.day, (d) => d.copyWith(waterIntake: (d.waterIntake + 1).clamp(0, 30)))) {
          continue;
        }
        written.add(a.id);
        continue;
      }
      if (page != null && isAnswered(page, a.key)) {
        written.add(a.id);
        continue;
      }
      PrayerDetails prayed(DailyEntry d) => (d.prayerStatus[a.key] ?? PrayerDetails())
          .copyWith(fard: true, onTime: PrayerSchedule.of(ref.read(cityProvider), a.day).isOnTime(a.key, a.at));
      if (open) {
        switch (a.key) {
          case 'azkar_morning' || 'azkar_evening':
            notifier.updateAzkar(a.key.substring(6), true);
          case 'quran':
            notifier.updateQuranRead(true);
          default:
            notifier.updatePrayer(a.key, prayed(page!));
        }
      } else {
        final ok = await notifier.writeOn(
            a.day,
            (d) => switch (a.key) {
                  'azkar_morning' || 'azkar_evening' => d.copyWith(azkar: {...d.azkar, a.key.substring(6): true}),
                  'quran' => d.copyWith(quranRead: true),
                  _ => d.copyWith(prayerStatus: {...d.prayerStatus, a.key: prayed(d)}),
                });
        if (!ok) continue; // tried again the next time the app opens
        final xp = ref.read(gamificationProvider.notifier);
        switch (a.key) {
          case 'azkar_morning' || 'azkar_evening':
            xp.awardAzkar();
          case 'quran':
            xp.awardQuranComplete();
          default:
            xp.awardPrayer();
        }
      }
      written.add(a.id);
    }
    if (written.isNotEmpty) await FloatingCoach.written(written);
  } catch (e) {
    debugPrint('Writing the answers failed: $e');
  } finally {
    _writing = false;
  }
}

/// The coach asking something, or answering back.
class FloatingQuestion extends StatelessWidget {
  final String words;
  final bool done;
  const FloatingQuestion({super.key, required this.words, this.done = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: FloatingPage.width,
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 6),
      child: Text(
        words,
        textAlign: TextAlign.center,
        style: context.text.titleLarge?.copyWith(color: done ? p.pen : p.ink, fontWeight: FontWeight.w800, height: 1.45),
      ),
    );
  }
}

/// A verse or a hadith, with where it's from.
class FloatingVerse extends StatelessWidget {
  final Encouragement verse;
  final String lang;
  const FloatingVerse(this.verse, {super.key, required this.lang});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final base = TextStyle(color: p.ink, fontSize: verse.text.length > 120 ? 17 : 20, height: verse.quran ? 2.0 : 1.75);
    return _Note(
      seed: 77,
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(
          verse.text,
          textDirection: TextDirection.rtl,
          textAlign: TextAlign.center,
          style: base.copyWith(fontFamily: verse.quran ? 'Amiri Quran' : 'Amiri'),
        ),
        const SizedBox(height: 6),
        Text(verse.source(lang), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
      ]),
    );
  }
}

class _Note extends StatelessWidget {
  final int seed;
  final Widget child;
  const _Note({required this.seed, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      width: FloatingPage.width,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(14),
        child: PaperBackground(
          margin: false,
          spacing: 34,
          child: SketchBorder(color: p.border, width: 1.6, seed: seed, padding: const EdgeInsets.fromLTRB(16, 12, 16, 14), child: child),
        ),
      ),
    );
  }
}
