import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show dayKey;
import 'prayer_schedule.dart' show timeProvider;
import 'tab_layout.dart';

/// Notices a corner's page that is opened most days, so the guide may ask once
/// whether to pin it to the top row. It never moves anything by itself, and
/// what it counts stays on the phone: which page, on which of the last days.
class PinIdea extends StateNotifier<String?> {
  final Ref _ref;
  PinIdea(this._ref) : super(null) {
    look(_ref.read(timeProvider));
  }

  static const _days = 'pageDays', _asked = 'pinAsked';
  static const within = 7, enough = 5;
  static Box get _box => Hive.box('settings');

  /// [page] was opened on [day].
  void opened(String page, DateTime day) {
    final raw = _box.get(_days), all = <String, List<String>>{
      if (raw is Map)
        for (final e in raw.entries) '${e.key}': [for (final d in (e.value as List? ?? const [])) '$d'],
    };
    final last = {for (var i = 0; i < within; i++) dayKey(DateTime(day.year, day.month, day.day - i))};
    final mine = {...?all[page], dayKey(day)};
    if (all[page]?.contains(dayKey(day)) ?? false) return look(day);
    all[page] = mine.where(last.contains).toList();
    all.removeWhere((_, days) => !days.any(last.contains));
    _box.put(_days, all);
    look(day);
  }

  /// What may be suggested on [day], if anything.
  void look(DateTime day) {
    final raw = _box.get(_days), asked = [...?(_box.get(_asked) as List?)?.map((e) => '$e')], layout = _ref.read(tabLayoutProvider);
    if (raw is! Map || layout.pins.length >= TabLayout.mostPins) return _say(null);
    final last = {for (var i = 0; i < within; i++) dayKey(DateTime(day.year, day.month, day.day - i))};
    String? best;
    var most = enough - 1;
    for (final e in raw.entries) {
      final id = '${e.key}', n = (e.value as List? ?? const []).where((d) => last.contains('$d')).length;
      if (n > most && !asked.contains(id) && !layout.pins.contains(id)) {
        best = id;
        most = n;
      }
    }
    _say(best);
  }

  void _say(String? page) {
    if (state != page) state = page;
  }

  /// Answered, either way: it isn't asked about that page again.
  void answered(String page) {
    _box.put(_asked, {...?(_box.get(_asked) as List?)?.map((e) => '$e'), page}.toList());
    _say(null);
  }
}

final pinIdeaProvider = StateNotifierProvider<PinIdea, String?>((ref) => PinIdea(ref));
