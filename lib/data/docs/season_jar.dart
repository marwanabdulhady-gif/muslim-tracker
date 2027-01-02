import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';

import '../../logic/prayer_schedule.dart';
import '../../logic/prayer_settings.dart';
import '../../logic/seasonal_resolver.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/seasonal_provider.dart';
import 'synced_doc.dart';

/// What a house saves up for, a little at a time, in a real jar at home.
/// Wanas holds no money and asks for no amounts: it keeps a mark for each time
/// they put something in, and a word when the season comes.
enum Season { ramadan, fitr, adha, school, winter, own }

/// How often they mean to put something in. Nobody is asked about a time missed.
enum JarPace { daily, friday, whenever }

/// Where a jar has got to.
enum JarStage {
  filling,

  /// They said they have all they need.
  full,

  /// The night of Ramadan: to be opened together.
  night,

  /// Its cloth is off, and they're choosing who it goes to.
  open,

  /// It reached whoever it was for, or they used it.
  given,
}

@immutable
class SeasonJar {
  final String id, name; // [name] only for a season of their own
  final Season season;
  final JarPace pace;
  final DateTime started;
  final Map<String, bool> marks; // by day
  final String full, opened, given, rest; // the days of these, or ''
  final String to; // who they chose
  const SeasonJar({required this.id, required this.season, this.name = '', this.pace = JarPace.friday, required this.started, this.marks = const {}, this.full = '', this.opened = '', this.given = '', this.rest = '', this.to = ''});

  int get count => marks.values.where((v) => v).length;
  bool on(DateTime day) => marks[dayKey(day)] == true;

  /// The last day they put something in.
  DateTime? get last {
    final days = [for (final e in marks.entries) if (e.value) e.key]..sort();
    return days.isEmpty ? null : DateTime.tryParse(days.last);
  }

  /// The day it's for, where the calendar says so.
  DateTime? comes([int offset = 0]) => seasonDay(season, started, offset);

  /// [today] is the Gregorian day whose Hijri date applies now: after sunset,
  /// tomorrow's.
  JarStage stage(DateTime today, [int offset = 0]) {
    if (given.isNotEmpty) return JarStage.given;
    if (opened.isNotEmpty) return JarStage.open;
    if (season == Season.ramadan && !DateTime(today.year, today.month, today.day).isBefore(comes(offset)!)) return JarStage.night;
    return full.isNotEmpty ? JarStage.full : JarStage.filling;
  }

  /// It's been a while: a welcome back, and no counting.
  bool missed(DateTime now) => last != null && _days(last!, now) > switch (pace) { JarPace.daily => 4, JarPace.friday => 10, JarPace.whenever => 21 };

  /// How big the Eid sheep has grown, from 0 to 1: with every time they put
  /// something in, and never smaller.
  double grown([int offset = 0]) {
    if (full.isNotEmpty || given.isNotEmpty) return 1;
    final until = comes(offset), days = until == null ? 84 : _days(started, until);
    final times = days / switch (pace) { JarPace.daily => 1, JarPace.friday => 7, JarPace.whenever => 14 } * 0.8;
    return (count / (times < 4 ? 4 : times)).clamp(0.0, 1.0);
  }

  SeasonJar copyWith({Map<String, bool>? marks, String? full, String? opened, String? given, String? rest, String? to}) =>
      SeasonJar(id: id, season: season, name: name, pace: pace, started: started, marks: marks ?? this.marks, full: full ?? this.full, opened: opened ?? this.opened, given: given ?? this.given, rest: rest ?? this.rest, to: to ?? this.to);

  Map<String, dynamic> toJson() => {'id': id, 'season': season.name, 'name': name, 'pace': pace.name, 'started': dayKey(started), 'marks': marks, 'full': full, 'opened': opened, 'given': given, 'rest': rest, 'to': to};

