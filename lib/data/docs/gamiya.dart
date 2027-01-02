import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'house_jar.dart' show monthKey;
import 'synced_doc.dart';

/// A gam'iya: people pay a share each month, week or day and take turns to
/// receive it all.
/// This is its notebook only: whose turn it is and who has paid, as the person
/// wrote it. No money is held or moved, and there are no fees and no interest.

/// Who it is among.
enum GamiyaWith { family, friends }

/// How often a turn comes round. The small ones inside a house go by the week,
/// or even by the day.
enum GamiyaEvery { month, week, day }

/// How the turns are put in order.
enum GamiyaOrder { draw, need, agree }

/// Someone's share. A person may have more than one.
@immutable
class GamiyaSeat {
  final String id, name;
  final int quarters; // 4 is a whole share
  final bool me;
  final int turn; // the month it receives in, from 0
  final int first; // the one it had before turns were changed
  const GamiyaSeat({required this.id, required this.name, this.quarters = 4, this.me = false, this.turn = 0, int? first}) : first = first ?? turn;

  bool get moved => turn != first;
  GamiyaSeat copyWith({String? name, int? quarters, int? turn, int? first}) =>
      GamiyaSeat(id: id, name: name ?? this.name, quarters: quarters ?? this.quarters, me: me, turn: turn ?? this.turn, first: first ?? this.first);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'quarters': quarters, 'me': me, 'turn': turn, 'first': first};
  static GamiyaSeat? read(Object? j) {
    if (j is! Map || j['id'] is! String || j['name'] is! String) return null;
    final q = j['quarters'], turn = j['turn'] is int ? j['turn'] as int : 0;
    return GamiyaSeat(id: j['id'] as String, name: j['name'] as String, quarters: q == 1 || q == 2 ? q as int : 4, me: j['me'] == true, turn: turn, first: j['first'] is int ? j['first'] as int : turn);
  }
}

@immutable
class Gamiya {
  final String id, name;
  final GamiyaWith among;
  final GamiyaEvery every;
  final int share; // a whole share, each time
  final String unit; // riyals, pounds: as they say it
  final DateTime start; // the first month, or the day of the first turn
  final int day; // of the month, when the shares are due; not for weeks and days
  final GamiyaOrder order;
  final String keeper; // the seat of whoever keeps the book
  final String deal; // what they agreed on, in their words
  final List<GamiyaSeat> seats;
  final Map<String, bool> paid; // "0|seat": its share of that month
  final Map<String, bool> handed; // "0": the month's money reached its owner
  final Map<String, String> later; // "0|seat": the day they asked for instead
  const Gamiya({
    required this.id,
    required this.name,
    this.among = GamiyaWith.family,
    this.every = GamiyaEvery.month,
    required this.share,
    required this.unit,
    required this.start,
    this.day = 1,
    this.order = GamiyaOrder.draw,
    this.keeper = '',
    this.deal = '',
    this.seats = const [],
    this.paid = const {},
    this.handed = const {},
    this.later = const {},
  });

  int get quarters => seats.fold(0, (n, s) => n + s.quarters);

  /// One turn for each whole share. They're called months all through, and are
  /// weeks or days in the small ones.
  int get months => (quarters / 4).ceil();

  /// What one receives in a month where all is paid: everyone's shares.
  num get pot => share * quarters / 4;
  num due(GamiyaSeat s) => share * s.quarters / 4;
  GamiyaSeat? seat(String id) => seats.where((s) => s.id == id).firstOrNull;
  List<GamiyaSeat> get mine => [for (final s in seats) if (s.me) s];
  bool get iKeep => seat(keeper)?.me ?? false;

  int get _step => every == GamiyaEvery.week ? 7 : 1;

  DateTime month(int i) => every == GamiyaEvery.month ? DateTime(start.year, start.month + i) : DateTime(start.year, start.month, start.day + i * _step);

