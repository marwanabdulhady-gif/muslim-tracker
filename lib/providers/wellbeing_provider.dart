import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show Supabase;

import '../data/docs/fitness.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/wellbeing_words.dart';
import '../logic/coach_tone.dart';
import '../logic/prayer_schedule.dart';
import '../logic/wellbeing.dart';
import '../models/user_role.dart';
import '../services/wellbeing.dart';
import 'app_providers.dart';
import 'companion_provider.dart';
import 'preferences_provider.dart';

/// Sleep and time on the phone. Kept on this phone only: it is in no backup.
class WellbeingState {
  final bool on;
  final bool access; // the phone lets us know when it was in use
  final bool dismissed; // the user passed on the invitation
  final bool bed, breaks; // what to remind of while the app is closed
  final int bedAt; // minutes after midnight
  final int limit; // minutes on the phone before suggesting a break
  final Map<String, Night> nights; // by the day the user got up on
  final Map<String, int> phone; // minutes in use, by day

  const WellbeingState({
    this.on = false,
    this.access = false,
    this.dismissed = false,
    this.bed = true,
    this.breaks = true,
    this.bedAt = 23 * 60 + 30,
    this.limit = 45,
    this.nights = const {},
    this.phone = const {},
  });

  WellbeingState copyWith({bool? on, bool? access, bool? dismissed, bool? bed, bool? breaks, int? bedAt, int? limit, Map<String, Night>? nights, Map<String, int>? phone}) =>
      WellbeingState(
        on: on ?? this.on,
        access: access ?? this.access,
        dismissed: dismissed ?? this.dismissed,
        bed: bed ?? this.bed,
        breaks: breaks ?? this.breaks,
        bedAt: bedAt ?? this.bedAt,
        limit: limit ?? this.limit,
        nights: nights ?? this.nights,
        phone: phone ?? this.phone,
      );

  /// Whether the coach already reminds of a small habit from here, at the
  /// moment it's needed, so its own reminder can rest.
  bool covers(String habit) => on && access && switch (habit) { 'habit:sleep' => bed, 'habit:phone' => breaks, _ => false };

  Night? nightOf(DateTime day) => nights[dayKey(day)];

  /// The user's own usual time on the phone, from the last week's whole days;
  /// null until three are known.
  Duration? usualPhone(DateTime now) {
    final some = [for (var i = 1; i <= 7; i++) phone[dayKey(DateTime(now.year, now.month, now.day - i))]].whereType<int>().toList();
    return some.length < 3 ? null : Duration(minutes: some.reduce((a, b) => a + b) ~/ some.length);
  }

  Map<String, dynamic> toJson() => {
        'on': on,
        'dismissed': dismissed,
        'bed': bed,
        'breaks': breaks,
        'bedAt': bedAt,
        'limit': limit,
        'nights': {for (final e in nights.entries) e.key: e.value.toJson()},
        'phone': phone,
      };

  static WellbeingState fromJson(Map<String, dynamic> j) {
    const d = WellbeingState();
    return WellbeingState(
      on: j['on'] == true,
      dismissed: j['dismissed'] == true,
      bed: j['bed'] as bool? ?? d.bed,
      breaks: j['breaks'] as bool? ?? d.breaks,
      bedAt: j['bedAt'] as int? ?? d.bedAt,
      limit: j['limit'] as int? ?? d.limit,
      nights: {
        for (final e in (j['nights'] as Map? ?? const {}).entries)
          if (Night.fromJson(e.value) case final n?) e.key as String: n,
      },
      phone: {for (final e in (j['phone'] as Map? ?? const {}).entries) e.key as String: (e.value as num).toInt()},
    );
  }
}

class WellbeingNotifier extends StateNotifier<WellbeingState> {
  static const _keep = 60; // days

  final DateTime Function(DateTime day) fajrOf;
  WellbeingNotifier(this.fajrOf) : super(_load());

  static String get _uid {
    try {
      return Supabase.instance.client.auth.currentUser?.id ?? 'guest';
    } catch (_) {
      return 'guest';
    }
  }

  static String get storeKey => 'wellbeing_$_uid';

