import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show dayKey;
import '../data/quran_data.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/rukhsah_provider.dart';
import 'prayer_schedule.dart';

/// Verses in each surah, in order (the Kufan count, 6236 in all). Checked
/// against two separate copies; a test keeps the total.
const ayahCounts = [
  7, 286, 200, 176, 120, 165, 206, 75, 129, 109, 123, 111, 43, 52, 99, 128, 111, 110, 98, 135, 112, 78, 118, 64, 77, 227, 93, 88, 69, 60, //
  34, 30, 73, 54, 45, 83, 182, 88, 75, 85, 54, 53, 89, 59, 37, 35, 38, 29, 18, 45, 60, 49, 62, 55, 78, 96, 29, 22, 24, 13, 14, 11, 11, 18, //
  12, 12, 30, 52, 52, 44, 28, 28, 20, 56, 40, 31, 50, 40, 46, 42, 29, 19, 36, 25, 22, 17, 19, 26, 30, 20, 15, 21, 11, 8, 8, 19, 5, 8, 8, //
  11, 11, 8, 3, 9, 5, 4, 7, 3, 6, 3, 5, 4, 5, 6,
];

/// The 114 names in order, as the app already writes them.
final List<({String ar, String en})> surahNames = () {
  final seen = <String>{};
  return [
    for (var j = 1; j <= 30; j++)
      for (final s in QuranData.juzToSurahsVector[j]!)
        if (seen.add(s['ar']!)) (ar: s['ar']!, en: s['en']!),
  ];
}();

String surahName(int surah, String lang) => lang == 'ar' ? surahNames[surah - 1].ar : surahNames[surah - 1].en;

/// Days until the next review, longer each time it was still firm.
const reviewGaps = [1, 3, 7, 14, 30, 60];

DateTime _day(DateTime d, [int add = 0]) => DateTime(d.year, d.month, d.day + add);

/// Some verses the user knows by heart, reviewed as one.
class HifzPart {
  final int surah, from, to;
  final int step; // into [reviewGaps]
  final String due; // the day of the next review
  final String? last; // the day it was last reviewed
  const HifzPart({required this.surah, required this.from, required this.to, this.step = 0, required this.due, this.last});

  int get length => to - from + 1;

  /// 0 when new, 1 once it has stayed firm for months.
  double get strength => step / (reviewGaps.length - 1);

  HifzPart reviewed(DateTime now, {required bool firm}) {
    final next = firm ? math.min(step + 1, reviewGaps.length - 1) : 0;
    return HifzPart(surah: surah, from: from, to: to, step: next, due: dayKey(_day(now, reviewGaps[next])), last: dayKey(now));
  }

  Map<String, dynamic> toJson() => {'s': surah, 'a': from, 'b': to, 'step': step, 'due': due, if (last != null) 'last': last};

  static HifzPart? read(Object? j) {
    if (j is! Map) return null;
    final s = j['s'], a = j['a'], b = j['b'], step = j['step'], due = j['due'];
    if (s is! int || a is! int || b is! int || step is! int || due is! String || DateTime.tryParse(due) == null) return null;
    if (s < 1 || s > 114 || a < 1 || b < a || b > ayahCounts[s - 1]) return null;
    return HifzPart(surah: s, from: a, to: b, step: step.clamp(0, reviewGaps.length - 1), due: due, last: j['last'] as String?);
  }
}

/// What the user is learning and what they already know. The app holds places
/// and dates only: the verses are read from the user's own mushaf.
class Hifz {
  static const mostReviews = 3; // a day, unless more are asked for
  static const _together = 15; // verses, at most, in parts that grew firm

  final int? surah; // being learned now
  final int next; // its first verse not learned yet
  final int perDay;
  final String? learnedOn; // the last day something new was learned
  final int? remindAt; // minutes after midnight
  final List<HifzPart> parts;
  const Hifz({this.surah, this.next = 1, this.perDay = 3, this.learnedOn, this.remindAt, this.parts = const []});

  bool get isEmpty => surah == null && parts.isEmpty;

  Set<int> get known => {for (final p in parts) p.surah};

  int learnedIn(int s) => parts.where((p) => p.surah == s).fold(0, (n, p) => n + p.length);

  bool whole(int s) => learnedIn(s) == ayahCounts[s - 1];

