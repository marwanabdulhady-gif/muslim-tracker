import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/fitness.dart';
import '../data/docs/house_jar.dart';
import '../data/docs/library.dart';
import '../data/docs/relatives.dart';
import '../data/docs/season_jar.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/quran_data.dart';
import '../l10n/app_localizations.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import 'day_score.dart';
import 'doodle.dart';
import 'family_look.dart';
import 'khatma.dart';

/// A book on the shelf, as it looks from outside.
typedef RoomBook = ({int color, int thick, double read, bool done});

/// Someone in a frame on the wall.
typedef RoomFace = ({int ink, bool her});

/// What in the room is the user's own: it fills as they live in it. Nothing in
/// it counts against them, and an empty place only waits.
@immutable
class RoomOwn {
  /// The ones being read, then the finished ones, the newest first.
  final List<RoomBook> books;

  /// Today's surah as the user chose it, or the juz their khatma has reached.
  final String surah;
  final int juz;

  /// Either of them, in the reader's words.
  final String wird;
  final Set<String> sports; // done in the last month
  final int trained; // days of the last seven
  final int grown; // the plant: 0 to 4, and it never shrinks
  final List<RoomFace> faces;
  final List<Drawing> doodles; // on the wall
  final int jar; // folded ideas in the house's jar, five at most are seen
  final RoomSeason? season; // the jar the house saves up in, beside it
  const RoomOwn({this.books = const [], this.surah = '', this.juz = 0, this.wird = '', this.sports = const {}, this.trained = 0, this.grown = 2, this.faces = const [], this.doodles = const [], this.jar = 0, this.season});

  @override
  bool operator ==(Object other) =>
      other is RoomOwn &&
      listEquals(other.books, books) &&
      other.surah == surah &&
      other.juz == juz &&
      other.wird == wird &&
      setEquals(other.sports, sports) &&
      other.trained == trained &&
      other.grown == grown &&
      listEquals(other.faces, faces) &&
      listEquals(other.doodles, doodles) &&
      other.jar == jar &&
      other.season == season;

  @override
  int get hashCode => Object.hash(Object.hashAll(books), surah, juz, wird, Object.hashAllUnordered(sports), trained, grown, Object.hashAll(faces), Object.hashAll(doodles), jar, season);
}

/// How far the plant has come after [days] days in the notebook.
int plantAfter(int days) => switch (days) { < 3 => 0, < 10 => 1, < 30 => 2, < 90 => 3, _ => 4 };

List<RoomBook> booksOf(List<LibItem> items) {
  RoomBook book(LibItem b) => (color: b.color, thick: b.type != LibType.book ? 1 : (b.total / 150).round().clamp(0, 3), read: b.progress.clamp(0.0, 1.0), done: b.finished);
  return [for (final b in items) if (!b.finished) book(b), for (final b in items) if (b.finished) book(b)];
}

/// The surah on the stand on the day of [today]: the one chosen for that day,
/// else where the khatma is, else the last one chosen in two weeks.
({String surah, int juz}) onTheStand(DailyEntry today, DateTime day, KhatmaPlan? plan, List<DailyEntry> history) {
  if (today.quranSurah.isNotEmpty) return (surah: today.quranSurah, juz: 0);
  if (plan != null) {
    final at = computeKhatma(plan, history, today, day);
    if (!at.finished) return (surah: '', juz: juzOfPage((at.currentPage + 1).clamp(1, mushafPages)));
  }
  for (final e in history) {
    final then = HistoryRepo.dateOf(e);
    if (then == null || then.isAfter(day)) continue;
    if (day.difference(then).inDays > 14) break;
    if (e.quranSurah.isNotEmpty) return (surah: e.quranSurah, juz: 0);
  }
  return (surah: '', juz: 0);
}

/// A surah's name as it's said in [lang], whichever way it was kept.
String surahIn(String name, String lang) {
  for (final part in QuranData.juzToSurahsVector.values) {
    for (final s in part) {
      if (s.containsValue(name)) return s[lang] ?? name;
    }
  }
  return name;
}

final roomOwnProvider = Provider<RoomOwn>((ref) {
  final today = ref.watch(dailyEntryProvider), day = ref.watch(currentDateProvider), fit = ref.watch(fitnessProvider);
  final history = HistoryRepo.forRole(ref.watch(userRoleProvider)), people = ref.watch(relativesProvider);
  final words = AppLocalizations(ref.watch(localeProvider));
  final stand = onTheStand(today, day, ref.watch(khatmaPlanProvider), history);
  bool within(String key, int days) {
    final then = DateTime.tryParse(key), gone = then == null ? -1 : day.difference(then).inDays;
    return gone >= 0 && gone < days;
  }

  final month = [for (final e in fit.workouts.entries) if (within(e.key, 30) && e.value.values.any((m) => m > 0)) e];
  final days = {for (final e in month) if (within(e.key, 7)) e.key, if (today.fitnessDuration > 0) dayKey(day)};
  return RoomOwn(
    books: booksOf(ref.watch(libraryProvider)),
    surah: stand.surah,
    juz: stand.juz,
    wird: stand.surah.isNotEmpty ? words.fmt('roomSurah', {'s': surahIn(stand.surah, words.locale.languageCode)}) : (stand.juz > 0 ? words.fmt('roomJuz', {'n': '${stand.juz}'}) : ''),
    sports: {for (final e in month) for (final s in e.value.entries) if (s.value > 0) s.key},
    trained: days.length,
    grown: plantAfter({for (final e in history) HistoryRepo.dateOf(e)}.length),
    // those who have passed away are remembered in prayer, not hung here
    faces: [for (final p in people.living.take(3)) (ink: inkOf(people, p).toARGB32(), her: isHer(p))],
    doodles: [for (final d in ref.watch(doodlesProvider)) if (d.hung) d],
    jar: ref.watch(houseJarProvider).ideas.length.clamp(0, 5),
    season: ref.watch(roomSeasonProvider),
  );
});
