import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider;
import '../logic/self_care.dart';
import 'app_providers.dart' show currentUserIdProvider;

/// Her care corner. It stays on this phone: its key isn't among those that are
/// backed up, and it isn't part of the day's page, so it's never scored, sent
/// or read by the coach's model.
class CareCorner {
  final Map<String, Set<String>> days; // day → names of CareTick and CareFor
  final Map<CareRound, DateTime> last;
  final bool kids, work;
  const CareCorner({this.days = const {}, this.last = const {}, this.kids = false, this.work = false});

  bool has(String day, Enum what) => days[day]?.contains(what.name) ?? false;

  CareCorner copyWith({Map<String, Set<String>>? days, Map<CareRound, DateTime>? last, bool? kids, bool? work}) =>
      CareCorner(days: days ?? this.days, last: last ?? this.last, kids: kids ?? this.kids, work: work ?? this.work);
}

final careProvider = StateNotifierProvider<CareNotifier, CareCorner>((ref) {
  ref.watch(authUserIdProvider);
  return CareNotifier(ref.read(currentUserIdProvider));
});

class CareNotifier extends StateNotifier<CareCorner> {
  final String _key; // one for each account that uses this phone
  CareNotifier(String user)
      : _key = keyFor(user),
        super(_load(keyFor(user)));

  static String keyFor(String user) => 'careCorner_$user';

  static CareCorner _load(String settingsKey) {
    final j = Hive.box('settings').get(settingsKey);
    if (j is! Map) return const CareCorner();
    final rounds = CareRound.values.asNameMap();
    return CareCorner(
      days: {for (final e in (j['days'] as Map? ?? const {}).entries) '${e.key}': {...(e.value as List).cast<String>()}},
      last: {
        for (final e in (j['last'] as Map? ?? const {}).entries)
          if (rounds[e.key] != null && DateTime.tryParse('${e.value}') != null) rounds[e.key]!: DateTime.parse('${e.value}'),
      },
      kids: j['kids'] == true,
      work: j['work'] == true,
    );
  }

  void _set(CareCorner next) {
    // a month is enough to look back on
    final keys = next.days.keys.toList()..sort();
    final days = {for (final k in keys.skip(keys.length > 31 ? keys.length - 31 : 0)) k: next.days[k]!};
    state = next.copyWith(days: days);
    Hive.box('settings').put(_key, {
      'days': {for (final e in days.entries) e.key: e.value.toList()},
      'last': {for (final e in next.last.entries) e.key.name: e.value.toIso8601String()},
      'kids': next.kids,
      'work': next.work,
    });
  }

  void toggle(String day, Enum what) {
    final ticks = {...?state.days[day]};
    if (!ticks.remove(what.name)) ticks.add(what.name);
    _set(state.copyWith(days: {...state.days, day: ticks}));
  }

  /// Written as done at [when]. What comes back puts the date before it back.
  void Function() did(CareRound r, DateTime when) {
    final before = state.last[r];
    _set(state.copyWith(last: {...state.last, r: when}));
    return () {
      if (!mounted) return;
      final last = {...state.last}..remove(r);
      if (before != null) last[r] = before;
      _set(state.copyWith(last: last));
    };
  }

  void kids(bool on) => _set(state.copyWith(kids: on));
  void work(bool on) => _set(state.copyWith(work: on));
}