  /// How firm surah [s] is, over the verses of it that are known.
  double strengthOf(int s) {
    final n = learnedIn(s);
    return n == 0 ? 0 : parts.where((p) => p.surah == s).fold(0.0, (x, p) => x + p.strength * p.length) / n;
  }

  /// The verses to learn on [now]; null when today's are done, or no surah is
  /// being learned.
  (int, int)? newOn(DateTime now) {
    final s = surah;
    if (s == null || learnedOn == dayKey(now)) return null;
    return (next, math.min(next + perDay - 1, ayahCounts[s - 1]));
  }

  /// Days left for the current surah, one portion a day.
  int get daysLeft => surah == null ? 0 : ((ayahCounts[surah! - 1] - next + 1) / perDay).ceil();

  /// Everything whose day has come, the longest waiting first.
  List<HifzPart> waiting(DateTime now) {
    final today = dayKey(now);
    return parts.where((p) => p.due.compareTo(today) <= 0).toList()
      ..sort((a, b) => a.due != b.due ? a.due.compareTo(b.due) : (a.surah != b.surah ? a.surah - b.surah : a.from - b.from));
  }

  int reviewedOn(DateTime now) => parts.where((p) => p.last == dayKey(now)).length;

  /// Today's share of [waiting]. What's over waits quietly for other days.
  List<HifzPart> reviewsOn(DateTime now, {int more = 0}) =>
      waiting(now).take(math.max(0, mostReviews + more - reviewedOn(now))).toList();

  /// How much of today's share is done, 0 to 1.
  double doneOn(DateTime now) {
    final did = math.min(reviewedOn(now), mostReviews) + (learnedOn == dayKey(now) ? 1 : 0);
    final left = reviewsOn(now).length + (newOn(now) == null ? 0 : 1);
    return left == 0 ? 1 : did / (did + left);
  }

  bool doneFor(DateTime now) => newOn(now) == null && reviewsOn(now).isEmpty;

  Hifz _with({List<HifzPart>? parts, int? next, String? learnedOn, bool finished = false}) => Hifz(
      surah: finished ? null : surah,
      next: finished ? 1 : next ?? this.next,
      perDay: perDay,
      learnedOn: learnedOn ?? this.learnedOn,
      remindAt: remindAt,
      parts: parts ?? this.parts);

  /// Starts on [s], or goes on in it from the first verse not known yet.
  Hifz start(int s, int perDay) {
    var at = 1;
    for (final p in parts.where((p) => p.surah == s).toList()..sort((a, b) => a.from - b.from)) {
      if (p.from == at) at = p.to + 1;
    }
    if (at > ayahCounts[s - 1]) return this;
    return Hifz(surah: s, next: at, perDay: perDay, learnedOn: surah == s ? learnedOn : null, remindAt: remindAt, parts: parts);
  }

  Hifz stop() => _with(finished: true);

  Hifz remind(int? at) => Hifz(surah: surah, next: next, perDay: perDay, learnedOn: learnedOn, remindAt: at, parts: parts);

  /// Today's new verses are learned: first reviewed tomorrow.
  Hifz learn(DateTime now) {
    final part = newOn(now);
    if (part == null) return this;
    final (a, b) = part;
    return _with(
      parts: [...parts, HifzPart(surah: surah!, from: a, to: b, due: dayKey(_day(now, 1)))],
      next: b + 1,
      learnedOn: dayKey(now),
      finished: b == ayahCounts[surah! - 1],
    );
  }

  /// [part] was recited from memory. Verses side by side that have both been
  /// firm for a week are reviewed together from then on.
  Hifz review(HifzPart part, DateTime now, {required bool firm}) {
    var done = part.reviewed(now, firm: firm);
    final rest = [for (final p in parts) if (!(p.surah == part.surah && p.from == part.from)) p];
    if (rest.length == parts.length) return this;
    if (done.step >= 3) {
      for (final p in [...rest]) {
        final (a, b) = p.from < done.from ? (p, done) : (done, p);
        if (p.surah != done.surah || a.to + 1 != b.from || p.step < 3 || p.length + done.length > _together) continue;
        rest.remove(p);
        done = HifzPart(surah: p.surah, from: a.from, to: b.to, step: math.min(p.step, done.step), due: p.due.compareTo(done.due) < 0 ? p.due : done.due, last: done.last);
      }
    }
    return _with(parts: [...rest, done]);
  }

