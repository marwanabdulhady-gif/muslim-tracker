import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../providers/app_providers.dart' show currentUserIdProvider;
import '../../services/tile_copy.dart';
import 'expenses.dart' show expenseCurrencies, expensesProvider;
import 'synced_doc.dart' show authUserIdProvider, dayKey, putAt;

/// What is kept under the tile.
enum TinKind { cash, gold, shares }

/// Gold as people buy it. A pound is eight grams of 21.
enum GoldKind { guinea, bangle, ring, bar }

const goldKarats = [18, 21, 22, 24];

double _num(Object? v) => v is num && v.isFinite && v >= 0 ? v.toDouble() : 0;
String _text(Object? v) => v is String ? v : '';

/// One thing that was put there. Only written down: nothing is moved.
@immutable
class TinItem {
  final String id;
  final TinKind kind;
  final String name; // where the cash is, or the company
  final double amount; // cash
  final GoldKind gold;
  final double grams;
  final int karat;
  final double count; // how many shares, or pieces of gold
  final double price; // what one share is worth
  final String cur; // of the cash or the shares
  final String priced; // the day of [price]
  final String day; // put there
  const TinItem({required this.id, required this.kind, this.name = '', this.amount = 0, this.gold = GoldKind.bangle, this.grams = 0, this.karat = 21, this.count = 0, this.price = 0, this.cur = '', this.priced = '', this.day = ''});

  int get pieces => count < 1 ? 1 : count.round();

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        if (name.isNotEmpty) 'name': name,
        'day': day,
        ...switch (kind) {
          TinKind.cash => {'amount': amount, 'cur': cur},
          TinKind.gold => {'gold': gold.name, 'grams': grams, 'karat': karat, 'count': count},
          TinKind.shares => {'count': count, 'price': price, 'cur': cur, 'priced': priced},
        },
      };

  static TinItem? read(Object? j) {
    if (j is! Map) return null;
    final id = _text(j['id']), kind = TinKind.values.asNameMap()[j['kind']];
    if (id.isEmpty || kind == null) return null;
    final karat = j['karat'];
    return TinItem(
      id: id,
      kind: kind,
      name: _text(j['name']),
      amount: _num(j['amount']),
      gold: GoldKind.values.asNameMap()[j['gold']] ?? GoldKind.bangle,
      grams: _num(j['grams']),
      karat: goldKarats.contains(karat) ? karat as int : 21,
      count: _num(j['count']),
      price: _num(j['price']),
      cur: _text(j['cur']),
      priced: _text(j['priced']),
      day: _text(j['day']),
    );
  }

  TinItem copyWith({double? price, String? priced}) =>
      TinItem(id: id, kind: kind, name: name, amount: amount, gold: gold, grams: grams, karat: karat, count: count, price: price ?? this.price, cur: cur, priced: priced ?? this.priced, day: day);
}

/// What a gram of one karat was worth on [day], as the person wrote it.
@immutable
class GramPrice {
  final double price;
  final String day, cur;
  const GramPrice(this.price, this.day, this.cur);

  Map<String, dynamic> toJson() => {'price': price, 'day': day, 'cur': cur};
  static GramPrice? read(Object? j) => j is Map && _num(j['price']) > 0 ? GramPrice(_num(j['price']), _text(j['day']), _text(j['cur'])) : null;
}

/// What something is worth, in its own currency.
typedef Worth = ({double amount, String cur, String day});

/// A tin: what is in it, what gold was worth, and what is written on its lid.
@immutable
class Tin {
  final List<TinItem> items;
  final Map<int, GramPrice> grams; // by karat
  final String label;
  const Tin({this.items = const [], this.grams = const {}, this.label = ''});

  bool get empty => items.isEmpty;
  List<TinItem> of(TinKind k) => [for (final i in items) if (i.kind == k) i];

  /// Null while there's no price for it.
  Worth? worth(TinItem i) {
    switch (i.kind) {
      case TinKind.cash:
        return (amount: i.amount, cur: i.cur, day: '');
      case TinKind.gold:
        final g = grams[i.karat];
        return g == null ? null : (amount: i.grams * g.price, cur: g.cur, day: g.day);
      case TinKind.shares:
        return i.price <= 0 ? null : (amount: i.count * i.price, cur: i.cur, day: i.priced);
    }
  }

