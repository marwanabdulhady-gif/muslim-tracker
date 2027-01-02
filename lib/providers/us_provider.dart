import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider, dayKey;
import 'app_providers.dart' show currentUserIdProvider;

/// What a married woman wrote in her corner on one day.
class UsDay {
  final String food;
  final List<int> spoiled; // ideas she did, by their place in usIdeas
  final bool renewed; // her intention
  const UsDay({this.food = '', this.spoiled = const [], this.renewed = false});

  UsDay copyWith({String? food, List<int>? spoiled, bool? renewed}) =>
      UsDay(food: food ?? this.food, spoiled: spoiled ?? this.spoiled, renewed: renewed ?? this.renewed);
}

/// Her corner. It's off until she opens it, and stays on this phone: its key
/// isn't among those that are backed up, and the coach's model never reads it.
class Us {
  final bool on, asked; // asked: she was offered it, and answered
  final int? home; // the minute he's usually back
  final bool remind;
  final Map<String, UsDay> days;
  const Us({this.on = false, this.asked = false, this.home, this.remind = false, this.days = const {}});

  UsDay day(String key) => days[key] ?? const UsDay();

  /// Forty minutes before he's back, if she asked for it.
  int? get remindsAt => on && remind && home != null ? (home! - 40).clamp(0, 24 * 60 - 1) : null;

  /// What she last cooked before [today], so it isn't the same again.
  String lastFood(DateTime today) {
    for (var i = 1; i <= 3; i++) {
      final food = day(dayKey(DateTime(today.year, today.month, today.day - i))).food;
      if (food.isNotEmpty) return food;
    }
    return '';
  }

  Us copyWith({bool? on, bool? asked, int? home, bool? remind, Map<String, UsDay>? days}) =>
      Us(on: on ?? this.on, asked: asked ?? this.asked, home: home ?? this.home, remind: remind ?? this.remind, days: days ?? this.days);
}

final usProvider = StateNotifierProvider<UsNotifier, Us>((ref) {
  ref.watch(authUserIdProvider);
  return UsNotifier(ref.read(currentUserIdProvider));
});

class UsNotifier extends StateNotifier<Us> {
  final String _key; // one for each account that uses this phone
  UsNotifier(String user)
      : _key = keyFor(user),
        super(_load(keyFor(user)));

  static String keyFor(String user) => 'usCorner_$user';

  static Us _load(String settingsKey) {
    final j = Hive.box('settings').get(settingsKey);
    if (j is! Map) return const Us();
    return Us(
      on: j['on'] == true,
      asked: j['asked'] == true,
      home: (j['home'] as num?)?.toInt(),
      remind: j['remind'] == true,
      days: {
        for (final e in (j['days'] as Map? ?? const {}).entries)
          '${e.key}': UsDay(
            food: '${e.value['food'] ?? ''}',
            spoiled: (e.value['spoiled'] as List? ?? const []).cast<int>(),
            renewed: e.value['renewed'] == true,
          ),
      },
    );
  }

  void _set(Us next) {
    // a month is enough to look back on
    final keys = next.days.keys.toList()..sort();
    final days = {for (final k in keys.skip(keys.length > 31 ? keys.length - 31 : 0)) k: next.days[k]!};
    state = next.copyWith(days: days);
    Hive.box('settings').put(_key, {
      'on': next.on,
      'asked': next.asked,
      'home': next.home,
      'remind': next.remind,
      'days': {for (final e in days.entries) e.key: {'food': e.value.food, 'spoiled': e.value.spoiled, 'renewed': e.value.renewed}},
    });
  }

  void open() => _set(state.copyWith(on: true, asked: true));
  void notNow() => _set(state.copyWith(asked: true));

  /// Closes the corner and forgets what was in it.
  void close() => _set(const Us(asked: true));

  void home(int minute) => _set(state.copyWith(home: minute));
  void remind(bool on) => _set(state.copyWith(remind: on));
  void write(String day, UsDay Function(UsDay d) change) => _set(state.copyWith(days: {...state.days, day: change(state.day(day))}));
}