  static WellbeingState _load() {
    final raw = Hive.box('settings').get(storeKey);
    if (raw is! String) return const WellbeingState();
    try {
      return WellbeingState.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (e) {
      debugPrint('wellbeing: bad copy: $e');
      return const WellbeingState();
    }
  }

  void set(WellbeingState next) {
    state = next;
    Hive.box('settings').put(storeKey, jsonEncode(next.toJson()));
  }

  /// The user's own word on the night before [day].
  void tell(DateTime day, Night night) => set(state.copyWith(nights: {...state.nights, dayKey(day): night}));

  Future<void> turnOff() async {
    set(state.copyWith(on: false, dismissed: true));
    await Wellbeing.stop();
  }

  void wipe() => set(state.copyWith(nights: const {}, phone: const {}));

  /// Reads the last days from the phone. The phone forgets after a few days, so
  /// what is known already stays.
  Future<void> refresh([DateTime? at]) async {
    if (!state.on) return;
    final now = at ?? DateTime.now();
    final access = await Wellbeing.allowed();
    final spans = access ? await Wellbeing.spans(DateTime(now.year, now.month, now.day - 4), now) : null;
    if (!mounted || !state.on) return;
    if (spans == null) {
      if (state.access) state = state.copyWith(access: false);
      return;
    }
    final nights = {...state.nights}, phone = {...state.phone};
    for (var i = 3; i >= 0; i--) {
      final day = DateTime(now.year, now.month, now.day - i), key = dayKey(day);
      final known = nights[key];
      if (known == null || (!known.sure && i == 0)) {
        final guess = guessNight(spans, day, now, fajr: fajrOf(day));
        if (guess != null) nights[key] = guess;
      }
      final minutes = usedOn(spans, day).inMinutes;
      if (minutes > (phone[key] ?? 0)) phone[key] = minutes;
    }
    final oldest = dayKey(DateTime(now.year, now.month, now.day - _keep));
    nights.removeWhere((k, _) => k.compareTo(oldest) < 0);
    phone.removeWhere((k, _) => k.compareTo(oldest) < 0);
    if (state.access && mapEquals(nights, state.nights) && mapEquals(phone, state.phone)) return;
    set(state.copyWith(access: true, nights: nights, phone: phone));
  }
}

final wellbeingProvider = StateNotifierProvider<WellbeingNotifier, WellbeingState>(
    (ref) => WellbeingNotifier((day) => PrayerSchedule.of(ref.read(cityProvider), day).fajr));

/// Whether this phone can tell when it was in use.
final wellbeingSupportedProvider = FutureProvider<bool>((ref) => Wellbeing.supported());

/// Whether the coach over other apps already speaks of long phone use.
final guideSpeaksProvider = FutureProvider.autoDispose<bool>((ref) => Wellbeing.guideSpeaks());

/// What the coach has to say about it now.
final wellTopicProvider = Provider<WellTopic>((ref) {
  final now = ref.watch(timeProvider);
  final s = ref.watch(wellbeingProvider);
  return wellTopic(
    night: s.nightOf(now),
    bedAt: s.bedAt,
    phone: s.access ? Duration(minutes: s.phone[dayKey(now)] ?? 0) : null,
    usual: s.usualPhone(now),
    moved: ref.watch(fitnessProvider).minutesOn(dayKey(now)),
    now: now,
  );
});

/// The nights ahead in which the coach suggests sleep: from the user's bedtime
/// until shortly before Fajr, when they may be up to pray.
List<(DateTime, DateTime)> nightsAhead(DateTime now, int bedAt, PrayerSchedule Function(DateTime day) scheduleOf) => [
      for (var i = -1; i < 7; i++)
        if ((bedtimeOn(DateTime(now.year, now.month, now.day + i), bedAt), scheduleOf(DateTime(now.year, now.month, now.day + i)).nextFajr.subtract(const Duration(minutes: 30)))
            case (final a, final b) when a.isBefore(b) && b.isAfter(now))
          (a, b),
    ];

/// Leaves the phone what it needs to speak up while the app is closed.
Future<void> planWellbeing(WidgetRef ref) async {
  final s = ref.read(wellbeingProvider);
  if (!s.on || ref.read(userRoleProvider) == UserRole.child) return Wellbeing.stop();
  final now = DateTime.now();
  final lang = ref.read(localeProvider).languageCode, her = ref.read(speaksToHerProvider), name = ref.read(companionPrefsProvider).name;
  final city = ref.read(cityProvider);
  List<List<String>> words(Map<CoachTone, CoachNudge> lines) =>
      [for (final l in lines.values) [l.$1.named(name).of(lang, her: her), l.$2.of(lang, her: her)]];
  await Wellbeing.plan({
    'breaks': s.breaks,
    'bed': s.bed,
    'limit': s.limit,
    'nights': [
      for (final (a, b) in nightsAhead(now, s.bedAt, (d) => PrayerSchedule.of(city, d))) [a.millisecondsSinceEpoch, b.millisecondsSinceEpoch],
    ],
    'breakLines': words(breakLines),
    'bedLines': words(bedLines),
    'gentleUntil': ref.read(gentleProvider) ? DateTime(now.year, now.month, now.day + 1).millisecondsSinceEpoch : 0,
    'channel': WellWords.title.of(lang),
  });
}