  /// Each currency by itself: one is never turned into another.
  Map<String, double> total([TinKind? k]) {
    final out = <String, double>{};
    for (final i in items) {
      if (k != null && i.kind != k) continue;
      if (worth(i) case final w?) out[w.cur] = (out[w.cur] ?? 0) + w.amount;
    }
    return out;
  }

  bool unpriced([TinKind? k]) => items.any((i) => (k == null || i.kind == k) && worth(i) == null);

  /// The oldest price anything here goes by.
  String get asOf => items.map((i) => worth(i)?.day ?? '').where((d) => d.isNotEmpty).fold('', (a, b) => a.isEmpty || b.compareTo(a) < 0 ? b : a);

  /// What a gram of [karat] would be by the other karats, to begin from.
  double? gramLike(int karat) {
    if (grams[karat] case final g?) return g.price;
    final near = grams.entries.toList()..sort((a, b) => b.value.day.compareTo(a.value.day));
    return near.isEmpty ? null : near.first.value.price * karat / near.first.key;
  }

  Tin copyWith({List<TinItem>? items, Map<int, GramPrice>? grams, String? label}) => Tin(items: items ?? this.items, grams: grams ?? this.grams, label: label ?? this.label);

  Map<String, dynamic> toJson() => {
        'items': [for (final i in items) i.toJson()],
        'grams': pricesJson,
        if (label.isNotEmpty) 'label': label,
      };
  Map<String, dynamic> get pricesJson => {for (final e in grams.entries) '${e.key}': e.value.toJson()};

  static Map<int, GramPrice> readPrices(Object? j) => {
        if (j is Map)
          for (final e in j.entries)
            if (int.tryParse('${e.key}') case final k? when goldKarats.contains(k))
              if (GramPrice.read(e.value) case final g?) k: g,
      };

  static Tin read(Object? j) => j is! Map
      ? const Tin()
      : Tin(
          items: j['items'] is List ? [for (final i in j['items'] as List) if (TinItem.read(i) case final x?) x] : const [],
          grams: readPrices(j['grams']),
          label: _text(j['label']),
        );
}

/// Whose tin it is: one's own, or the house's.
enum Whose { mine, ours }

@immutable
class TileDoc {
  final Tin mine, ours;
  final bool copy; // one is kept in the account too, because they asked
  final bool waits; // the last change hasn't reached it yet
  const TileDoc({this.mine = const Tin(), this.ours = const Tin(), this.copy = false, this.waits = false});

  Tin of(Whose w) => w == Whose.mine ? mine : ours;
  bool get empty => mine.empty && ours.empty;
  TileDoc copyWith({Tin? mine, Tin? ours, bool? copy, bool? waits}) => TileDoc(mine: mine ?? this.mine, ours: ours ?? this.ours, copy: copy ?? this.copy, waits: waits ?? this.waits);

  Map<String, dynamic> toJson() => {'mine': mine.toJson(), 'ours': ours.toJson(), 'copy': copy, 'waits': waits};
  static TileDoc read(Map j) => TileDoc(mine: Tin.read(j['mine']), ours: Tin.read(j['ours']), copy: j['copy'] == true, waits: j['waits'] == true);
}

/// «تحت البلاطة»: what someone has put by. It stays on this phone.
///
/// It is NOT one of the `user_docs`: everything in that box goes up with the
/// account's backup by itself. It is kept among the phone's own things, under a
/// key that isn't backed up, one for each account that uses the phone. A copy
/// goes to the account only after [keepCopy], and comes off it with [dropCopy].
/// The guide, the connected assistants and the exports never read it.
final tileProvider = StateNotifierProvider<TileNotifier, TileDoc>((ref) {
  ref.watch(authUserIdProvider);
  return TileNotifier(ref.read(currentUserIdProvider), ref.watch(tileRemoteProvider));
});

/// The currency a new thing starts with: the one of «مصاريفي».
final tileCurrencyProvider = Provider<String>((ref) {
  final c = ref.watch(expensesProvider.select((d) => d.currency));
  return expenseCurrencies.contains(c) ? c : expenseCurrencies.first;
});

class TileNotifier extends StateNotifier<TileDoc> {
  final String _key;
  final TileRemote remote;
  Timer? _soon;
  Future<void>? _sending;
  bool _again = false;
  TileNotifier(String user, this.remote)
      : _key = keyFor(user),
        super(_load(keyFor(user)));

  static String keyFor(String user) => 'tile_$user';

