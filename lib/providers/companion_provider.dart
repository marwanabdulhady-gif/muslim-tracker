import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/heart.dart';
import '../data/docs/moments.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../logic/light_day.dart';
import '../logic/coach_look.dart';
import '../logic/coach_tone.dart';
import '../logic/companion.dart';
import '../logic/day_score.dart';
import '../logic/prayer_rest.dart';
import '../logic/prayer_schedule.dart';
import '../logic/room_look.dart';
import '../models/user_role.dart';
import '../services/floating_coach.dart';
import 'app_providers.dart';
import 'preferences_provider.dart';
import '../logic/dialect_profile.dart';
import '../logic/prayer_settings.dart';

/// How the coach keeps the user company.
class CompanionPrefs {
  final String name; // what to call the user; empty = no name
  final bool aloud; // says its words, not only writes them
  final bool met; // was asked for the name, and answered or passed
  final bool asks; // over other apps, asks about prayers, adhkar and Quran
  const CompanionPrefs({this.name = '', this.aloud = false, this.met = false, this.asks = true});

  /// The coach asks for the name once.
  bool get asksName => !met && name.trim().isEmpty;

  CompanionPrefs copyWith({String? name, bool? aloud, bool? met, bool? asks}) =>
      CompanionPrefs(name: name ?? this.name, aloud: aloud ?? this.aloud, met: met ?? this.met, asks: asks ?? this.asks);
}

class CompanionPrefsNotifier extends StateNotifier<CompanionPrefs> {
  CompanionPrefsNotifier()
      : super(CompanionPrefs(
          name: Hive.box('settings').get('companionName', defaultValue: '') as String,
          aloud: Hive.box('settings').get('companionAloud', defaultValue: false) as bool,
          met: Hive.box('settings').get('companionMet', defaultValue: false) as bool,
          asks: Hive.box('settings').get('floatingAsks', defaultValue: true) as bool,
        ));

  void set(CompanionPrefs prefs) {
    state = prefs;
    Hive.box('settings').putAll({'companionName': prefs.name.trim(), 'companionAloud': prefs.aloud, 'companionMet': prefs.met, 'floatingAsks': prefs.asks});
  }
}

final companionPrefsProvider = StateNotifierProvider<CompanionPrefsNotifier, CompanionPrefs>((ref) => CompanionPrefsNotifier());

/// Whether the coach speaks to a woman: Arabic changes with it.
final speaksToHerProvider = Provider<bool>((ref) => ref.watch(userRoleProvider) == UserRole.adultFemale);

/// The user tapped a message from the coach, so its card asks about now even
/// if this part of the day was already answered.
final talkNowProvider = StateProvider<bool>((ref) => false);

/// The last thing the user told the coach today, once it's two hours old.
final toldEarlierProvider = Provider<Told?>((ref) {
  final now = ref.watch(timeProvider);
  final last = ref
      .watch(momentsProvider)
      .on(dayKey(now))
      .where((m) => now.difference(m.at) >= const Duration(hours: 2) && !m.kind.startsWith('mood_') && !m.kind.startsWith('task_') && m.kind != 'photo')
      .lastOrNull;
  return last == null ? null : (kind: last.kind, text: last.text);
});

/// Whether [slot]'s mood on [day] was a low one.
bool wasLow(HeartDoc heart, DateTime day, String slot) => moodScore(heart.moodsOn(dayKey(day))[slot] ?? '') == 1;

/// Whether today, or last night, was hard on the user, or they asked for a
/// light day: the coach is only kind.
final gentleProvider = Provider<bool>((ref) {
  if (ref.watch(lightLeftProvider) > 0) return true;
  final now = ref.watch(timeProvider);
  final heart = ref.watch(heartProvider);
  return wasLow(heart, now, 'morning') || wasLow(heart, now, 'night') || wasLow(heart, DateTime(now.year, now.month, now.day - 1), 'night');
});

/// The last days a woman asked not to be reminded of prayer; see [PrayerRest].
final prayerRestProvider = StateNotifierProvider<PrayerRestNotifier, PrayerRest?>((ref) => PrayerRestNotifier(ref.watch(speaksToHerProvider)));

class PrayerRestNotifier extends StateNotifier<PrayerRest?> {
  final bool her;
  PrayerRestNotifier(this.her) : super(null) {
    look();
  }

  /// It is set from outside the app, so ask the phone each time.
  Future<void> look() async {
    final rest = her ? await FloatingCoach.rest() : null;
    if (mounted && rest != state) state = rest;
  }
}

/// How the coach speaks today about something still open, by its id.
final coachToneProvider = Provider.family<CoachTone, String>((ref, id) {
  final role = ref.watch(userRoleProvider);
  if (role == UserRole.child) return CoachTone.tender;
  final now = ref.watch(timeProvider);
  ref.watch(dailyEntryProvider);
  final history = HistoryRepo.forRole(role);
  final rest = ref.watch(prayerRestProvider);
  return toneFor(id, missesBefore(id, now, (d) => rest?.covers(d) ?? false ? null : HistoryRepo.onDay(history, d)),
      gentle: ref.watch(gentleProvider), her: role == UserRole.adultFemale);
});

