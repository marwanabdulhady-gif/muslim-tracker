import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/heart.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/encouragements.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/floating_asks.dart';
import '../../logic/floating_talk.dart';
import '../../logic/make_up.dart';
import '../../logic/prayer_schedule.dart';
import '../../logic/rest_plant.dart';
import '../../models/daily_entry.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/garden_provider.dart' show restPlantProvider;
import '../../providers/preferences_provider.dart';
import '../../providers/rukhsah_provider.dart';
import '../../services/floating_coach.dart';
import '../../theme/app_palette.dart';
import 'floating_acts.dart';
import 'floating_arc.dart';
import 'floating_life.dart';
import 'floating_pictures.dart';
import 'floating_paper.dart';
import 'floating_things.dart';

/// Change this when the pictures below look different, so phones draw them again.
const _artVersion = 13; // it walks, lies down under its blanket, and has a plant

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
    late: !her,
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
          if (a.from case final from?) 'from': from.millisecondsSinceEpoch,
          if (a.after case final after?) 'after': after,
          'words': a.about == 'late' ? [_moment(a.key == 'late_quran' ? 'say_late_quran' : 'say_late', lang, name, her).replaceAll('{p}', askName(l10n, a.key.substring(5)))] : lines(a.key),
          'yes': l10n.get(a.key == 'late_quran' ? 'lateYesQuran' : _yes(a.about)),
          'later': l10n.get(a.about == 'prayer' ? 'askSoon' : 'askLater', her: her),
          'together': a.about == 'late' ? '' : l10n.get(_together(a.about)),
          // A woman may not be praying these days, and needn't say why.
          'skip': a.about == 'late' ? l10n.get('lateSkip', her: her) : a.about != 'prayer' ? l10n.get('askSkip') : (her ? l10n.get('askSkipPrayer') : ''),
          'warnings': [for (final e in a.warnings) e.id],
          'verses': [for (final e in a.encouragement) if (!(her && e.id == 'isha_group')) e.id],
        },
    ],
    // After a low mood it stays gentle, however long it waits.
    gentle: moodScore(ref.read(heartProvider).lastMood(dayKey(now)) ?? '') == 1,
    // Nothing written over other apps, for whoever sits beside them: a tap shows the words.
    wordless: Hive.box('settings').get('floatingWordless') == true,
    rest: her ? [for (final k in _restWords) l10n.get(k)] : const [],
    // A sound when the phone isn't in use, for those who asked for reminders.
    notices: ref.read(remindersProvider).prayers || ref.read(remindersProvider).companion,
  );
  // The questions are already set: these can take a while on a slow phone.
  const note = Size(FloatingPage.width, 4000), button = FloatingSlip.most;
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
    for (final about in const ['prayer', 'azkar', 'quran']) ...{
      'yes_$about': (FloatingTick(l10n.get(_yes(about))), FloatingTick.size),
      'ticked_$about': (FloatingTick(l10n.get(_yes(about)), ticked: true), FloatingTick.size),
    },
    'not_yet': (FloatingSlip(l10n.get('askLater')), button),
    'soon': (FloatingSlip(l10n.get('askSoon', her: her)), button),
    'soon_long': (FloatingSlip(l10n.get('askSoonLong', her: her)), button),
    // The few words beside the coach before its note opens: «الضهر أذّن».
    for (final k in askKeys) ...{
      'tag_$k': (FloatingSlip(fardPrayers.contains(k) ? l10n.fmt('tagPrayer', {'p': askName(l10n, k)}) : askName(l10n, k), about: _tagAbout(k)), button),
      if (fardPrayers.contains(k)) 'tag_${k}_called': (FloatingSlip(l10n.fmt('tagCalled', {'p': askName(l10n, k)}), about: 'prayer'), button),
    },
    if (!her)
      for (final (name, word) in const [('late', 'lateYes'), ('late_quran', 'lateYesQuran')]) ...{
        'yes_$name': (FloatingTick(l10n.get(word)), FloatingTick.size),
        'ticked_$name': (FloatingTick(l10n.get(word), ticked: true), FloatingTick.size),
      },
    'margin': (FloatingSlip(l10n.get('lateMargin', her: her)), button),
    'late_skip': (FloatingSlip(l10n.get('lateSkip', her: her)), button),
    for (final about in const ['prayer', 'azkar', 'quran']) 'together_$about': (FloatingSlip(l10n.get(_together(about)), about: about), button),
    if (her) ...{
      'skip_prayer': (FloatingSlip(l10n.get('askSkipPrayer')), button),
      'rest': (FloatingQuestion(words: l10n.get('restAsk')), note),
      'rest_1': (FloatingSlip(l10n.get('rest1')), button),
      'rest_3': (FloatingSlip(l10n.get('rest3')), button),
      'rest_7': (FloatingSlip(l10n.get('rest7')), button),
      'rest_ok': (FloatingQuestion(words: l10n.get('restOk')), note),
    },
    'skip': (FloatingSlip(l10n.get('askSkip')), button),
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
  const button = FloatingSlip.most;
  final things = <String, (Widget, Size)>{
    for (final about in floatingSigns) 'sign_$about': (FloatingSign(about), const Size.square(FloatingSign.size)),
    'bed': (const FloatingBed(), const Size.square(FloatingBed.size)),
    'sheet': (const FloatingSheet(), FloatingSheet.size),
    'quick_water': (FloatingQuick('water', l10n.get('quickWater')), FloatingQuick.size),
    'quick_azkar': (FloatingQuick('azkar', l10n.get('quickAzkar')), FloatingQuick.size),
    'quick_talk': (FloatingQuick('talk', l10n.get('quickTalk')), FloatingQuick.size),
    'now_water': (FloatingSlip(l10n.get('nowWater'), about: 'water', large: true), FloatingSlip.mostLarge),
    'now_azkar': (FloatingSlip(l10n.get('nowAzkar'), about: 'azkar', large: true), FloatingSlip.mostLarge),
    'now_talk': (FloatingSlip(l10n.get('nowTalk'), about: 'talk', large: true), FloatingSlip.mostLarge),
    'quick_calm': (FloatingQuick('calm', l10n.get('quickCalm', her: her)), FloatingQuick.size),
    'quick_tasbih': (FloatingQuick('tasbih', l10n.get('quickTasbih')), FloatingQuick.size),
    'more': (FloatingSlip(l10n.get('floatDay')), button),
    'leave_me': (FloatingSlip(l10n.get('floatQuiet', her: her)), button),
    'next': (FloatingSlip(l10n.get('stepNext')), button),
    'better': (FloatingSlip(l10n.get('stepDone')), button),
    'go_tasbih': (FloatingSlip(l10n.get('tasbihGo'), about: 'tasbih'), button),
    'go_move': (FloatingSlip(l10n.get('moveGo'), about: 'shoe'), button),
    'go_night': (FloatingSlip(l10n.get('nightGo'), about: 'moon'), button),
    'undo': (FloatingSlip(l10n.get('floatUndo')), button),
    'undo_cup': (const FloatingUndo(), const Size.square(FloatingUndo.size)),
    for (final MapEntry(key: name, value: word) in quietWords.entries)
      name: const {'quiet', 'quiet_ok', 'quiet_still'}.contains(name)
          ? (FloatingQuestion(words: quietWord(l10n, word, her: her)), const Size(FloatingPage.width, 4000))
          : (FloatingSlip(quietWord(l10n, word, her: her)), button),
    if (her) 'rest_end': (FloatingSlip(l10n.get('restEnd')), button),
    ...floatingArcWords(l10n, her: her),
    ...lifePictures(l10n, her: her),
  };
  // Many frames to an act: a little less sharp keeps them light to carry,
  // and quick enough to draw that it moves soon after the app is opened.
  final acts = ratio.clamp(1.0, 2.0);
  // What it does all day comes first; what is rarer after.
  const first = [FloatingAct.calm, FloatingAct.thumb, FloatingAct.jump, FloatingAct.stretch, FloatingAct.water, FloatingAct.sleepy, FloatingAct.dua, FloatingAct.read, FloatingAct.peek, FloatingAct.show, FloatingAct.stroll, FloatingAct.phone];
  Future<Uint8List> draw((Widget, Size) it) => drawFloating(it.$1, it.$2, role: role, lang: lang, ratio: ratio);
  unawaited(FloatingCoach.drawArt([_artVersion, lang, role.name, name, ratio, look.encode()].join(' '), {
    'act_wave': () => drawAct(FloatingAct.wave, her: her, look: look, ratio: acts),
    'peek': () => drawPeek(her: her, look: look, ratio: ratio),
    for (final act in first) 'act_${act.name}': () => drawAct(act, her: her, look: look, ratio: acts),
    'asleep': () => drawBed(asleep: true, her: her, look: look, ratio: ratio, frames: 1),
    for (final asleep in const [false, true]) 'act_${asleep ? 'asleep' : 'cover'}': () => drawBed(asleep: asleep, her: her, look: look, ratio: acts),
    for (var i = 0; i <= RestPlant.full; i++) 'pot_$i': () => drawRestPot(i, ratio: ratio),
    'heart': () => drawHeart(ratio: ratio),
    for (final MapEntry(key: door, value: glass) in floatingDoors.entries)
      for (final lit in const [true, false]) 'lantern_$door${lit ? '' : '_dark'}': () => drawFloatingLantern(glass, lit: lit, ratio: ratio),
    for (final MapEntry(:key, :value) in things.entries) key: () => draw(value),
    for (final act in FloatingAct.values)
      if (act != FloatingAct.wave && !first.contains(act)) 'act_${act.name}': () => drawAct(act, her: her, look: look, ratio: acts),
    for (final MapEntry(:key, :value) in questions.entries) key: () => draw(value),
  }));
}

