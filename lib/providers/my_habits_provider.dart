import 'package:flutter/material.dart' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/habit_pack.dart';
import '../logic/companion.dart';
import '../logic/next_step.dart' show HabitTime;
import '../widgets/illustrations/base.dart' show IlloPainterFn;
import '../widgets/illustrations/coach.dart' show CoachMood;
import 'app_providers.dart';
import 'companion_provider.dart';
import 'preferences_provider.dart';

/// A habit the user made up.
class OwnHabit {
  final String id, name, icon, move;
  const OwnHabit(this.id, this.name, this.icon, this.move);

  Map<String, String> toJson() => {'id': id, 'name': name, 'icon': icon, 'move': move};
  static OwnHabit? read(Object? j) => j is Map && j['id'] is String && j['name'] is String
      ? OwnHabit(j['id'] as String, j['name'] as String, '${j['icon']}', '${j['move']}')
      : null;
}

/// What goes with the small habits: the user's own ones, hours they changed,
/// and whether the coach reminds. Which ones are on is in [habitsProvider].
class HabitPrefs {
  final List<OwnHabit> own;
  final Map<String, int> times; // id → minute of the day
  final bool remind;
  const HabitPrefs({this.own = const [], this.times = const {}, this.remind = false});

  HabitPrefs copyWith({List<OwnHabit>? own, Map<String, int>? times, bool? remind}) =>
      HabitPrefs(own: own ?? this.own, times: times ?? this.times, remind: remind ?? this.remind);
}

final habitPrefsProvider = StateNotifierProvider<HabitPrefsNotifier, HabitPrefs>((ref) => HabitPrefsNotifier());

class HabitPrefsNotifier extends StateNotifier<HabitPrefs> {
  static const _key = 'myHabits';
  HabitPrefsNotifier() : super(_load());

  static HabitPrefs _load() {
    final j = Hive.box('settings').get(_key);
    if (j is! Map) return const HabitPrefs();
    return HabitPrefs(
      own: (j['own'] as List? ?? const []).map(OwnHabit.read).whereType<OwnHabit>().toList(),
      times: {for (final e in (j['times'] as Map? ?? const {}).entries) '${e.key}': (e.value as num).toInt()},
      remind: j['remind'] == true,
    );
  }

  void _set(HabitPrefs next) {
    state = next;
    Hive.box('settings').put(_key, {'own': [for (final o in next.own) o.toJson()], 'times': next.times, 'remind': next.remind});
  }

  void remind(bool on) => _set(state.copyWith(remind: on));
  void setTime(String id, int minute) => _set(state.copyWith(times: {...state.times, id: minute}));
  void add(OwnHabit h) => _set(state.copyWith(own: [...state.own, h]));
  void remove(String id) => _set(state.copyWith(own: [for (final o in state.own) if (o.id != id) o], times: {...state.times}..remove(id)));
}

/// A habit ready to show, from the pack or the user's own.
class MyHabit {
  final String id, emoji;
  final Say name, call;
  final IlloPainterFn painter;
  final Color color;
  final CoachMood move;
  final int from;
  final bool private, own;
  const MyHabit({
    required this.id,
    required this.emoji,
    required this.name,
    required this.call,
    required this.painter,
    required this.color,
    required this.move,
    required this.from,
    required this.private,
    required this.own,
  });
}

/// Everything there is to pick from.
final allHabitsProvider = Provider<List<MyHabit>>((ref) {
  final icons = habitIcons(her: ref.watch(speaksToHerProvider));
  final prefs = ref.watch(habitPrefsProvider);
  return [
    for (final o in prefs.own)
      MyHabit(
        id: o.id,
        emoji: '✨',
        name: Say(o.name, o.name),
        call: Say('معاد «${o.name}». يلا بينا.', "Time for “${o.name}”. Let's go."),
        painter: (icons[o.icon] ?? icons['target']!).$1,
        color: (icons[o.icon] ?? icons['target']!).$2,
        move: CoachMood.values.asNameMap()[o.move] ?? CoachMood.strong,
        from: prefs.times[o.id] ?? 18 * 60,
        private: true,
        own: true,
      ),
    for (final h in habitPack)
      MyHabit(
        id: h.id,
        emoji: h.emoji,
        name: h.name,
        call: h.call,
        painter: icons[h.icon]!.$1,
        color: icons[h.icon]!.$2,
        move: h.move,
        from: prefs.times[h.id] ?? h.from,
        private: h.private,
        own: false,
      ),
  ];
});

/// The ones the user picked, in the order of the day.
final myHabitsProvider = Provider<List<MyHabit>>((ref) {
  final on = ref.watch(habitsProvider);
  return [for (final h in ref.watch(allHabitsProvider)) if (on.contains(h.id)) h]..sort((a, b) => a.from.compareTo(b.from));
});

/// What the coach may bring up inside the app.
final habitTimesProvider = Provider<List<HabitTime>>((ref) {
  final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
  return [for (final h in ref.watch(myHabitsProvider)) (id: h.id, emoji: h.emoji, call: h.call.of(lang, her: her), from: h.from)];
});
