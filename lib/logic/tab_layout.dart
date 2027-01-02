import 'package:flutter/foundation.dart' show setEquals;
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

  /// The corners' pages that have a tab of their own in the top row too.
  List<String> get pins => order[pinned] ?? const [];
  static const pinned = 'pins';

  /// A pinned page's id in the top row.
  static String pinId(String page) => 'page_$page';
  static String? pageOf(String id) => id.startsWith('page_') ? id.substring(5) : null;

  /// How many pages may be pinned: more than that and no name could be read.
  static const mostPins = 3;

  /// The quiet arrangement: the day, worship and tasks.
  static const calm = {'day', 'rug', 'desk'};

  /// Which ready arrangement this is, of the corners in [all]; or the user's own.
  TabShape shape(List<String> all) {
    final away = {for (final id in all) if (isHidden('top', id)) id}, mine = order['top'] ?? const [];
    final kept = [for (final id in mine) if (all.contains(id)) id], plain = [for (final id in all) if (kept.contains(id)) id];
    if (pins.isNotEmpty || kept.join(',') != plain.join(',')) return TabShape.mine;
    if (away.isEmpty) return TabShape.full;
    return setEquals(away, {...all}..removeAll(calm)) ? TabShape.calm : TabShape.mine;
  }
}

/// The ready arrangements of the top row, and the user's own.
enum TabShape { calm, full, mine }

class TabLayoutNotifier extends StateNotifier<TabLayout> {
  TabLayoutNotifier() : super(_read());

  static Box get _box => Hive.box('settings');

  static TabLayout _read() => _parse(_box.get('tabLayout'));

  static TabLayout _parse(Object? raw) {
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

  void save(String group, List<String> order, Set<String> hidden) => _set(TabLayout({...state.order, group: order}, {...state.hidden, group: hidden}));

  void _set(TabLayout to) {
    state = to;
    _box.put('tabLayout', _map(to));
  }

  static Map<String, dynamic> _map(TabLayout t) => {for (final g in t.order.keys) g: {'order': t.order[g], 'hidden': (t.hidden[g] ?? const <String>{}).toList()}};

  /// Gives [page] a tab in the top row, right after the day. [row] is the row
  /// as it is now, with the tabs put away in their places.
  void pin(String page, List<String> row) {
    if (state.pins.contains(page) || state.pins.length >= TabLayout.mostPins) return;
    final id = TabLayout.pinId(page), day = row.contains('day') ? 1 : 0;
    _set(TabLayout({
      ...state.order,
      TabLayout.pinned: [...state.pins, page],
      'top': [...row.take(day), id, ...row.skip(day).where((x) => x != id)],
    }, state.hidden));
  }

  /// Back to being a page of its corner only.
  void unpin(String page) {
    final id = TabLayout.pinId(page);
    _set(TabLayout({
      ...state.order,
      TabLayout.pinned: [...state.pins]..remove(page),
      'top': [...?state.order['top']]..remove(id),
    }, {...state.hidden, 'top': {...?state.hidden['top']}..remove(id)}));
  }

  // --------------------------------------------------- ready arrangements

  static const _before = 'tabLayoutBefore';

  /// The user's own arrangement is kept, to go back to after a ready one.
  bool get canReturn => _box.get(_before) is Map;

  /// Puts the top row in a ready arrangement of [all]. The corners' own pages
  /// stay as they are.
  void use(TabShape shape, List<String> all) {
    if (shape == TabShape.mine) return;
    if (state.shape(all) == TabShape.mine) _box.put(_before, _map(state));
    _set(TabLayout({...state.order, 'top': const [], TabLayout.pinned: const []}, {
      ...state.hidden,
      'top': shape == TabShape.calm ? ({...all}..removeAll(TabLayout.calm)) : const {},
    }));
  }

  /// The user's own top row again, as it was before a ready one was picked.
  void giveBack() {
    final was = _parse(_box.get(_before));
    _box.delete(_before);
    _set(TabLayout({...state.order, for (final g in const ['top', TabLayout.pinned]) g: was.order[g] ?? const []}, {...state.hidden, 'top': was.hidden['top'] ?? const {}}));
  }
}

final tabLayoutProvider = StateNotifierProvider<TabLayoutNotifier, TabLayout>((ref) => TabLayoutNotifier());
