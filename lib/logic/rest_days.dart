import 'dart:convert';

import 'package:hijri/hijri_calendar.dart';
import 'package:hive_flutter/hive_flutter.dart';

DateTime _dayOf(DateTime t) => DateTime(t.year, t.month, t.day);
int _between(DateTime a, DateTime b) => (DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inHours / 24).round();

/// One stretch of rest from prayer, from the day it began to the moment she
/// came back.
class RestSpan {
  final DateTime from; // a day
  final DateTime? to; // null while it lasts

  /// It began after sunset, so that day's fast was whole.
  final bool fastStood;

  /// She came back during the day, so that day's fast is still owed.
  final bool lastLost;
  const RestSpan(this.from, {this.to, this.fastStood = false, this.lastLost = false});

  /// Told only so the next one can be guessed; it covers nothing.
  bool get onlyStart => to != null && !to!.isAfter(from);

  bool at(DateTime t) => !t.isBefore(from) && (to == null || t.isBefore(to!));

  /// Whether any of [day] was in it.
  bool touches(DateTime day) => !_dayOf(day).isBefore(from) && (to == null || _dayOf(day).isBefore(to!));

  Map<String, dynamic> toJson() => {'from': from.toIso8601String(), if (to != null) 'to': to!.toIso8601String(), if (fastStood) 'stood': true, if (lastLost) 'lost': true};
  static RestSpan? fromJson(Object? j) {
    if (j is! Map) return null;
    final from = DateTime.tryParse('${j['from']}');
    return from == null ? null : RestSpan(from, to: DateTime.tryParse('${j['to']}'), fastStood: j['stood'] == true, lastLost: j['lost'] == true);
  }
}

/// A woman's days of rest from prayer. They stay on this phone: they're not
/// among the settings that are backed up, and no notification mentions them.
///
/// What follows from them: prayers on those days are neither shown as missed
/// nor counted, the days of Ramadan among them are added up to be made up
/// later, and, only if she turns it on, a guess at when the next will be.
class RestDays {
  static const key = 'restDays';

  final List<RestSpan> spans; // oldest first
  final bool foresees;

  /// Days made up already, less those she added by hand.
  final int madeUp;
  const RestDays({this.spans = const [], this.foresees = false, this.madeUp = 0});

  // ------------------------------------------------------------- the days

  RestSpan? get open => spans.where((s) => s.to == null).lastOrNull;

  bool at(DateTime t) => spans.any((s) => s.at(t));
  bool touches(DateTime day) => spans.any((s) => s.touches(day));

  /// 1 on the first day; 0 when it isn't one.
  int dayNumber(DateTime now) => open == null ? 0 : _between(open!.from, now) + 1;

  RestDays begin(DateTime now, {bool fastStood = false}) =>
      open != null ? this : _with([...spans, RestSpan(_dayOf(now), fastStood: fastStood)]);

  RestDays end(DateTime now, {bool lastLost = false}) {
    final o = open;
    if (o == null) return this;
    // pressed by mistake: as if it never was
    if (_between(o.from, now) <= 0) return _with([for (final s in spans) if (s != o) s]);
    return _with([for (final s in spans) s == o ? RestSpan(o.from, to: now, fastStood: o.fastStood, lastLost: lastLost) : s]);
  }

  /// It really began on [day].
  RestDays beganOn(DateTime day) {
    final o = open;
    return o == null ? this : _with([for (final s in spans) s == o ? RestSpan(_dayOf(day)) : s]);
  }

  /// The last time began on [day], from memory.
  RestDays knowStart(DateTime day) => spans.any((s) => s.from == _dayOf(day)) ? this : _with([...spans, RestSpan(_dayOf(day), to: _dayOf(day))]);

  RestDays _with(List<RestSpan> s) =>
      RestDays(spans: [...s]..sort((a, b) => a.from.compareTo(b.from)), foresees: foresees, madeUp: madeUp);
  RestDays foresee(bool v) => RestDays(spans: spans, foresees: v, madeUp: madeUp);
  RestDays makeUp(int days) => RestDays(spans: spans, foresees: foresees, madeUp: madeUp + days);

  // ------------------------------------------------------- what comes next

  /// How long it usually lasts, once it's known; otherwise a common length.
  int get usualLength {
    final known = [for (final s in spans) if (s.to != null && !s.onlyStart) _between(s.from, s.to!)].where((n) => n >= 2 && n <= 15).toList();
    return known.isEmpty ? 6 : (_recent(known)).round();
  }

  /// Time to ask, kindly, whether she's back.
  bool asksBack(DateTime now) => open != null && dayNumber(now) > usualLength;

  DateTime? get lastStart => spans.lastOrNull?.from;

  /// About when the next one begins: a guess, from the last few.
  DateTime? next(DateTime now) {
    if (!foresees || open != null || spans.isEmpty) return null;
    final gaps = [for (var i = 1; i < spans.length; i++) _between(spans[i - 1].from, spans[i].from)].where((n) => n >= 18 && n <= 45).toList();
    final every = gaps.isEmpty ? 28 : _recent(gaps).round(), last = spans.last.from;
    final at = DateTime(last.year, last.month, last.day + every);
    return _between(at, now) > 10 ? null : at; // long past: nothing known any more
  }

  /// Days until [next]; 0 when it may be any day now.
  int? daysToNext(DateTime now) {
    final at = next(now);
    return at == null ? null : _between(now, at).clamp(0, 99);
  }

  static double _recent(List<int> n) {
    final last = n.length > 6 ? n.sublist(n.length - 6) : n;
    return last.reduce((a, b) => a + b) / last.length;
  }

  // ------------------------------------------------- fasts to be made up

  /// Days of Ramadan still to be made up. [offset] is the user's own
  /// moon-sighting correction.
  int owed(DateTime now, {int offset = 0}) {
    bool ramadan(DateTime d) => HijriCalendar.fromDate(DateTime(d.year, d.month, d.day + offset, 12)).hMonth == 9;
    final days = <DateTime>{};
    for (final s in spans) {
      if (s.onlyStart) continue;
      final end = _dayOf(s.to ?? now);
      for (var d = s.fastStood ? DateTime(s.from.year, s.from.month, s.from.day + 1) : s.from; !d.isAfter(end); d = DateTime(d.year, d.month, d.day + 1)) {
        if (d == end && s.to != null && !s.lastLost) break;
        if (ramadan(d)) days.add(d);
      }
    }
    return days.length - madeUp < 0 ? 0 : days.length - madeUp;
  }

  // -------------------------------------------------------------- kept

  String encode() => jsonEncode({'spans': [for (final s in spans) s.toJson()], 'foresees': foresees, 'madeUp': madeUp});

  static RestDays decode(Object? saved) {
    try {
      final j = jsonDecode(saved as String) as Map;
      return RestDays(
          spans: [for (final s in j['spans'] as List) if (RestSpan.fromJson(s) case final span?) span],
          foresees: j['foresees'] == true,
          madeUp: (j['madeUp'] as num?)?.toInt() ?? 0);
    } catch (_) {
      return const RestDays();
    }
  }

  static String? _raw;
  static RestDays _cached = const RestDays();

  /// As kept on this phone, for whatever reads past days without a provider.
  static RestDays saved() {
    if (!Hive.isBoxOpen('settings')) return const RestDays();
    final raw = Hive.box('settings').get(key) as String?;
    if (raw != _raw) {
      _raw = raw;
      _cached = decode(raw);
    }
    return _cached;
  }
}
