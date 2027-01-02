import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/expenses.dart';
import '../data/docs/fitness.dart';
import '../data/docs/heart.dart';
import '../data/docs/synced_doc.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/day_log.dart';
import '../logic/day_talk.dart';
import '../logic/prayer_schedule.dart' show timeProvider;
import '../models/daily_entry.dart';
import '../widgets/fitness/fitness_widgets.dart' show syncDayFitness;
import 'app_providers.dart';
import 'companion_provider.dart';

/// What the user wrote on each day's page, in their own words. Only what came
/// of it (a prayer, a glass of water, a thought) is part of the day and backed
/// up with it: the talk itself never leaves the phone.
class DayTalkNotifier extends StateNotifier<Map<String, List<TalkLine>>> {
  static const key = 'localDayTalk', _days = 45;
  final String user;
  DayTalkNotifier(this.user) : super(const {}) {
    final raw = Hive.isBoxOpen('settings') ? Hive.box('settings').get('${key}_$user') : null;
    if (raw is! String) return;
    try {
      state = {
        for (final e in (jsonDecode(raw) as Map).entries) '${e.key}': [for (final l in e.value as List) TalkLine.fromJson(l as Map)],
      };
    } catch (_) {
      state = const {}; // unreadable: the days themselves are kept elsewhere
    }
  }

  void put(String day, List<TalkLine> lines) {
    final all = {...state, day: lines}..removeWhere((_, l) => l.isEmpty);
    final keep = (all.keys.toList()..sort()).reversed.take(_days).toSet();
    state = {
      for (final e in all.entries)
        if (keep.contains(e.key)) e.key: e.value,
    };
    Hive.box('settings').put('${key}_$user', jsonEncode({for (final e in state.entries) e.key: [for (final l in e.value) l.toJson()]}));
  }

  void set(String day, TalkLine line) {
    final lines = state[day] ?? const [];
    put(day, lines.any((l) => l.id == line.id) ? [for (final l in lines) l.id == line.id ? line : l] : [...lines, line]);
  }
}

final dayTalkProvider = StateNotifierProvider<DayTalkNotifier, Map<String, List<TalkLine>>>((ref) => DayTalkNotifier(ref.watch(authUserIdProvider).value ?? 'guest'));

/// The words written on the page that's open.
final talkTodayProvider = Provider<List<TalkLine>>((ref) => ref.watch(dayTalkProvider)[dayKey(ref.watch(currentDateProvider))] ?? const []);

/// Writes [said] on the day's page, and what was understood of it in the day.
TalkLine tellTheDay(WidgetRef ref, AppLocalizations l10n, String said, {int turn = 0}) {
  final day = dayKey(ref.read(currentDateProvider)), h = hear(said, l10n), did = <String, dynamic>{};
  if (h.mood case final mood?) _setMood(ref, day, mood, did);
  _write(ref, l10n, h.sure, said, did);
  final say = replyTo(h, resting: ref.read(ambienceProvider).resting, turn: turn);
  final line = TalkLine(
    id: 'l${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}',
    said: said.trim(),
    reply: _said(ref, say),
    noted: _noted(h.sure, l10n),
    mood: h.mood,
    asks: h.asks,
    did: did,
    question: h.question,
  );
  ref.read(dayTalkProvider.notifier).set(day, line);
  return line;
}

/// The user picked an answer to the first thing asked under [line].
void answerLine(WidgetRef ref, AppLocalizations l10n, TalkLine line, int pick, {int turn = 0}) {
  final ask = line.asks.firstOrNull;
  if (ask == null) return;
  final log = answered(ask, pick), did = Map<String, dynamic>.from(line.did);
  _write(ref, l10n, log, line.said, did);
  var noted = _noted(log, l10n);
  if (ask.kind == 'quran' && pick < 0) {
    // read, but how much isn't known: the day says so, and counts no pages
    final n = ref.read(dailyEntryProvider.notifier);
    if (!ref.read(dailyEntryProvider).quranRead) {
      n.updateQuranRead(true);
      did['read'] = true;
    }
    noted = [l10n.get('talkRead')];
  }
  final say = replyTo(Heard(ask.kind == 'quran' ? const DayLog(quranPages: 1) : log), resting: ref.read(ambienceProvider).resting, turn: turn);
  ref.read(dayTalkProvider.notifier).set(
        dayKey(ref.read(currentDateProvider)),
        line.copyWith(asks: line.asks.skip(1).toList(), did: did, noted: [...line.noted, ...noted], reply: log.isEmpty && noted.isEmpty ? line.reply : _said(ref, say)),
      );
}