  /// The month of [now], from 0: below it, not begun; [months] or more, over.
  int at(DateTime now) => every == GamiyaEvery.month ? (now.year - start.year) * 12 + now.month - start.month : (DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(start.year, start.month, start.day)).inDays / _step).floor();
  List<GamiyaSeat> turn(int i) => [for (final s in seats) if (s.turn == i) s];

  /// Those who had [i] before the turns were changed.
  List<GamiyaSeat> struck(int i) => [for (final s in seats) if (s.first == i && s.turn != i) s];

  bool hasPaid(int i, String seat) => paid['$i|$seat'] == true;
  bool isHanded(int i) => handed['$i'] == true;
  List<GamiyaSeat> owing(int i) => [for (final s in seats) if (!hasPaid(i, s.id)) s];
  int paidCount(int i) => seats.length - owing(i).length;

  /// When [seat]'s share of month [i] is due: the day they all agreed on, or
  /// the later one it asked for.
  DateTime dueOn(int i, [String seat = '']) => DateTime.tryParse(later['$i|$seat'] ?? '') ?? (every == GamiyaEvery.month ? DateTime(start.year, start.month + i, day) : month(i));

  bool get over => seats.isNotEmpty && [for (var i = 0; i < months; i++) i].every(isHanded);

  /// Those [s] could change turns with: the same share, in a month still to
  /// come. Only the earlier ones, unless [any].
  List<GamiyaSeat> canSwap(GamiyaSeat s, DateTime now, {bool any = false}) {
    final from = at(now);
    if (s.turn <= from) return const [];
    return [
      for (final o in seats)
        if (o.id != s.id && o.quarters == s.quarters && o.turn > from && o.turn != s.turn && (any || o.turn < s.turn) && !(s.me && o.me)) o,
    ]..sort((a, b) => a.turn.compareTo(b.turn));
  }

  Gamiya copyWith({String? name, GamiyaWith? among, GamiyaEvery? every, int? share, String? unit, DateTime? start, int? day, GamiyaOrder? order, String? keeper, String? deal, List<GamiyaSeat>? seats, Map<String, bool>? paid, Map<String, bool>? handed, Map<String, String>? later}) => Gamiya(
        id: id,
        name: name ?? this.name,
        among: among ?? this.among,
        every: every ?? this.every,
        share: share ?? this.share,
        unit: unit ?? this.unit,
        start: start ?? this.start,
        day: day ?? this.day,
        order: order ?? this.order,
        keeper: keeper ?? this.keeper,
        deal: deal ?? this.deal,
        seats: seats ?? this.seats,
        paid: paid ?? this.paid,
        handed: handed ?? this.handed,
        later: later ?? this.later,
      );

  /// Only maps and things with an id: two phones' copies are combined by them,
  /// and a tick taken off stays off.
  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'among': among.name,
        'share': share,
        'unit': unit,
        // a book by the month is written just as it was before there were others
        if (every != GamiyaEvery.month) 'every': every.name,
        'start': every == GamiyaEvery.month ? monthKey(start) : dayKey(start),
        'day': day,
        'order': order.name,
        'keeper': keeper,
        'deal': deal,
        'seats': [for (final s in seats) s.toJson()],
        'paid': paid,
        'handed': handed,
        'later': later,
      };

  static Gamiya? read(Object? j) {
    if (j is! Map || j['id'] is! String || j['share'] is! int) return null;
    final every = GamiyaEvery.values.asNameMap()[j['every']] ?? GamiyaEvery.month;
    final start = DateTime.tryParse(every == GamiyaEvery.month ? '${j['start']}-01' : '${j['start']}'), seats = (j['seats'] is List ? j['seats'] as List : const []).map(GamiyaSeat.read).nonNulls.toList();
    if (start == null || seats.isEmpty) return null;
    Map<String, V> map<V>(Object? m) => {if (m is Map) for (final e in m.entries) if (e.value is V) '${e.key}': e.value as V};
    return Gamiya(
      id: j['id'] as String,
      name: '${j['name'] ?? ''}',
      among: GamiyaWith.values.asNameMap()[j['among']] ?? GamiyaWith.family,
      every: every,
      share: j['share'] as int,
      unit: '${j['unit'] ?? ''}',
      start: start,
      day: j['day'] is int ? (j['day'] as int).clamp(1, 28) : 1,
      order: GamiyaOrder.values.asNameMap()[j['order']] ?? GamiyaOrder.agree,
      keeper: '${j['keeper'] ?? ''}',
      deal: '${j['deal'] ?? ''}',
      seats: seats,
      paid: map<bool>(j['paid']),
      handed: map<bool>(j['handed']),
      later: map<String>(j['later']),
    );
  }
}

/// Puts the seats into months of one whole share each: halves and quarters
/// share a month. By chance if [chance] is given, or else as they were written.
List<GamiyaSeat> inTurns(List<GamiyaSeat> seats, {math.Random? chance}) {
  final order = [...seats];
  if (chance != null) order.shuffle(chance);
  final months = <List<GamiyaSeat>>[];
  for (final s in order) {
    final at = months.indexWhere((m) => m.fold(0, (n, x) => n + x.quarters) + s.quarters <= 4);
    at < 0 ? months.add([s]) : months[at].add(s);
  }
  if (chance != null) months.shuffle(chance);
  final turn = {for (final (i, m) in months.indexed) for (final s in m) s.id: i};
  return [for (final s in seats) s.copyWith(turn: turn[s.id], first: turn[s.id])];
}

