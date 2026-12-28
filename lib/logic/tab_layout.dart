import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// How the user arranged the notebook's tabs: their order, and the ones put
/// away. A tab put away only stops showing; nothing written in it is lost.
/// [group] is 'top' for the tabs along the top, or 'side_<corner>' for one
/// corner's pages.
class TabLayout {
  final Map<String, List<String>> order;
  final Map<String, Set<String>> hidden;
  const TabLayout(this.order, this.hidden);

  /// [ids] in the user's order (new ones keep their place at the end), without
  /// the ones put away, but never empty and never without what is [fixed].
  List<String> arrange(String group, List<String> ids, {Set<String> fixed = const {}}) {
    final mine = order[group] ?? const [];
    final sorted = [...ids]..sort((a, b) {
        final i = mine.indexOf(a), j = mine.indexOf(b);
        if (i < 0 && j < 0) return ids.indexOf(a).compareTo(ids.indexOf(b));
        if (i < 0) return 1;
        if (j < 0) return -1;
        return i.compareTo(j);
      });
    // What is fixed keeps its own place at the head.
    final head = [for (final f in ids) if (fixed.contains(f)) f];
    final rest = [for (final id in sorted) if (!fixed.contains(id) && !(hidden[group]?.contains(id) ?? false)) id];
    final shown = [...head, ...rest];
    return shown.isEmpty ? ids.take(1).toList() : shown;
  }

  bool isHidden(String group, String id) => hidden[group]?.contains(id) ?? false;
}

class TabLayoutNotifier extends StateNotifier<TabLayout> {
  TabLayoutNotifier() : super(_read());

  static Box get _box => Hive.box('settings');

  static TabLayout _read() {
    final raw = _box.get('tabLayout');
    final order = <String, List<String>>{}, hidden = <String, Set<String>>{};
    if (raw is Map) {
      for (final e in raw.entries) {
        final v = e.value;
        if (v is Map) {
          order['${e.key}'] = [for (final x in (v['order'] as List? ?? const [])) '$x'];
          hidden['${e.key}'] = {for (final x in (v['hidden'] as List? ?? const [])) '$x'};
        }
      }
    }
    return TabLayout(order, hidden);
  }

  void save(String group, List<String> order, Set<String> hidden) {
    final o = {...state.order, group: order}, h = {...state.hidden, group: hidden};
    state = TabLayout(o, h);
    _box.put('tabLayout', {for (final g in o.keys) g: {'order': o[g], 'hidden': (h[g] ?? const <String>{}).toList()}});
  }
}

final tabLayoutProvider = StateNotifierProvider<TabLayoutNotifier, TabLayout>((ref) => TabLayoutNotifier());
