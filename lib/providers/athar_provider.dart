import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/relatives.dart';
import '../data/docs/synced_doc.dart' show authUserIdProvider, dayKey;
import 'app_providers.dart';

/// A small good left in the day: something given, someone pointed to good,
/// someone asked after, or a dhikr instead. Never an amount, a count or a streak.
enum Athar { money, show, ask, dhikr }

/// What was left each day. It stays on this phone: its key isn't among those
/// that are backed up, and nothing of it is shared or added up.
final atharProvider = StateNotifierProvider<AtharNotifier, Map<String, Set<Athar>>>((ref) {
  ref.watch(authUserIdProvider);
  return AtharNotifier(ref.read(currentUserIdProvider));
});

class AtharNotifier extends StateNotifier<Map<String, Set<Athar>>> {
  final String _key; // one for each account that uses this phone
  AtharNotifier(String user)
      : _key = keyFor(user),
        super(_load(keyFor(user)));

  static String keyFor(String user) => 'athar_$user';

  static Map<String, Set<Athar>> _load(String key) {
    final j = Hive.box('settings').get(key);
    if (j is! Map) return const {};
    final names = Athar.values.asNameMap();
    return {for (final e in j.entries) if (e.value is List) '${e.key}': {for (final x in e.value as List) if (names[x] case final a?) a}};
  }

  void toggle(String day, Athar a) {
    final now = state[day] ?? const <Athar>{};
    final next = now.contains(a) ? ({...now}..remove(a)) : {...now, a};
    state = {...state, day: next}..removeWhere((_, v) => v.isEmpty);
    Hive.box('settings').put(_key, {for (final e in state.entries) e.key: [for (final x in e.value) x.name]});
  }
}

/// What the day already knows from elsewhere, so nobody writes it twice: the
/// small charity among the habits, and someone reached on the people's page.
final atharKnownProvider = Provider<Set<Athar>>((ref) {
  final day = ref.watch(dailyEntryProvider);
  return {
    if (day.roleSpecificTasks['habit:charity'] == true) Athar.money,
    if (ref.watch(relativesProvider).doneOn(dayKey(ref.watch(currentDateProvider))).isNotEmpty) Athar.ask,
  };
});