  static TileDoc _load(String key) {
    final raw = Hive.box('settings').get(key);
    if (raw is! String) return const TileDoc();
    try {
      return TileDoc.read(jsonDecode(raw) as Map);
    } catch (e) {
      debugPrint('tile: unreadable: $e');
      return const TileDoc();
    }
  }

  /// Nothing was ever written here on this phone.
  bool get fresh => !Hive.box('settings').containsKey(_key);

  void _save(TileDoc d, {bool send = true}) {
    state = d.copy && send ? d.copyWith(waits: true) : d;
    Hive.box('settings').put(_key, jsonEncode(state.toJson()));
    if (!state.copy || !send) return;
    _soon?.cancel();
    _soon = Timer(const Duration(seconds: 2), sendCopy);
  }

  void _tin(Whose w, Tin t) => _save(w == Whose.mine ? state.copyWith(mine: t) : state.copyWith(ours: t));

  static String newId() => 't${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}';

  /// Puts [item] in, or in the place of the one with its id. A gram's price
  /// goes for all the gold of that karat.
  void put(Whose w, TinItem item, {GramPrice? gram}) {
    final t = state.of(w), at = t.items.indexWhere((i) => i.id == item.id);
    _tin(
        w,
        t.copyWith(
          items: at < 0 ? [...t.items, item] : [for (final i in t.items) i.id == item.id ? item : i],
          grams: gram == null ? null : {...t.grams, item.karat: gram},
        ));
  }

  /// What comes back undoes it.
  void Function() remove(Whose w, String id) {
    final t = state.of(w), at = t.items.indexWhere((i) => i.id == id);
    if (at < 0) return () {};
    final gone = t.items[at];
    _tin(w, t.copyWith(items: [for (final i in t.items) if (i.id != id) i]));
    return () {
      final now = mounted ? state.of(w) : null;
      if (now != null && now.items.every((i) => i.id != id)) _tin(w, now.copyWith(items: putAt(now.items, at, gone)));
    };
  }

  /// New prices: of a gram by karat, and of a share by its item.
  void price(Whose w, {Map<int, GramPrice> grams = const {}, Map<String, double> shares = const {}, required DateTime now}) {
    final t = state.of(w), day = dayKey(now);
    _tin(w, t.copyWith(grams: {...t.grams, ...grams}, items: [for (final i in t.items) shares[i.id] == null ? i : i.copyWith(price: shares[i.id], priced: day)]));
  }

  void label(Whose w, String text) => _tin(w, state.of(w).copyWith(label: text.trim()));

  // ------------------------------------------------------- the copy, if asked

  /// Keeps a copy in the account from now on. Throws when it can't be kept yet.
  Future<void> keepCopy() async {
    await remote.write(_copied(state));
    if (mounted) _save(state.copyWith(copy: true, waits: false), send: false);
  }

  /// Takes the copy off the account; what is on the phone stays.
  Future<void> dropCopy() async {
    _soon?.cancel();
    await _sending;
    await remote.clear();
    if (mounted) _save(state.copyWith(copy: false, waits: false), send: false);
  }

  static Map<String, dynamic> _copied(TileDoc d) => {'mine': d.mine.toJson(), 'ours': d.ours.toJson()};

  /// Sends what hasn't reached the account. Quiet when there's no connection:
  /// it's tried again with the next change, and when the page opens.
  Future<void> sendCopy() {
    if (_sending != null) {
      _again = true;
      return _sending!;
    }
    return _sending = _send().whenComplete(() {
      _sending = null;
      if (_again && mounted) {
        _again = false;
        sendCopy();
      }
    });
  }

  Future<void> _send() async {
    if (!mounted || !state.copy || !state.waits) return;
    final sent = state;
    try {
      await remote.write(_copied(sent));
      if (mounted && identical(state, sent)) _save(state.copyWith(waits: false), send: false);
    } catch (e) {
      debugPrint('tile: copy not sent: $e');
    }
  }

  /// On a phone where nothing was written yet: brings back the copy, if there
  /// is one. Says whether it did.
  Future<bool> bringBack() async {
    if (!fresh) return false;
    try {
      final j = await remote.read();
      if (j == null || !mounted || !fresh) return false;
      _save(TileDoc.read(j).copyWith(copy: true, waits: false), send: false);
      return !state.empty;
    } catch (e) {
      debugPrint('tile: no copy read: $e');
      return false;
    }
  }

  @override
  void dispose() {
    _soon?.cancel();
    super.dispose();
  }
}
