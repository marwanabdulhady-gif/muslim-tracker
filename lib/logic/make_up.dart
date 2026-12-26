import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider;
import '../providers/app_providers.dart' show currentUserIdProvider;
import 'day_score.dart' show fardPrayers;

/// What the user wrote they still have to make up: a number for each prayer,
/// and fasting days. Only they change it. The app never adds a prayer that
/// wasn't logged, sets no date, and doesn't say what is owed: scholars differ
/// on some of it.
class MakeUp {
  static const fasting = 'fasting', most = 9999;
  static const kinds = [...fardPrayers, fasting];

  final Map<String, int> left, done;
  const MakeUp({this.left = const {}, this.done = const {}});

  int leftOf(String kind) => left[kind] ?? 0;
  bool get nothing => kinds.every((k) => leftOf(k) == 0);
  int get doneInAll => done.values.fold(0, (a, b) => a + b);

  /// A number typed in either kind of digits; null when it isn't one.
  static int? read(String text) {
    final plain = text.trim().replaceAllMapped(RegExp('[٠-٩]'), (m) => '${m[0]!.codeUnitAt(0) - 0x660}');
    final n = int.tryParse(plain);
    return n == null || n < 0 ? null : n.clamp(0, most);
  }
}

final makeUpProvider = StateNotifierProvider<MakeUpNotifier, MakeUp>((ref) {
  ref.watch(authUserIdProvider);
  return MakeUpNotifier(ref.read(currentUserIdProvider));
});

/// Stays on this phone, one for each account: never backed up, shared, scored
/// or read by the coach's model.
class MakeUpNotifier extends StateNotifier<MakeUp> {
  final String _key;
  MakeUpNotifier(String user)
      : _key = keyFor(user),
        super(_load(keyFor(user)));

  static String keyFor(String user) => 'makeUp_$user';

  static MakeUp _load(String key) {
    final j = Hive.box('settings').get(key);
    if (j is! Map) return const MakeUp();
    Map<String, int> numbers(Object? from) => {
          for (final e in (from is Map ? from : const {}).entries)
            if (MakeUp.kinds.contains(e.key) && e.value is int && e.value > 0) '${e.key}': e.value as int,
        };
    return MakeUp(left: numbers(j['left']), done: numbers(j['done']));
  }

  void _set(MakeUp next) {
    state = next;
    Hive.box('settings').put(_key, {'left': next.left, 'done': next.done});
  }

  void write(String kind, int left) => _set(MakeUp(left: {...state.left, kind: left.clamp(0, MakeUp.most)}, done: state.done));

  /// One made up. What comes back takes that one back.
  void Function() one(String kind) {
    if (state.leftOf(kind) == 0) return () {};
    void move(int by) => _set(MakeUp(
          left: {...state.left, kind: (state.leftOf(kind) - by).clamp(0, MakeUp.most)},
          done: {...state.done, kind: ((state.done[kind] ?? 0) + by).clamp(0, 1 << 30)},
        ));
    move(1);
    return () {
      if (mounted) move(-1);
    };
  }
}