@immutable
class GamiyaDoc {
  final List<Gamiya> all;
  final Map<String, bool> gone; // rubbed out, and not to come back from another phone
  const GamiyaDoc({this.all = const [], this.gone = const {}});
}

/// Saved with the account, like the house's jar. It stays the account's own:
/// the names and amounts in it are shown to nobody else.
final gamiyaProvider = StateNotifierProvider<GamiyaNotifier, GamiyaDoc>((ref) {
  ref.watch(authUserIdProvider);
  return GamiyaNotifier();
});

class GamiyaNotifier extends SyncedDocNotifier<GamiyaDoc> {
  GamiyaNotifier() : super('gamiya', const GamiyaDoc());

  @override
  GamiyaDoc decode(Map<String, dynamic> json) {
    final gone = {if (json['gone'] case final Map m) for (final e in m.entries) if (e.value == true) '${e.key}': true};
    return GamiyaDoc(all: [if (json['all'] case final List l) for (final j in l) if (Gamiya.read(j) case final g? when !gone.containsKey(g.id)) g], gone: gone);
  }

  @override
  Map<String, dynamic> encode(GamiyaDoc value) => {
        'all': [for (final g in value.all) g.toJson()],
        'gone': value.gone,
      };

  void add(Gamiya g) => save(GamiyaDoc(all: [...state.all, g], gone: state.gone));

  void change(String id, Gamiya Function(Gamiya) how) => save(GamiyaDoc(all: [for (final g in state.all) g.id == id ? how(g) : g], gone: state.gone));

  void pay(String id, int month, String seat, bool yes) => change(id, (g) => g.copyWith(paid: {...g.paid, '$month|$seat': yes}));

  void hand(String id, int month, bool yes) => change(id, (g) => g.copyWith(handed: {...g.handed, '$month': yes}));

  void postpone(String id, int month, String seat, DateTime? to) => change(id, (g) => g.copyWith(later: {...g.later, '$month|$seat': to == null ? '' : dayKey(to)}));

  /// Both have said yes: each takes the other's month. What comes back undoes it.
  void Function() swap(String id, String a, String b) {
    void turn() => change(id, (g) {
          final x = g.seat(a), y = g.seat(b);
          if (x == null || y == null || x.quarters != y.quarters) return g;
          return g.copyWith(seats: [for (final s in g.seats) s.id == a ? s.copyWith(turn: y.turn) : s.id == b ? s.copyWith(turn: x.turn) : s]);
        });
    turn();
    return () {
      if (mounted) turn();
    };
  }

  /// What comes back brings it again.
  void Function() remove(String id) {
    final at = state.all.indexWhere((g) => g.id == id);
    if (at < 0) return () {};
    final was = state.all[at];
    save(GamiyaDoc(all: [for (final g in state.all) if (g.id != id) g], gone: {...state.gone, id: true}));
    return () {
      if (!mounted || state.all.any((g) => g.id == id)) return;
      save(GamiyaDoc(all: putAt(state.all, at, was), gone: {...state.gone, id: false}));
    };
  }
}

/// A share of mine that is near and not ticked: for a word on the day's page, to
/// nobody else. By the month it speaks three days ahead, by the week the day
/// before, and by the day only on the day. Once answered it keeps quiet about
/// that turn.
({Gamiya gamiya, int month, int days})? gamiyaDue(GamiyaDoc doc, DateTime now, {required bool Function(String key) heard}) {
  final today = DateTime(now.year, now.month, now.day);
  for (final g in doc.all) {
    final (ahead, back) = switch (g.every) { GamiyaEvery.month => (3, 1), GamiyaEvery.week => (1, 4), GamiyaEvery.day => (0, 14) };
    for (var i = g.at(now) - back; i <= g.at(now) + 1; i++) {
      if (i < 0 || i >= g.months) continue;
      for (final s in g.mine) {
        if (g.hasPaid(i, s.id)) continue;
        final on = g.dueOn(i, s.id), days = DateTime.utc(on.year, on.month, on.day).difference(DateTime.utc(today.year, today.month, today.day)).inDays;
        if (days >= 0 && days <= ahead && !heard(gamiyaHeardKey(g, i, on))) return (gamiya: g, month: i, days: days);
      }
    }
  }
  return null;
}

String gamiyaHeardKey(Gamiya g, int month, DateTime on) => '${g.id}|$month|${dayKey(on)}';
