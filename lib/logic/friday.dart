/// Friday — the one day of the week that is not like the other six.
///
/// The app already knew about Friday (a small card that only appears *on*
/// Friday) but the week never showed it: the seven-day strip treated Friday
/// exactly like a Tuesday, and nowhere in the app could you read *why* Friday
/// matters. This file is the single source of truth for both, so the day
/// strip, the week grid and the Friday card can never drift apart.
///
/// Everything here is pure: no Flutter, no Hive, no DateTime.now() — the day
/// is always passed in, which is what makes it testable.
///
/// The virtues below are the ones with clear, well-known sources. Each one
/// carries its reference so the UI can show it; nothing here is vague
/// "Friday is special" copy.
library;

/// True for the day the week turns on.
bool isFriday(DateTime day) => day.weekday == DateTime.friday;

/// The Friday that belongs to the week containing [day].
///
/// The app's week runs Saturday → Friday (as printed in the journal), so the
/// Friday of a week is the *last* day of it, never the next one.
DateTime fridayOf(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  // DateTime.monday == 1 … saturday == 6, sunday == 7, so with a week that
  // starts on Saturday the days elapsed since it are (weekday + 1) % 7:
  // Sat 6→0, Sun 7→1, Mon 1→2 … Fri 5→6. The first version of this wrote
  // `weekday == saturday ? 0 : weekday + 1`, which sent Sunday *backwards* to
  // the Friday before — caught by test/friday_test.dart.
  final sinceSaturday = (d.weekday + 1) % 7;
  return d.add(Duration(days: 6 - sinceSaturday));
}

/// 0 when [day] is Friday, otherwise how many days are left until it.
int daysUntilFriday(DateTime day) {
  final d = DateTime(day.year, day.month, day.day);
  if (isFriday(d)) return 0;
  return fridayOf(d).difference(d).inDays;
}

/// The blessed window that starts with Thursday evening.
///
/// «وقت قراءة سورة الكهف يمتد من غروب شمس يوم الخميس إلى غروب شمس يوم
/// الجمعة» — so Thursday *night* already counts. We cannot know Maghrib from
/// a plain DateTime, so we use a plain, documented cut-off of 18:00 and keep
/// the wording in the UI deliberately soft («من مغرب الخميس»).
bool inFridayWindow(DateTime now) {
  if (isFriday(now)) return true;
  return now.weekday == DateTime.thursday && now.hour >= 18;
}

/// One virtue of Friday: what it is, where it comes from, how to show it.
class FridayVirtue {
  /// l10n key of the virtue itself.
  final String key;

  /// l10n key of its source (e.g. «رواه مسلم»).
  final String sourceKey;

  /// A small mark for the card — no icon font, matches the journal style.
  final String emoji;

  const FridayVirtue(this.key, this.sourceKey, this.emoji);
}

/// The virtues shown on the Friday card, in a deliberate order: the day
/// itself first, then what you can actually *do* with it.
const fridayVirtues = <FridayVirtue>[
  FridayVirtue('friV_day', 'friV_daySrc', '☀️'),
  FridayVirtue('friV_salawat', 'friV_salawatSrc', '🌷'),
  FridayVirtue('friV_kahf', 'friV_kahfSrc', '📖'),
  FridayVirtue('friV_hour', 'friV_hourSrc', '🤲'),
];

/// The three actionable sunnahs, kept as task keys in
/// [DailyEntry.roleSpecificTasks] — same keys the app already uses, so
/// nothing is migrated and nothing is lost.
const fridaySunnahKeys = <String>['friday_kahf', 'friday_ghusl', 'friday_dua'];

const fridaySunnahEmoji = <String, String>{
  'friday_kahf': '📖',
  'friday_ghusl': '🫧',
  'friday_dua': '🤲',
};

/// How many of Friday's sunnahs are ticked on a given day. Used only for a
/// gentle line — never a score, never a streak.
int fridayDone(Map<String, bool> tasks) =>
    fridaySunnahKeys.where((k) => tasks[k] == true).length;

/// A short, warm line under the sunnahs. Never «you missed», never a number
/// out of a number.
String fridayClosingLine(int done, String lang) {
  final ar = lang != 'en';
  if (done <= 0) {
    return ar
        ? 'كل حاجة في اليوم ده ليها أجر — حتى نية إنك تعملها.'
        : 'Everything in this day carries reward — even the intention to do it.';
  }
  if (done >= fridaySunnahKeys.length) {
    return ar ? 'جمعة مباركة — تقبّل الله 🤍' : 'A blessed Friday — may Allah accept it 🤍';
  }
  return ar ? 'خطوة صغيرة في يوم كبير — عاش 🤍' : 'A small step on a big day — well done 🤍';
}

/// What the week strip should say about a day, when it is Friday.
///
/// Returned as an l10n key so the widget stays dumb and the wording stays in
/// one place.
String fridayStripNoteKey(DateTime day) => isFriday(day) ? 'friStripNote' : '';