/// One of [momentLines], with the name in it.
String _moment(String key, String lang, String name, bool her) => momentLines[key]!.named(name).of(lang, her: her);

String _yes(String about) => switch (about) {
      'late' => 'lateYes', 'azkar' => 'askYesAzkar', 'quran' => 'askYesQuran', _ => 'askYesPrayer' };

/// Doing it with the coach, in the app.
String _together(String about) => switch (about) { 'azkar' => 'askTogether', 'quran' => 'tgQuran', _ => 'tgPrayer' };

String? _tagAbout(String key) => fardPrayers.contains(key) ? 'prayer' : key.startsWith('azkar') ? 'azkar' : key == 'quran' ? 'quran' : null;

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
      // The phone rested for ten minutes: a leaf, whatever the day.
      if (a.key.startsWith('leaf.')) {
        ref.read(restPlantProvider.notifier).grow();
        // Said to the phone at once, or a closed app would add it twice.
        await FloatingCoach.written([a.id]);
        continue;
      }
      // Written in the margin: the user's own list of what to make up.
      if (a.key.startsWith('margin_')) {
        final what = a.key.substring(7), list = ref.read(makeUpProvider);
        if (MakeUp.kinds.contains(what)) ref.read(makeUpProvider.notifier).write(what, list.leftOf(what) + 1);
        // Said to the phone at once, or a closed app would add it twice.
        await FloatingCoach.written([a.id]);
        continue;
      }
      if (page != null && isAnswered(page, a.key)) {
        written.add(a.id);
        continue;
      }
      final key = a.key.replaceFirst('late_', '');
      PrayerDetails prayed(DailyEntry d) => (d.prayerStatus[key] ?? PrayerDetails())
          .copyWith(fard: true, onTime: PrayerSchedule.of(ref.read(cityProvider), a.day).isOnTime(key, a.at));
      if (open) {
        switch (key) {
          case 'azkar_morning' || 'azkar_evening':
            notifier.updateAzkar(key.substring(6), true);
          case 'quran':
            notifier.updateQuranRead(true);
          default:
            notifier.updatePrayer(key, prayed(page!));
        }
      } else {
        final ok = await notifier.writeOn(
            a.day,
            (d) => switch (key) {
                  'azkar_morning' || 'azkar_evening' => d.copyWith(azkar: {...d.azkar, key.substring(6): true}),
                  'quran' => d.copyWith(quranRead: true),
                  _ => d.copyWith(prayerStatus: {...d.prayerStatus, key: prayed(d)}),
                });
        if (!ok) continue; // tried again the next time the app opens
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
      padding: const EdgeInsetsDirectional.only(start: 22, end: 4), // clear of the red margin
      child: Text(
        words,
        // Each line of it sits on a line of the sheet.
        strutStyle: const StrutStyle(fontSize: 21, height: floatingLine / 21, forceStrutHeight: true),
        style: context.text.titleLarge?.copyWith(color: done ? p.pen : p.ink, fontWeight: FontWeight.w700, fontSize: 21),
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
    return SizedBox(
      width: FloatingPage.width,
      child: FloatingCut(
        color: p.card,
        seed: 77,
        crayon: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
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
        ),
      ),
    );
  }
}