  static SeasonJar? read(Object? j) {
    if (j is! Map || j['id'] is! String) return null;
    final season = Season.values.asNameMap()[j['season']], started = DateTime.tryParse('${j['started']}');
    if (season == null || started == null) return null;
    String day(String k) => DateTime.tryParse('${j[k]}') == null ? '' : '${j[k]}';
    return SeasonJar(
      id: j['id'] as String,
      season: season,
      name: '${j['name'] ?? ''}',
      pace: JarPace.values.asNameMap()[j['pace']] ?? JarPace.whenever,
      started: started,
      marks: {if (j['marks'] case final Map m) for (final e in m.entries) if (e.value is bool) '${e.key}': e.value as bool},
      full: day('full'),
      opened: day('opened'),
      given: day('given'),
      rest: day('rest'),
      to: '${j['to'] ?? ''}',
    );
  }
}

int _days(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

final _found = <(Season, String, int), DateTime?>{};

/// The next first day of [season] after [from], by the app's own Hijri
/// calendar. It's only near: the moon decides, so the page says "about".
DateTime? seasonDay(Season season, DateTime from, [int offset = 0]) {
  final on = switch (season) { Season.ramadan => (9, 1), Season.fitr => (10, 1), Season.adha => (12, 10), _ => null };
  if (on == null) return null;
  return _found[(season, dayKey(from), offset)] ??= () {
    for (var i = 1; i < 400; i++) {
      final d = DateTime(from.year, from.month, from.day + i), h = HijriCalendar.fromDate(DateTime(d.year, d.month, d.day + offset, 12));
      if (h.hMonth == on.$1 && h.hDay == on.$2) return d;
    }
    return null;
  }();
}

/// The same season of the same year, whatever the moon did.
String seasonKey(Season season, DateTime day, [int offset = 0]) => '${season.name}-${HijriCalendar.fromDate(DateTime(day.year, day.month, day.day + offset, 12)).hYear}';

@immutable
class SeasonDoc {
  final List<SeasonJar> jars; // the newest last
  final Map<String, bool> skip; // seasons they said no to, by [seasonKey]
  final Map<String, bool> gone;
  const SeasonDoc({this.jars = const [], this.skip = const {}, this.gone = const {}});

  /// The one on the shelf. After it's been given it says so for a month, then
  /// rests until next year.
  SeasonJar? shown(DateTime now) {
    final j = jars.lastOrNull;
    if (j == null || j.rest.isNotEmpty) return null;
    final given = DateTime.tryParse(j.given);
    return given != null && _days(given, now) > 30 ? null : j;
  }

  /// The last one of [season] that reached someone.
  SeasonJar? before(Season season) => jars.where((j) => j.season == season && j.given.isNotEmpty).lastOrNull;

  /// A season worth a word now, if they haven't said no to it: Ramadan from
  /// two months before, and the Eid sheep once Ramadan is over.
  ({Season season, DateTime day})? offer(DateTime now, [int offset = 0]) {
    for (final (s, near, far) in const [(Season.ramadan, 3, 60), (Season.adha, 14, 69)]) {
      final day = seasonDay(s, now, offset);
      if (day == null || skip[seasonKey(s, day, offset)] == true) continue;
      if (_days(now, day) case final d when d >= near && d <= far) return (season: s, day: day);
    }
    return null;
  }
}

final seasonJarProvider = StateNotifierProvider<SeasonJarNotifier, SeasonDoc>((ref) {
  ref.watch(authUserIdProvider);
  return SeasonJarNotifier();
});

/// Saved with the account, like the house's jar of ideas.
class SeasonJarNotifier extends SyncedDocNotifier<SeasonDoc> {
  SeasonJarNotifier() : super('seasonJar', const SeasonDoc());

  Map<String, bool> _flags(Object? m) => {if (m is Map) for (final e in m.entries) if (e.value is bool) '${e.key}': e.value as bool};

  @override
  SeasonDoc decode(Map<String, dynamic> json) {
    final gone = _flags(json['gone']);
    final jars = [if (json['jars'] case final List l) for (final j in l) if (SeasonJar.read(j) case final x? when gone[x.id] != true) x];
    // two phones combined: one shelf, so the one begun last stands on it
    return SeasonDoc(jars: jars..sort((a, b) => a.started == b.started ? a.id.compareTo(b.id) : a.started.compareTo(b.started)), skip: _flags(json['skip']), gone: gone);
  }

  @override
  Map<String, dynamic> encode(SeasonDoc value) => {'jars': [for (final j in value.jars) j.toJson()], 'skip': value.skip, 'gone': value.gone};

  void _change(String id, SeasonJar Function(SeasonJar) how) => save(SeasonDoc(jars: [for (final j in state.jars) j.id == id ? how(j) : j], skip: state.skip, gone: state.gone));

  /// A new one takes the shelf, and the one before it rests.
  void start(Season season, JarPace pace, DateTime now, {String name = ''}) {
    final day = dayKey(now);
    save(SeasonDoc(
      jars: [
        for (final j in state.jars) j.rest.isEmpty ? j.copyWith(rest: day) : j,
        SeasonJar(id: 'j${DateTime.now().microsecondsSinceEpoch}', season: season, name: name.trim(), pace: pace, started: DateTime(now.year, now.month, now.day)),
      ],
      skip: state.skip,
      gone: state.gone,
    ));
  }

  void put(String id, DateTime day, bool yes) => _change(id, (j) => j.copyWith(marks: {...j.marks, dayKey(day): yes}));
  void full(String id, DateTime? day) => _change(id, (j) => j.copyWith(full: day == null ? '' : dayKey(day)));
  void open(String id, DateTime? day) => _change(id, (j) => j.copyWith(opened: day == null ? '' : dayKey(day)));
  void choose(String id, String to) => _change(id, (j) => j.copyWith(to: to.trim()));
  void give(String id, DateTime? day) => _change(id, (j) => j.copyWith(given: day == null ? '' : dayKey(day)));
  void skip(String key) => save(SeasonDoc(jars: state.jars, skip: {...state.skip, key: true}, gone: state.gone));

  /// What comes back brings it again.
  void Function() remove(String id) {
    final at = state.jars.indexWhere((j) => j.id == id);
    if (at < 0) return () {};
    final was = state.jars[at];
    save(SeasonDoc(jars: [for (final j in state.jars) if (j.id != id) j], skip: state.skip, gone: {...state.gone, id: true}));
    return () {
      if (!mounted || state.jars.any((j) => j.id == id)) return;
      save(SeasonDoc(jars: [...state.jars.take(at), was, ...state.jars.skip(at)], skip: state.skip, gone: {...state.gone, id: false}));
    };
  }
}

/// The day whose Hijri date applies now: the night of Ramadan starts at sunset.
final hijriTodayProvider = Provider<DateTime>((ref) {
  final now = ref.watch(timeProvider), sunset = PrayerSchedule.of(ref.watch(cityProvider), now, rules: ref.watch(prayerRulesProvider)).maghrib;
  return SeasonalResolver.effectiveDay(now, maghrib: sunset);
});

/// The jar on the shelf and where it has got to.
typedef ShownJar = ({SeasonJar jar, JarStage stage});
final shownJarProvider = Provider<ShownJar?>((ref) {
  final today = ref.watch(hijriTodayProvider), jar = ref.watch(seasonJarProvider).shown(ref.watch(timeProvider));
  return jar == null ? null : (jar: jar, stage: jar.stage(today, ref.watch(hijriOffsetProvider)));
});

/// What the rooms draw of it: which season, and how many bits are inside. Once
/// it's opened it's on the family's table and not on the shelf.
typedef RoomSeason = ({Season season, int bits});
final roomSeasonProvider = Provider<RoomSeason?>((ref) {
  final s = ref.watch(shownJarProvider);
  return s == null || s.stage.index > JarStage.night.index ? null : (season: s.jar.season, bits: s.jar.count.clamp(0, 25));
});
