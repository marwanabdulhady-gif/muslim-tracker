/// A verse for the day: a whole ayah, or the part of it between two of its
/// stopping marks (ۚ ۗ ۖ), when the rest is about something else.
class DayVerse {
  final int surah, ayah;
  final int? from, to; // which parts, counted from 0; null for all of it
  const DayVerse(this.surah, this.ayah, [this.from, this.to]);

  bool get part => from != null;

  /// The words shown, taken from the ayah's own text.
  String of(String text) {
    if (from == null) return text;
    // cut the ayah's own text at its marks, so every letter and mark is its own
    final marks = RegExp(r'\s*[ۚۗۖۘۙ]\s*').allMatches(text).toList();
    final last = marks.length, end = (to ?? from!).clamp(0, last), start = from!.clamp(0, end);
    final a = start == 0 ? 0 : marks[start - 1].end, b = end == last ? text.length : marks[end].start;
    return text.substring(a, b);
  }
}

/// Short verses that speak to an ordinary day, one a day in turn. The words
/// come from the Quran's text itself; only where each one is is kept here.
const dayVerses = [
  DayVerse(2, 286, 0),
  DayVerse(94, 5),
  DayVerse(13, 28, 1),
  DayVerse(17, 53, 0),
  DayVerse(65, 2, 2),
  DayVerse(2, 152),
  DayVerse(65, 3, 1),
  DayVerse(12, 86),
  DayVerse(20, 114, 2),
  DayVerse(2, 45, 0),
  DayVerse(3, 139),
  DayVerse(14, 7, 0),
  DayVerse(29, 69),
  DayVerse(40, 60, 0),
  DayVerse(3, 134),
  DayVerse(16, 97),
  DayVerse(49, 10),
  DayVerse(8, 46, 1, 2),
  DayVerse(33, 41),
  DayVerse(57, 4, 2),
  DayVerse(2, 186, 0, 1),
  DayVerse(39, 53, 0),
];

DayVerse verseFor(DateTime day) {
  final n = DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  return dayVerses[n % dayVerses.length];
}