/// Today's visits that were answered or waved away. Kept on this phone.
class VisitsNotifier extends StateNotifier<Set<String>> {
  static const _key = 'companionVisits';

  VisitsNotifier() : super(((Hive.box('settings').get(_key) as List?) ?? const []).cast<String>().toSet());

  static String _id(Visit v, DateTime now) => '${dayKey(now)} ${v.name}';

  bool met(Visit v, DateTime now) => state.contains(_id(v, now));

  void close(Visit v, DateTime now) {
    final today = dayKey(now);
    state = {...state.where((s) => s.startsWith(today)), _id(v, now)};
    Hive.box('settings').put(_key, state.toList());
  }
}

final visitsProvider = StateNotifierProvider<VisitsNotifier, Set<String>>((ref) => VisitsNotifier());

/// The visit waiting for the user now, if any. Adults only.
final visitProvider = Provider<Visit?>((ref) {
  if (ref.watch(userRoleProvider) == UserRole.child) return null;
  final now = ref.watch(timeProvider);
  ref.watch(visitsProvider);
  final visit = visitAt(PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider)), now);
  return visit == null || ref.read(visitsProvider.notifier).met(visit, now) ? null : visit;
});

/// What the coach's note on the Today page asks about now, if anything. The
/// morning has its own page.
final noteVisitProvider = Provider<Visit?>((ref) {
  final waiting = ref.watch(visitProvider);
  if (waiting != null && waiting != Visit.morning) return waiting;
  return ref.watch(talkNowProvider) ? Visit.noon : null;
});

/// Whether the coach still has to ask what to call the user. Adults only.
final asksNameProvider = Provider<bool>(
    (ref) => ref.watch(userRoleProvider) != UserRole.child && ref.watch(companionPrefsProvider.select((c) => c.asksName)));

/// The main task, while it's today's and open.
final openTaskProvider = Provider<String>((ref) {
  final now = ref.watch(timeProvider);
  final entry = ref.watch(dailyEntryProvider);
  return dayKey(ref.watch(currentDateProvider)) == dayKey(now) && !entry.mainTaskCompleted ? entry.mainTask.trim() : '';
});

/// The words the coach opens with now, if it has something to ask.
final openingProvider = Provider<Say?>((ref) {
  final visit = ref.watch(noteVisitProvider);
  if (visit == null) return null;
  final now = ref.watch(timeProvider);
  return opening(
    visit,
    day: now,
    name: ref.watch(companionPrefsProvider).name,
    task: ref.watch(openTaskProvider),
    told: ref.watch(toldEarlierProvider),
    sleptBadly: wasLow(ref.watch(heartProvider), now, 'morning'),
    gentle: ref.watch(gentleProvider),
  );
});

/// Counts the times the user asked to see the coach's note: it scrolls into
/// view each time.
final showNoteProvider = StateProvider<int>((ref) => 0);

/// How the user dressed the coach.
class CoachLookNotifier extends StateNotifier<CoachLook> {
  /// A child dresses the coach for themselves, and the grown-up's own stays as
  /// it was; until they do, it is the same one.
  final bool child;
  CoachLookNotifier([RoomLook room = RoomLook.korrasti, this.child = false]) : super(_load(room, child));

  /// Until the user dresses the coach, it wears what goes with the room.
  static CoachLook _load(RoomLook room, bool child) => switch ((child ? Hive.box('settings').get('kidCoachLook') : null) ?? Hive.box('settings').get('coachLook')) {
        final String saved => CoachLook.decode(saved),
        // a white thobe, and the turban with yellow needlework
        _ => room.roshan ? const CoachLook(person: 0, head: 1, headColor: 1) : const CoachLook(),
      };

  void set(CoachLook look) {
    state = look;
    Hive.box('settings').put(child ? 'kidCoachLook' : 'coachLook', look.encode());
  }
}

final coachLookProvider = StateNotifierProvider<CoachLookNotifier, CoachLook>((ref) => CoachLookNotifier(ref.watch(roomLookProvider), ref.watch(userRoleProvider) == UserRole.child));

/// How the coach speaks Arabic: Egyptian until the user picks another.
class CoachDialectNotifier extends StateNotifier<Dialect> {
  CoachDialectNotifier() : super(Dialect.values.asNameMap()[Hive.box('settings').get('coachDialect')] ?? Dialect.egyptian);

  void set(Dialect dialect) {
    state = dialect;
    Hive.box('settings').put('coachDialect', dialect.name);
  }
}

final coachDialectProvider = StateNotifierProvider<CoachDialectNotifier, Dialect>((ref) => CoachDialectNotifier());

/// Notes that the journal was opened now, and tells whether the user was away
/// long enough to be welcomed back. Kept on this phone.
bool backAfterAWhile(DateTime now) {
  final box = Hive.box('settings');
  final last = DateTime.tryParse(box.get('lastOpened', defaultValue: '') as String);
  box.put('lastOpened', now.toIso8601String());
  return last != null && daysAway(last, now) >= awayDays;
}

/// Counts the times the coach over other apps was turned on or off here, so
/// the reminders are planned again.
final floatingTurnedProvider = StateProvider<int>((ref) => 0);