/// Rubs [line] out, and takes back what it had added to the day.
void rubOut(WidgetRef ref, TalkLine line) {
  final day = dayKey(ref.read(currentDateProvider)), n = ref.read(dailyEntryProvider.notifier), did = line.did;
  int left(int now, Object? took) => now <= (took as int) ? 0 : now - took;
  for (final e in (did['prayers'] as Map? ?? const {}).entries) {
    n.updatePrayer('${e.key}', e.value == null ? PrayerDetails() : PrayerDetails.fromJson(Map<String, dynamic>.from(e.value as Map)));
  }
  if (did['pages'] case final p?) n.updateQuranPages(left(ref.read(dailyEntryProvider).quranPages, p));
  if (did['read'] == true && ref.read(dailyEntryProvider).quranPages == 0) n.updateQuranRead(false);
  if (did['water'] case final w?) n.updateWaterIntake(left(ref.read(dailyEntryProvider).waterIntake, w));
  if (did['sport'] case final Map sport) {
    for (final e in sport.entries) {
      ref.read(fitnessProvider.notifier).setMinutes(day, '${e.key}', left(ref.read(fitnessProvider).on(day)['${e.key}'] ?? 0, e.value));
    }
    syncDayFitness(ref, day);
  }
  for (final a in did['azkar'] as List? ?? const []) {
    n.updateAzkar('$a', false);
  }
  for (final e in (did['tasks'] as Map? ?? const {}).entries) {
    e.value == null ? n.removeRoleTask('${e.key}') : n.updateRoleTask('${e.key}', e.value as bool);
  }
  for (final x in did['notes'] as List? ?? const []) {
    final all = ref.read(dailyEntryProvider).reflection.split('\n'), i = all.lastIndexOf('$x');
    if (i >= 0) n.updateReflection((all..removeAt(i)).join('\n'));
  }
  for (final id in did['spent'] as List? ?? const []) {
    ref.read(expensesProvider.notifier).remove('$id');
  }
  if (did['mood'] case final List mood) {
    final slot = '${mood[0]}', now = ref.read(heartProvider).moodsOn(day)[slot], heart = ref.read(heartProvider.notifier);
    // only if it is still the one these words put there; the same one again clears it
    if (now == mood[1]) heart.setMood(day, slot, mood[2] == null ? '$now' : '${mood[2]}');
  }
  final talk = ref.read(dayTalkProvider.notifier), lines = ref.read(dayTalkProvider)[day] ?? const [];
  talk.put(day, [for (final l in lines) if (l.id != line.id) l]);
}

String _said(WidgetRef ref, Say say) => say.named(ref.read(companionPrefsProvider).name).of(ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider));

List<String> _noted(DayLog log, AppLocalizations l10n) => log.copyWithout(note: true).describe(l10n);

void _setMood(WidgetRef ref, String day, String mood, Map<String, dynamic> did) {
  final slot = currentMoodSlot(ref.read(timeProvider)).id, was = ref.read(heartProvider).moodsOn(day)[slot];
  if (was == mood) return;
  ref.read(heartProvider.notifier).setMood(day, slot, mood);
  did['mood'] = [slot, mood, was];
}

/// Writes [log] into the open day, and into [did] what that changed.
void _write(WidgetRef ref, AppLocalizations l10n, DayLog log, String said, Map<String, dynamic> did) {
  if (log.isEmpty) return;
  final day = dayKey(ref.read(currentDateProvider)), before = ref.read(dailyEntryProvider), spent = {for (final x in ref.read(expensesProvider).items) x.id};
  log.copyWithout(exercise: true).applyTo(ref.read(dailyEntryProvider.notifier), before, l10n, money: ref.read(expensesProvider.notifier), day: day);
  final after = ref.read(dailyEntryProvider);
  void add(String key, int by) => by > 0 ? did[key] = (did[key] as int? ?? 0) + by : null;
  add('pages', after.quranPages - before.quranPages);
  add('water', after.waterIntake - before.waterIntake);
  if (after.quranRead && !before.quranRead) did['read'] = true;
  final prayers = {
    for (final k in {...log.prayers.map((p) => p.prayer), ...log.missed})
      if (before.prayerStatus[k]?.toJson().toString() != after.prayerStatus[k]?.toJson().toString()) k: before.prayerStatus[k]?.toJson(),
  };
  final tasks = {
    for (final k in [...log.done, ...log.todo])
      if (before.roleSpecificTasks[k] != after.roleSpecificTasks[k]) k: before.roleSpecificTasks[k],
  };
  if (prayers.isNotEmpty) did['prayers'] = {...prayers, ...did['prayers'] as Map? ?? const {}};
  if (tasks.isNotEmpty) did['tasks'] = {...tasks, ...did['tasks'] as Map? ?? const {}};
  final azkar = [for (final a in log.azkar) if (before.azkar[a] != true) a];
  if (azkar.isNotEmpty) did['azkar'] = [...did['azkar'] as List? ?? const [], ...azkar];
  final notes = after.reflection.trim().split('\n').skip(before.reflection.trim().isEmpty ? 0 : before.reflection.trim().split('\n').length).where((x) => x.isNotEmpty).toList();
  if (notes.isNotEmpty) did['notes'] = [...did['notes'] as List? ?? const [], ...notes];
  final money = [for (final x in ref.read(expensesProvider).items) if (!spent.contains(x.id)) x.id];
  if (money.isNotEmpty) did['spent'] = [...did['spent'] as List? ?? const [], ...money];
  if (log.exerciseMinutes > 0) {
    final sport = sportIn(said), had = ref.read(fitnessProvider).on(day)[sport] ?? 0;
    ref.read(fitnessProvider.notifier).setMinutes(day, sport, had + log.exerciseMinutes);
    syncDayFitness(ref, day);
    final all = Map<String, dynamic>.from(did['sport'] as Map? ?? const {});
    all[sport] = (all[sport] as int? ?? 0) + log.exerciseMinutes;
    did['sport'] = all;
  }
}