  /// A surah known from before: in pieces of up to twenty verses, one of them
  /// coming up each day so they don't all arrive together.
  Hifz know(int s, DateTime now) {
    if (known.contains(s) || surah == s) return this;
    final n = ayahCounts[s - 1], pieces = (n / 20).ceil();
    final taken = {for (final p in parts) p.due};
    var day = 1;
    final out = [...parts];
    for (var i = 0; i < pieces; i++) {
      while (taken.contains(dayKey(_day(now, day)))) {
        day++;
      }
      final due = dayKey(_day(now, day));
      taken.add(due);
      out.add(HifzPart(surah: s, from: n * i ~/ pieces + 1, to: n * (i + 1) ~/ pieces, step: 2, due: due));
    }
    return _with(parts: out);
  }

  Hifz forget(int s) => _with(parts: [for (final p in parts) if (p.surah != s) p]);

  Map<String, dynamic> toJson() => {
        if (surah != null) 'surah': surah,
        'next': next,
        'perDay': perDay,
        if (learnedOn != null) 'learnedOn': learnedOn,
        if (remindAt != null) 'remindAt': remindAt,
        'parts': [for (final p in parts) p.toJson()],
      };

  static Hifz read(Object? j) {
    if (j is! Map) return const Hifz();
    int within(Object? v, int least, int most, int otherwise) => v is int && v >= least && v <= most ? v : otherwise;
    final s = within(j['surah'], 1, 114, 0), next = s == 0 ? 1 : within(j['next'], 1, ayahCounts[s - 1], 0);
    final at = within(j['remindAt'], 0, 24 * 60 - 1, -1);
    return Hifz(
      surah: s == 0 || next == 0 ? null : s,
      next: math.max(1, next),
      perDay: within(j['perDay'], 1, 40, 3),
      learnedOn: j['learnedOn'] is String ? j['learnedOn'] as String : null,
      remindAt: at < 0 ? null : at,
      parts: [for (final p in (j['parts'] is List ? j['parts'] as List : const [])) if (HifzPart.read(p) case final part?) part],
    );
  }
}

final hifzProvider = StateNotifierProvider<HifzNotifier, Hifz>((ref) => HifzNotifier());

/// Kept in the settings, so it comes back with them on a new phone.
class HifzNotifier extends StateNotifier<Hifz> {
  static const key = 'hifz';
  HifzNotifier() : super(Hifz.read(Hive.box('settings').get(key)));

  void set(Hifz hifz) {
    state = hifz;
    Hive.box('settings').put(key, hifz.toJson());
  }
}

/// Whether there's something to learn or review now. Never on days of rest.
final hifzDueProvider = Provider<bool>((ref) {
  if (ref.watch(userRoleProvider) == UserRole.child || ref.watch(restingProvider)) return false;
  return !ref.watch(hifzProvider).doneFor(ref.watch(timeProvider));
});

/// «يوم واحد», «يومين», «3 أيام», «11 يوم»: Arabic counts days and verses its
/// own way.
String countOf(int n, String lang, {required ({String one, String two, String few, String many, String en}) of}) => switch (n) {
      _ when lang != 'ar' => n == 1 ? '1 ${of.en}' : '$n ${of.en}s',
      1 => of.one,
      2 => of.two,
      _ when n % 100 >= 3 && n % 100 <= 10 => '$n ${of.few}',
      _ => '$n ${of.many}',
    };

const dayWords = (one: 'يوم واحد', two: 'يومين', few: 'أيام', many: 'يوم', en: 'day');
const ayahWords = (one: 'آية واحدة', two: 'آيتين', few: 'آيات', many: 'آية', en: 'verse');

/// When to remind of it in the next three days: only for a day that has
/// something to learn or review, and not on a light day.
Set<DateTime> hifzReminders(Hifz h, DateTime now, Set<String> lightDays) {
  final at = h.remindAt;
  if (at == null) return const {};
  return {
    for (var i = 0; i < 3; i++)
      if (!h.doneFor(_day(now, i)) && !lightDays.contains(dayKey(_day(now, i)))) DateTime(now.year, now.month, now.day + i, 0, at),
  };
}
