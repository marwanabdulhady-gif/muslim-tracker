import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider;
import 'app_providers.dart' show currentUserIdProvider;

/// A married man's quiet corner. It's off until he opens it, and stays on this
/// phone: its key isn't among those that are backed up.
class Bayti {
  final bool on, asked; // asked: he was offered it, and answered
  final String day; // the day [picked] is of
  final List<int> picked; // ideas he means to do, by their place in baytiIdeas
  final int ayah; // where the home stopped in Al-Baqarah
  final bool begun, finished;
  const Bayti({this.on = false, this.asked = false, this.day = '', this.picked = const [], this.ayah = 1, this.begun = false, this.finished = false});

  List<int> pickedOn(String d) => d == day ? picked : const [];

  Bayti copyWith({bool? on, bool? asked, String? day, List<int>? picked, int? ayah, bool? begun, bool? finished}) => Bayti(
      on: on ?? this.on, asked: asked ?? this.asked, day: day ?? this.day, picked: picked ?? this.picked, ayah: ayah ?? this.ayah, begun: begun ?? this.begun, finished: finished ?? this.finished);
}

final baytiProvider = StateNotifierProvider<BaytiNotifier, Bayti>((ref) {
  ref.watch(authUserIdProvider);
  return BaytiNotifier(ref.read(currentUserIdProvider));
});

class BaytiNotifier extends StateNotifier<Bayti> {
  final String _key; // one for each account that uses this phone
  BaytiNotifier(String user)
      : _key = keyFor(user),
        super(_load(keyFor(user)));

  static String keyFor(String user) => 'baytiCorner_$user';

  static Bayti _load(String key) {
    final j = Hive.box('settings').get(key);
    if (j is! Map) return const Bayti();
    return Bayti(
      on: j['on'] == true,
      asked: j['asked'] == true,
      day: '${j['day'] ?? ''}',
      picked: (j['picked'] as List? ?? const []).cast<int>(),
      ayah: ((j['ayah'] as num?)?.toInt() ?? 1).clamp(1, 286),
      begun: j['begun'] == true,
      finished: j['finished'] == true,
    );
  }

  void _set(Bayti next) {
    state = next;
    Hive.box('settings').put(_key, {'on': next.on, 'asked': next.asked, 'day': next.day, 'picked': next.picked, 'ayah': next.ayah, 'begun': next.begun, 'finished': next.finished});
  }

  void open() => _set(state.copyWith(on: true, asked: true));
  void notNow() => _set(state.copyWith(asked: true));

  /// Closes the corner and forgets what was in it.
  void close() => _set(const Bayti(asked: true));

  void pick(String day, int idea) {
    final now = state.pickedOn(day);
    _set(state.copyWith(day: day, picked: now.contains(idea) ? [for (final i in now) if (i != idea) i] : [...now, idea]));
  }

  void stopAt(int ayah) => _set(state.copyWith(ayah: ayah, begun: true, finished: false));
  void restart() => _set(state.copyWith(ayah: 1, begun: false, finished: false));
  void finish() => _set(state.copyWith(ayah: 1, begun: false, finished: true));
}
