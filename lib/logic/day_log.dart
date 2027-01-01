import '../l10n/app_localizations.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import '../data/docs/expenses.dart';
import 'bank_sms.dart' show guessCategory;
import 'day_score.dart' show fardPrayers;
import 'fold_text.dart';

/// What the user said they did, pulled out of a sentence like
/// "صليت العصر ودفعت 10 ريال في البنزين وغسلت سناني ومركزتش في الصلاة".
///
/// Read by rules, not by the model: small models fill every field, with
/// prayers and spending the user never mentioned. Everything here is either
/// counted from the user's words or is those words. The user confirms before
/// anything is written.
class DayLog {
  final List<({String prayer, bool onTime, bool focused})> prayers;
  final int quranPages;
  final int water;
  final int exerciseMinutes;
  final String exercise;
  final List<String> azkar; // morning / evening
  final List<String> done;
  final List<String> todo;
  final List<({num amount, String what, String category})> spent;
  final String note;

  /// Prayers the user said they did not pray. Never ticked.
  final List<String> missed;

  /// What wasn't clear, by item ("spent:0"), with the words that were heard.
  /// Nothing here is saved unless the user says yes to it.
  final Map<String, String> doubts;

  const DayLog({
    this.prayers = const [],
    this.quranPages = 0,
    this.water = 0,
    this.exerciseMinutes = 0,
    this.exercise = '',
    this.azkar = const [],
    this.done = const [],
    this.todo = const [],
    this.spent = const [],
    this.note = '',
    this.missed = const [],
    this.doubts = const {},
  });

  factory DayLog.fromWords(String text) => _read(text);

  /// [text] read by the same rules, after the model's word corrections (its
  /// answer to [tidyPrompt]). Whatever rests on one is a doubt.
  factory DayLog.corrected(String text, Map<String, dynamic>? json) {
    final fix = _corrected(text, json);
    return _read(fix.text, fix.heard);
  }

  static int _int(Object? v, int max) => (v is num ? v.round() : int.tryParse('$v') ?? 0).clamp(0, max);
  static String _str(Object? v, [int max = 80]) {
    final s = '${v ?? ''}'.trim();
    return s.length > max ? s.substring(0, max) : s;
  }

  static List<Map> _maps(Object? v) => v is List ? v.whereType<Map>().toList() : const [];
  static List<String> _strs(Object? v) => v is List ? [for (final x in v) _str(x)].where((x) => x.isNotEmpty).take(8).toList() : const [];

  factory DayLog.fromJson(Map<String, dynamic> j) {
    final seen = <String>{};
    return DayLog(
      prayers: [
        for (final p in _maps(j['prayers']))
          if (fardPrayers.contains(p['name']) && seen.add('${p['name']}'))
            (prayer: '${p['name']}', onTime: p['on_time'] != false, focused: p['focused'] != false),
      ],
      quranPages: _int(j['quran_pages'], 604),
      water: _int(j['water_glasses'], 20),
      exerciseMinutes: _int(j['exercise_minutes'], 600),
      exercise: _str(j['exercise_type'], 40),
      azkar: [for (final a in _strs(j['azkar'])) if (a == 'morning' || a == 'evening' || a == 'sleep') a],
      done: _strs(j['done']),
      todo: _strs(j['todo']),
      spent: [
        for (final s in _maps(j['spent']))
          if (s['amount'] is num && (s['amount'] as num) > 0)
            (
              amount: s['amount'] as num,
              what: _str(s['what'], 60),
              category: expenseCategories.any((c) => c.id == s['category'])
                  ? '${s['category']}'
                  : guessCategory(_str(s['what'], 60)),
            ),
      ],
      note: _str(j['note'], 300),
    );
  }

  /// Something counted: a prayer, pages, water, exercise, adhkar or spending.
  bool get hasFacts => prayers.isNotEmpty || quranPages > 0 || water > 0 || exerciseMinutes > 0 || azkar.isNotEmpty || spent.isNotEmpty;

  /// Nothing to write but feelings: that is talk, not a log.
  bool get isTalk => !hasFacts && done.isEmpty && todo.isEmpty && missed.isEmpty;

  /// One log for each thing said, so each can be kept, changed or dropped.
  List<({DayLog log, String heard})> get lines {
    ({DayLog log, String heard}) one(DayLog log, [String key = '']) => (log: log, heard: doubts[key] ?? '');
    return [
      for (final p in prayers) one(DayLog(prayers: [p]), 'prayer:${p.prayer}'),
      for (final p in missed) one(DayLog(missed: [p]), 'missed:$p'),
      if (quranPages > 0) one(DayLog(quranPages: quranPages), 'quran'),
      if (water > 0) one(DayLog(water: water), 'water'),
      if (exerciseMinutes > 0) one(DayLog(exerciseMinutes: exerciseMinutes, exercise: exercise), 'exercise'),
      for (final a in azkar) one(DayLog(azkar: [a]), 'azkar:$a'),
      for (final (i, d) in done.indexed) one(DayLog(done: [d]), 'done:$i'),
      for (final (i, t) in todo.indexed) one(DayLog(todo: [t]), 'todo:$i'),
      for (final (i, x) in spent.indexed) one(DayLog(spent: [x]), 'spent:$i'),
      if (note.isNotEmpty) one(DayLog(note: note)),
    ];
  }

  /// Puts chosen [lines] back together.
  static DayLog join(Iterable<DayLog> all) => DayLog(
        prayers: [for (final l in all) ...l.prayers],
        missed: [for (final l in all) ...l.missed],
        quranPages: all.fold(0, (a, l) => a + l.quranPages),
        water: all.fold(0, (a, l) => a + l.water),
        exerciseMinutes: all.fold(0, (a, l) => a + l.exerciseMinutes),
        exercise: all.map((l) => l.exercise).lastWhere((x) => x.isNotEmpty, orElse: () => ''),
        azkar: {for (final l in all) ...l.azkar}.toList(),
        done: [for (final l in all) ...l.done],
        todo: [for (final l in all) ...l.todo],
        spent: [for (final l in all) ...l.spent],
        note: [for (final l in all) if (l.note.isNotEmpty) l.note].join('، '),
      );

  /// The same without its note, or without the exercise.
  DayLog copyWithout({bool note = false, bool exercise = false}) => DayLog(
        prayers: prayers,
        missed: missed,
        quranPages: quranPages,
        water: water,
        exerciseMinutes: exercise ? 0 : exerciseMinutes,
        exercise: exercise ? '' : this.exercise,
        azkar: azkar,
        done: done,
        todo: todo,
        spent: spent,
        note: note ? '' : this.note,
      );

  /// One line as a sentence the user can correct; [reread] understands it again.
  String say(AppLocalizations l10n) {
    if (prayers.isNotEmpty) {
      final p = prayers.first;
      return l10n.fmt(p.focused ? (p.onTime ? 'logSayPrayer' : 'logSayPrayerLate') : 'logSayPrayerUnfocused', {'p': l10n.get(p.prayer)});
    }
    if (missed.isNotEmpty) return l10n.fmt('logSayMissed', {'p': l10n.get(missed.first)});
    if (quranPages > 0) return l10n.fmt('logSayQuran', {'n': quranPages});
    if (water > 0) return l10n.fmt('logSayWater', {'n': water});
    if (exerciseMinutes > 0) return l10n.fmt('logSayExercise', {'n': exerciseMinutes, 'a': exercise}).trim();
    if (azkar.isNotEmpty) return l10n.get('${azkar.first}Azkar');
    if (spent.isNotEmpty) {
      final n = spent.first.amount;
      return l10n.fmt('logSaySpent', {'n': n == n.roundToDouble() ? n.round() : n, 'w': spent.first.what}).trim();
    }
    return [...done, ...todo, note].firstWhere((x) => x.isNotEmpty, orElse: () => '');
  }

  /// This line after the user changed its words. A task stays the kind it was
  /// when the new words don't say otherwise.
  List<({DayLog log, String heard})> reread(String text) {
    final t = text.trim();
    if (t.isEmpty) return const [];
    final log = DayLog.fromWords(t);
    if (!log.hasFacts && log.missed.isEmpty) {
      if (done.isNotEmpty && log.todo.isEmpty) return [(log: DayLog(done: [t]), heard: '')];
      if (todo.isNotEmpty) return [(log: DayLog(todo: [t]), heard: '')];
      if (log.isTalk) return [(log: DayLog(note: t), heard: '')];
    }
    return log.lines;
  }

  bool get isEmpty => isTalk && note.isEmpty;

  /// The lines shown to the user before saving.
  List<String> describe(AppLocalizations l10n) {
    String amt(num a) => a == a.roundToDouble() ? '${a.round()}' : '$a';
    return [
      for (final p in prayers)
        l10n.fmt(p.focused ? (p.onTime ? 'logPrayer' : 'logPrayerLate') : 'logPrayerUnfocused', {'p': l10n.get(p.prayer)}),
      for (final p in missed) l10n.fmt('logMissed', {'p': l10n.get(p)}),
      if (quranPages > 0) l10n.fmt('logQuran', {'n': quranPages}),
      if (water > 0) l10n.fmt('logWater', {'n': water}),
      if (exerciseMinutes > 0) l10n.fmt('logExercise', {'n': exerciseMinutes, 'a': exercise.isEmpty ? '' : ' ($exercise)'}),
      for (final a in azkar) l10n.get('${a}Azkar'),
      for (final d in done) '✓ $d',
      for (final t in todo) l10n.fmt('logTodo', {'t': t}),
      for (final s in spent) l10n.fmt('logSpent', {'n': amt(s.amount), 'w': _what(s, l10n)}),
      if (note.isNotEmpty) '✎ $note',
    ];
  }

  static String _what(({num amount, String what, String category}) s, AppLocalizations l10n) =>
      s.what.isNotEmpty ? s.what : l10n.get(expenseCategories.firstWhere((c) => c.id == s.category, orElse: () => expenseCategories.last).labelKey);

  /// Writes it into today's page.
  /// With [money], spending goes to the spending tracker; without, to the notes.
  void applyTo(DailyEntryNotifier n, DailyEntry e, AppLocalizations l10n, {ExpensesNotifier? money, String? day}) {
    if (money != null && day != null) {
      for (final s in spent) {
        money.add(day, s.amount.toDouble(), category: s.category, note: s.what, source: 'coach');
      }
    }
    for (final p in prayers) {
      final old = e.prayerStatus[p.prayer];
      n.updatePrayer(
        p.prayer,
        PrayerDetails(
          fard: true,
          onTime: p.onTime,
          sunnahBefore: old?.sunnahBefore ?? false,
          sunnahAfter: old?.sunnahAfter ?? false,
        ),
      );
    }
    for (final p in missed) {
      final old = e.prayerStatus[p];
      if (old == null || !old.fard) continue;
      n.updatePrayer(p, PrayerDetails(sunnahBefore: old.sunnahBefore, sunnahAfter: old.sunnahAfter));
    }
    if (quranPages > 0) {
      n.updateQuranRead(true);
      n.updateQuranPages(e.quranPages + quranPages);
    }
    if (water > 0) n.updateWaterIntake((e.waterIntake + water).clamp(0, 30));
    if (exerciseMinutes > 0) {
      n.updateFitnessDuration(e.fitnessDuration + exerciseMinutes);
      if (exercise.isNotEmpty) n.updateFitnessActivity(exercise);
    }
    for (final a in azkar) {
      n.updateAzkar(a, true);
    }
    for (final d in done) {
      n.updateRoleTask(d, true);
    }
    for (final t in todo) {
      n.updateRoleTask(t, false);
    }
    // Prayers without focus and feelings (and spending, if no tracker) go to the notes.
    final lines = [
      for (final p in prayers)
        if (!p.focused) l10n.fmt('logNoteUnfocused', {'p': l10n.get(p.prayer)}),
      if (money == null)
        for (final s in spent) l10n.fmt('logSpent', {'n': s.amount == s.amount.roundToDouble() ? '${s.amount.round()}' : '${s.amount}', 'w': _what(s, l10n)}),
      if (note.isNotEmpty) note,
    ];
    if (lines.isNotEmpty) {
      final r = e.reflection.trim();
      n.updateReflection([if (r.isNotEmpty) r, ...lines].join('\n'));
    }
  }
}

// ---------------------------------------------------------------- reading it

/// One word: as written, folded, and its value if it is a number.
typedef _Word = ({String raw, String t, num? n});

const _numberWords = {
  'واحد': 1, 'واحده': 1, 'اتنين': 2, 'اثنين': 2, 'تلاته': 3, 'تلات': 3, 'ثلاثه': 3, 'ثلاث': 3, 'اربعه': 4, 'اربع': 4, 'خمسه': 5, 'خمس': 5, //
  'سته': 6, 'ست': 6, 'سبعه': 7, 'سبع': 7, 'تمانيه': 8, 'تمنيه': 8, 'تمن': 8, 'تمان': 8, 'ثمانيه': 8, 'تسعه': 9, 'تسع': 9, 'عشره': 10, 'عشر': 10,
  'حداشر': 11, 'اتناشر': 12, 'تلتاشر': 13, 'اربعتاشر': 14, 'خمستاشر': 15, 'ستاشر': 16, 'سبعتاشر': 17, 'تمنتاشر': 18, 'تسعتاشر': 19,
  'عشرين': 20, 'تلاتين': 30, 'ثلاثين': 30, 'اربعين': 40, 'خمسين': 50, 'ستين': 60, 'سبعين': 70, 'تمانين': 80, 'تسعين': 90,
  'ميتين': 200, 'تلتميه': 300, 'ربعميه': 400, 'خمسميه': 500, 'ستميه': 600, 'سبعميه': 700, 'تمنميه': 800, 'تسعميه': 900, 'الف': 1000, 'الفين': 2000,
  'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5, 'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'twenty': 20, 'thirty': 30, 'fifty': 50,
};

const _prayerNames = {
  'fajr': ['فجر', 'fajr'],
  'dhuhr': ['ضهر', 'ظهر', 'dhuhr', 'zuhr'],
  'asr': ['عصر', 'asr'],
  'maghrib': ['مغرب', 'maghrib'],
  'isha': ['عشا', 'عشاء', 'isha'],
};

final _digits = RegExp(r'^[بل]?(\d+(?:[.,]\d+)?)$');
final _negated = RegExp(r"^(?:ما?\p{L}{3,}ش|ما|مش|مو|لسه|ولا|نسيت|فاتني|فاتتني|not|didn't|didnt|forgot|no)$", unicode: true);
final _planned = RegExp(r'^(?:عايز|عاوز|عايزه|ناوي|ناويه|لازم|نفسي|المفروض|محتاج|يا?ريي*ت|بكره|بكرا|هبقي|فكرني|ضيف|ضيفلي|حط|حطلي|زود|خلي|remind|add|set|will|want|need|tomorrow|should|plan)$'
    r'|^ه(?:صل|شر|قر|تم|عم|رو|كل|دف|شت|جي|خل|ذاك|زور|نام|بد|حض|غس|رت|كت|ساف|قاب|شوف|سجل|راجع)');
// words that end like "I did", and aren't something done
const _notDeeds = {
  'ريت', 'ياريت', 'يارييت', 'كنت', 'وقت', 'بيت', 'بنت', 'موت', 'صوت', 'نت', 'انت', 'اخت', 'زيت', 'تلت', 'سكت', 'تحت', 'سبت', 'بقيت', 'لقيت', 'حسيت', 'زهقت', 'تعبت', 'زعلت', //
  'اتضايقت', 'اضايقت', 'اتخنقت', 'خفت', 'قلقت', 'اتاخرت', 'تاخرت', 'فرحت', 'اتبسطت', 'عرفت', 'فكرت', 'حبيت', 'كرهت', 'نسيت', 'ندمت', 'كويت', 'سرحت', 'بجد',
};
const _englishDeeds = {'went', 'read', 'drank', 'ate', 'ran', 'did', 'made', 'bought', 'met', 'wrote', 'paid', 'spent', 'took', 'slept', 'swam'};
const _joins = {'و', 'بس', 'لكن', 'بعدين', 'وبعدين', 'بعدها', 'وبعدها', 'وبعد', 'ثم', 'and', 'then', 'but'};
const _spendVerbs = {'صرفت', 'دفعت', 'اشتريت', 'شريت', 'جبت', 'spent', 'paid', 'bought'};
final _currency = RegExp(r'^(?:ريال|ريالات|جنيه|جنيهات|جنيهه|دولار|sar|egp|riyals?|pounds?|dollars?)$');
final _pages = RegExp(r'^(?:صفح\p{L}*|pages?)$', unicode: true);
final _glasses = RegExp(r'^(?:كوباي\p{L}*|كباي\p{L}*|كوب|اكواب|كاس|كاسات|glass|glasses|cups?)$', unicode: true);

const _openers = {'انا', 'النهارده', 'يعني', 'الصبح', 'الضهر', 'بالليل', 'امبارح', 'الحمد', 'لله', 'وانا', 'i', 'today', 'and'};

/// What people buy, as they say it; shops are in [guessCategory].
const _bought = {
  'food': ['فطار', 'غدا', 'عشا', 'اكل', 'قهوه', 'شاي', 'ساندوتش', 'سندوتش', 'وجبه', 'عصير', 'lunch', 'breakfast', 'dinner', 'food'],
  'groceries': ['عيش', 'صمول', 'خبز', 'لبن', 'حليب', 'جبنه', 'بيض', 'خضار', 'فاكهه', 'تفاح', 'رز', 'لحمه', 'فراخ', 'groceries', 'bread', 'milk'],
  'transport': ['تاكسي', 'مواصلات', 'اتوبيس', 'ميكروباص', 'taxi', 'bus'],
  'home': ['ايجار', 'rent'],
  'health': ['دوا', 'دواء', 'صيدليه', 'دكتور', 'medicine', 'doctor'],
  'charity': ['صدقه', 'زكاه', 'charity'],
};

String _categoryOf(String what) {
  final words = {for (final w in what.split(' ').map(foldText)) ...[w, _bare(w)]};
  for (final e in _bought.entries) {
    if (e.value.any(words.contains)) return e.key;
  }
  return guessCategory(what);
}

/// The prayer whose name is one letter away from [w].
String? _nearPrayer(String w) {
  if (w.length < 3 || w.length > 5) return null;
  for (final e in _prayerNames.entries) {
    for (final n in e.value) {
      if (n == w) return null;
    }
  }
  final hits = <String>{
    for (final e in _prayerNames.entries)
      for (final n in e.value)
        if (n.length == w.length && [for (var i = 0; i < n.length; i++) if (n[i] != w[i]) i].length == 1) e.key,
  };
  return hits.length == 1 ? hits.first : null;
}

String _bare(String w) {
  var x = w.replaceFirst(RegExp('^[وف](?=.{3,})'), '');
  x = x.replaceFirst(RegExp('^لل(?=.{2,})|^[بلك]?ال(?=.{2,})'), '');
  return x;
}

bool _deed(String w) {
  if (_englishDeeds.contains(w) || (w.length > 4 && RegExp(r'^[a-z]+ed$').hasMatch(w) && w != 'tired' && w != 'bored')) return true;
  if (w.length < 3 || !w.endsWith('ت') || w.startsWith('ال') || w.endsWith('ات') || _notDeeds.contains(w)) return false;
  return RegExp(r'^\p{L}+$', unicode: true).hasMatch(w);
}

bool _starts(String w) => _deed(w) || _negated.hasMatch(w) || _planned.hasMatch(w) || w == 'كنت' || w == 'انا' || const {'اذكار', 'قران'}.contains(_bare(w));

const _questions = {'كام', 'امتي', 'هل', 'ليه', 'ايه', 'فين', 'ازاي', 'why', 'how', 'what', 'when'};

bool _isPrayer(String w) => _prayerNames.values.any((v) => v.contains(_bare(w)));

/// The text as clauses, one thing said in each.
List<List<_Word>> _clauses(String text) {
  final out = <List<_Word>>[];
  for (final sentence in text.split(RegExp(r'[؛;:!؟?\n()]+|[.,،](?!\d)'))) {
    final words = <_Word>[];
    final parts = sentence.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
    for (var i = 0; i < parts.length; i++) {
      final t = foldText(parts[i]).replaceAll(RegExp(r"[^\p{L}\p{N}.,'%]", unicode: true), '');
      if (t.isEmpty) continue;
      final clock = words.isNotEmpty && const {'الساعه', 'at'}.contains(words.last.t); // a time, not an amount
      num? n = clock ? null : num.tryParse((_digits.firstMatch(t)?[1] ?? '').replaceAll(RegExp(r',(?=\d{3})'), '').replaceAll(',', '.'));
      if (!clock) n ??= _numberWords[t] ?? _numberWords[t.replaceFirst(RegExp('^[بو]'), '')];
      // "خمسة وعشرين"
      final last = words.lastOrNull;
      if (n != null && last?.n != null && t.startsWith('و') && ((last!.n! < 10 && n >= 20 && n < 100) || (last.n! >= 100 && n < 100))) {
        words[words.length - 1] = (raw: '${last.raw} ${parts[i]}', t: last.t, n: last.n! + n);
        continue;
      }
      words.add((raw: parts[i], t: t, n: n));
    }
    var now = <_Word>[];
    void close() {
      if (now.isNotEmpty) out.add(now);
      now = [];
    }

    for (final w in words) {
      if (_joins.contains(w.t)) {
        close();
        continue;
      }
      final joined = w.t.startsWith('و') && w.t.length > 2 && (w.n != null || _starts(w.t.substring(1)) || (_isPrayer(w.t) && now.any((x) => RegExp('تاخر|قضا|وقته|جماعه|مسجد|late').hasMatch(x.t))));
      final second = _deed(w.t) && !const {'ولا', 'ما'}.contains(now.lastOrNull?.t) && now.any((x) => _deed(x.t) || _negated.hasMatch(x.t) || _planned.hasMatch(x.t) || x.t == 'كنت');
      // "جبت فطار … وعشرين ريال": the price of what was just bought
      final price = w.n != null && now.any((x) => _spendVerbs.contains(x.t)) && !now.any((x) => x.n != null);
      if ((joined && !price) || second) close();
      now.add(joined && !price ? (raw: w.raw.replaceFirst('و', ''), t: w.n != null ? w.t : w.t.substring(1), n: w.n) : w);
    }
    close();
  }
  return out;
}

int? _minutes(List<_Word> c) {
  for (var i = 0; i < c.length; i++) {
    final t = c[i].t;
    final before = i > 0 ? c[i - 1] : null;
    if (RegExp(r'^(?:دقيقه|دقايق|دقائق|minutes?|mins?)$').hasMatch(t)) return before?.n?.round();
    if (t == 'ساعتين') return 120;
    if (RegExp(r'^(?:ساعه|ساعات|hours?)$').hasMatch(t)) {
      if (before?.t == 'نص' || before?.t == 'half') return 30;
      if (before?.t == 'ربع') return 15;
      if (before?.t == 'تلت' || before?.t == 'ثلث') return 20;
      final whole = ((before?.n ?? 1) * 60).round();
      final after = i + 1 < c.length ? c[i + 1].t : '';
      return whole + (after == 'ونص' ? 30 : after == 'وربع' ? 15 : 0);
    }
  }
  return null;
}

/// How many of [unit] the clause names: "3 كوبايات", "كوبايتين", "صفحة".
int _count(List<_Word> c, RegExp unit) {
  for (var i = 0; i < c.length; i++) {
    if (!unit.hasMatch(c[i].t)) continue;
    if (i > 0 && c[i - 1].n != null) return c[i - 1].n!.round();
    if (c[i].t.endsWith('تين')) return 2;
    if (RegExp(r'(?:ه|كوب|كاس|page|glass|cup)$').hasMatch(c[i].t)) return 1;
  }
  return 0;
}

DayLog _read(String text, [Map<String, String> fixed = const {}]) {
  final prayers = <String, ({String prayer, bool onTime, bool focused})>{};
  var last = <String>[]; // the prayers just named, for "… بس كنت سرحان"
  var pages = 0, water = 0, minutes = 0;
  var sport = '';
  var spending = false;
  final azkar = <String>{}, done = <String>[], todo = <String>[], notes = <String>[];
  final spent = <({num amount, String what, String category})>[];
  final missed = <String>[];
  final doubts = <String, String>{};

  // what each clause added, to doubt it when a word in it was corrected
  Map<String, Object> sofar() => {
        for (final e in prayers.entries) 'prayer:${e.key}': e.value,
        for (final m in missed) 'missed:$m': m,
        for (final a in azkar) 'azkar:$a': a,
        for (final (i, x) in done.indexed) 'done:$i': x,
        for (final (i, x) in todo.indexed) 'todo:$i': x,
        for (final (i, x) in spent.indexed) 'spent:$i': x,
        'quran': pages,
        'water': water,
        'exercise': minutes,
      };
  var before = sofar();
  var heard = '';
  var wrong = <String>{}; // prayers whose own name was corrected
  void doubt() {
    final now = sofar();
    if (heard.isNotEmpty) {
      now.forEach((k, v) {
        final other = wrong.isNotEmpty && RegExp('^(?:prayer|missed):').hasMatch(k) && !wrong.contains(k.split(':').last);
        if (before[k] != v && !other) doubts.putIfAbsent(k, () => heard);
      });
    }
    before = now;
  }

  for (final c in _clauses(text)) {
    doubt();
    wrong = {
      for (final e in _prayerNames.entries)
        if (c.any((w) => (fixed[w.t] ?? fixed['و${w.t}']) != null && e.value.contains(_bare(w.t)))) e.key,
    };
    heard = [for (final w in c) fixed[w.t] ?? fixed['و${w.t}'] ?? ''].where((w) => w.isNotEmpty).join('، ');
    final t = [for (final w in c) w.t];
    final bare = [for (final w in t) _bare(w)];
    bool any(Iterable<String> w) => w.any((x) => bare.contains(x) || t.contains(x));
    bool part(Iterable<String> w) => w.any((x) => t.any((y) => y.contains(x)));
    String said([Set<String> drop = const {}]) {
      final x = [for (final w in c) if (!drop.contains(w.t)) w.raw].join(' ').trim();
      return x.length > 80 ? x.substring(0, 80) : x;
    }

    final wandered = part(['سرحان', 'سرحت', 'مركزتش', 'distracted']) || (part(['مركز']) && t.any(_negated.hasMatch));
    final late = part(['تاخر', 'متاخر', 'قضاء', 'late']) || any(['قضا']);
    final no = !wandered && t.any(_negated.hasMatch);
    final plan = t.any(_planned.hasMatch);
    var used = false;

    // prayers
    final verb = t.any((w) => RegExp(r'^(?:صليت|صلينا|prayed)').hasMatch(w));
    final noun = any(['صلاه', 'صلوات', 'فروض', 'prayer', 'prayers']);
    var named = [
      for (final e in _prayerNames.entries)
        if (any(e.value)) e.key,
    ];
    if (named.isEmpty && verb && any(['صبح'])) named = ['fajr'];
    // "الفقر" beside praying is probably a misheard "الفجر": ask
    final guessed = <String, String>{};
    if (verb || noun || t.any((w) => RegExp(r'^م?ا?صل[يى]?ت(?:ش|ي)?$').hasMatch(w)) || t.any((w) => RegExp(r'^[اتنه]صلي$').hasMatch(w))) {
      for (final w in c) {
        final near = _nearPrayer(_bare(w.t));
        if (near != null && !named.contains(near)) guessed[near] = w.raw;
      }
    }
    if (any(['كل', 'خمس', 'جميع', 'all']) && noun) named = [..._prayerNames.keys];
    final told = verb || (last.isNotEmpty && _isPrayer(t.first)) || ((noun || named.isNotEmpty) && (wandered || any(['وقته', 'وقتها', 'حاضر', 'جماعه', 'مسجد', 'قضا']) || (noun && late)));
    // "صليت الضهر بس اتأخرت في العصر": prayed late, or not yet? ask
    final perhaps = !told && !no && !plan && late && last.isNotEmpty && named.length == 1;
    final notPrayed = no && t.any((w) => RegExp(r'^ما?صل|^صل[ي]?تش|^فاتت?ني$').hasMatch(w)) && t.every((w) => !w.startsWith('صليت') || w.endsWith('ش'));
    if ((named.isNotEmpty || guessed.isNotEmpty) && notPrayed) {
      missed.addAll([...named, ...guessed.keys].where((p) => !missed.contains(p)));
      for (final g in guessed.entries) {
        doubts['missed:${g.key}'] = g.value;
      }
      last = [];
      used = true;
    } else if ((named.isNotEmpty || (verb && guessed.isNotEmpty)) && (told || perhaps) && !no && !plan && !any(['سنه', 'نافله', 'تراويح', 'وتر', 'ضحي', 'ركعتين'])) {
      for (final p in named) {
        prayers[p] = (prayer: p, onTime: !late, focused: !wandered);
        if (perhaps) doubts['prayer:$p'] = said();
      }
      for (final g in guessed.entries) {
        if (prayers.containsKey(g.key)) continue;
        prayers[g.key] = (prayer: g.key, onTime: !late, focused: !wandered);
        doubts['prayer:${g.key}'] = g.value;
      }
      last = [...named, ...guessed.keys];
      used = true;
    } else if (named.isEmpty && last.isNotEmpty && (wandered || (late && c.length <= 2))) {
      for (final p in last) {
        prayers[p] = (prayer: p, onTime: prayers[p]!.onTime && !late, focused: prayers[p]!.focused && !wandered);
      }
      used = true;
    } else {
      last = [];
    }

    if (!no && !plan) {
      if (any(['اذكار', 'azkar', 'adhkar'])) {
        if (any(['صباح', 'صبح', 'morning'])) used = azkar.add('morning') || used;
        if (any(['مساء', 'مسا', 'evening'])) used = azkar.add('evening') || used;
        if (any(['نوم', 'sleep', 'bedtime'])) used = azkar.add('sleep') || used;
      }
      final book = any(['كتاب', 'روايه', 'book', 'novel']);
      if (!book && (any(['قران', 'مصحف', 'ورد', 'سوره', 'quran']) || (any(['قريت', 'قرات', 'read']) && t.any(_pages.hasMatch)) || (any(['قريت', 'ختمت']) && part(['جزء', 'جزئ'])))) {
        final n = _count(c, _pages);
        final parts = any(['جزئين', 'جزءين']) ? 2 : (any(['جزء', 'اجزاء']) ? (c.firstWhere((w) => w.n != null, orElse: () => (raw: '', t: '', n: 1)).n!).round() : 0);
        final got = n > 0 ? n : parts * 20;
        if (got > 0 && got <= 604) {
          pages += got;
          used = true;
        }
      }
      if (!part(['شاي', 'قهوه', 'لبن', 'عصير', 'نسكاف', 'tea', 'coffee', 'milk', 'juice']) && (any(['ميه', 'مايه', 'مياه', 'ماء', 'water']) || any(['شربت']))) {
        final n = _count(c, _glasses);
        if (n > 0 && n <= 20) {
          water += n;
          used = true;
        }
      }
      if (part(['تمرن', 'تمرين', 'تمارين', 'رياض', 'جيم', 'مشيت', 'جريت', 'سبحت', 'كوره', 'عجله', 'gym', 'walked', 'ran', 'exercise', 'swam'])) {
        final m = _minutes(c);
        if (m != null && m > 0 && m <= 600) {
          minutes += m;
          sport = any(['مشيت']) ? 'مشي' : any(['جريت']) ? 'جري' : any(['سبحت']) ? 'سباحة' : [for (final w in c) if (const ['جيم', 'كوره', 'عجله', 'gym', 'مشي', 'جري', 'سباحه'].contains(_bare(w.t))) w.raw].firstOrNull ?? sport;
          used = true;
        }
      }
      final paid = any(_spendVerbs), money = t.any(_currency.hasMatch);
      final amounts = [for (final w in c) if (w.n != null) w];
      if (amounts.isNotEmpty && (paid || money || (spending && c.first.n != null)) && !part(['مرتب', 'قبضت', 'استلمت', 'ميزاني', 'salary', 'budget'])) {
        final what = [
          for (final w in c)
            if (w.n == null && w.t.length > 2 && !_currency.hasMatch(w.t) && !_spendVerbs.contains(w.t) && !const {'في', 'علي', 'ب', 'بـ', 'من', 'ل', 'عند', 'انا', 'النهارده', 'for', 'on', 'in', 'at', 'i', 'the', 'a', 'today'}.contains(w.t)) w.raw,
        ].take(5).join(' ');
        // "3 تفاحات بـ 15 ريال": the amount is the one beside the currency
        final at = c.indexWhere((w) => _currency.hasMatch(w.t));
        final amount = (at > 0 ? c[at - 1].n : null) ?? amounts.last.n!;
        if (amount > 0) {
          // "بخ وعشرين" was "خمسة وعشرين" or the like: the number is cut
          final cut = c.indexWhere((w) => w.n == amount && w.t.startsWith('و') && amount >= 20);
          if (cut > 0) doubts['spent:${spent.length}'] = '${c[cut - 1].raw} ${c[cut].raw}';
          spent.add((amount: amount, what: what, category: _categoryOf(what)));
          used = spending = true;
        }
      } else {
        spending = false;
      }
    }
    if (used) continue;

    const small = {'انا', 'النهارده', 'يعني', 'i', 'today'};
    // a wish that is over ("كنت عايز أروح") is a note, not a task
    if (t.any(_questions.contains) || (plan && t.contains('كنت'))) {
      notes.add(said());
    } else if (plan && !no) {
      final x = said({...small, 'عايز', 'عاوز', 'عايزه', 'ناوي', 'ناويه', 'لازم', 'نفسي', 'المفروض', 'محتاج', 'ياريت', 'يارييت', 'ريت', 'يا'});
      if (x.isNotEmpty) {
        if (t.any((w) => RegExp(r'^يا?ريي*ت$|^wish$').hasMatch(w))) doubts['todo:${todo.length}'] = said();
        todo.add(x);
      }
    } else if (!no && t.any(_deed)) {
      // a word that only looks like "I did" must not tick anything by itself
      final first = t.firstWhere((w) => !_openers.contains(w), orElse: () => '');
      if (!_deed(first)) doubts['done:${done.length}'] = said();
      done.add(said(small));
    } else if (c.length > 1 || no) {
      notes.add(said());
    }
  }
  doubt();
  return DayLog(
    prayers: prayers.values.toList(),
    quranPages: pages.clamp(0, 604),
    water: water.clamp(0, 20),
    exerciseMinutes: minutes.clamp(0, 600),
    exercise: sport,
    azkar: azkar.toList(),
    done: done.take(8).toList(),
    todo: todo.take(8).toList(),
    spent: spent,
    missed: missed,
    doubts: doubts,
    note: notes.join('، '),
  );
}

// ------------------------------------------------- misheard words, by the model

/// Asks the model on the phone to write misheard words as they were meant. It
/// only ever corrects words: [DayLog.corrected] checks each one, and the rules
/// above decide what was done.
const tidyPrompt = '''المستخدم مصري وحكى يومه بصوته، والموبايل كتب الكلام وفيه كلمات اتسمعت غلط: كلمة اتكتبت بدلها كلمة شبهها في النطق ومعناها مش راكب.
قسّم الكلام لجمل قصيرة بالترتيب، من أوله لآخره من غير ما تسيب حاجة. لكل جملة:
heard: الكلام زي ما هو مكتوب بالحرف.
means: نفس الكلمات بنفس الترتيب، بس الكلمة اللي اتسمعت غلط مكتوبة صح (اسم صلاة، أكلة، مكان، شغل).
أمثلة:
heard «شربت كوباية نية» means «شربت كوباية مية»
heard «صليت المغرف في المسجل» means «صليت المغرب في المسجد»
ما تزودش كلام المستخدم ما قالهوش، وما تغيرش الأرقام.''';

const tidySchema = {
  'type': 'object',
  'properties': {
    'lines': {
      'type': 'array',
      'maxItems': 14,
      'items': {
        'type': 'object',
        'properties': {
          'heard': {'type': 'string'},
          'means': {'type': 'string'},
        },
        'required': ['heard', 'means'],
      },
    },
  },
  'required': ['lines'],
};

/// Letters to change to get from [a] to [b].
int _apart(String a, String b) {
  var row = [for (var j = 0; j <= b.length; j++) j];
  for (var i = 1; i <= a.length; i++) {
    final next = [i];
    for (var j = 1; j <= b.length; j++) {
      next.add([row[j] + 1, next[j - 1] + 1, row[j - 1] + (a[i - 1] == b[j - 1] ? 0 : 1)].reduce((x, y) => x < y ? x : y));
    }
    row = next;
  }
  return row.last;
}

/// Words the rules decide by: whether it was done, how much, which prayer.
/// The model may not change one, nor write one that wasn't there.
bool _fixedWord(String t) =>
    _digits.hasMatch(t) ||
    _numberWords.containsKey(t) ||
    _numberWords.containsKey(t.replaceFirst(RegExp('^[بو]'), '')) ||
    _negated.hasMatch(t) ||
    _planned.hasMatch(t) ||
    _joins.contains(t) ||
    _questions.contains(t) ||
    _currency.hasMatch(t) ||
    _deed(t.replaceFirst(RegExp('^و'), ''));

/// [text] with the model's corrections that hold up, and what was heard for
/// each corrected word (by its folded form).
({String text, Map<String, String> heard}) _corrected(String text, Map<String, dynamic>? json) {
  String fold(String w) => foldText(w).replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');
  List<String> split(Object? x) => '${x ?? ''}'.split(RegExp(r'\s+')).where((w) => fold(w).isNotEmpty).toList();
  final words = text.split(RegExp(r'(?<=\s)')); // each keeps the space after it
  final heard = <String, String>{};
  var at = 0;
  for (final line in json?['lines'] is List ? json!['lines'] as List : const []) {
    if (line is! Map) continue;
    final from = split(line['heard']), to = split(line['means']);
    if (from.length != to.length) continue; // words added or lost
    for (var i = 0; i < from.length; i++) {
      final a = fold(from[i]), b = fold(to[i]);
      final k = words.indexWhere((w) => fold(w) == a, at);
      if (k < 0) continue;
      at = k + 1;
      if (a == b || a.length < 3 || _apart(a, b) > (a.length > 6 ? 2 : 1)) continue;
      if (_fixedWord(a) || _fixedWord(b) || _isPrayer(a)) continue;
      words[k] = words[k].replaceFirst(words[k].trim(), to[i]);
      // "كفتا" is only another spelling of "كفتة"
      String stem(String w) => w.replaceFirst(RegExp(r'[اهي]$'), '');
      if (stem(a) != stem(b)) heard[b] = from[i];
    }
  }
  return (text: words.join(), heard: heard);
}

/// The user wants an answer, or to be heard: not only to log.
bool wantsTalk(String text) {
  final t = foldText(text);
  final words = t.split(RegExp(r'[^\p{L}\p{N}]+', unicode: true));
  return text.contains(RegExp('[؟?]')) ||
      words.any(_questions.contains) ||
      const ['مش عارف', 'اعمل اي', 'ازاي', 'محتار', 'مضايق', 'متضايق', 'مضيق', 'مخنوق', 'زهقان', 'زعلان', 'خايف', 'قلقان', 'حاسس', 'تعبان نفسي', "don't know", 'what should', 'how do'].any(t.contains);
}

// -------------------------------------------------------- filled by the model

const dayLogSchema = {
  'type': 'object',
  'properties': {
    'prayers': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'name': {
            'type': 'string',
            'enum': ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'],
          },
          'on_time': {'type': 'boolean'},
          'focused': {'type': 'boolean'},
        },
        'required': ['name', 'on_time', 'focused'],
        'additionalProperties': false,
      },
    },
    'quran_pages': {'type': 'integer'},
    'water_glasses': {'type': 'integer'},
    'exercise_minutes': {'type': 'integer'},
    'exercise_type': {'type': 'string'},
    'azkar': {
      'type': 'array',
      'items': {
        'type': 'string',
        'enum': ['morning', 'evening', 'sleep'],
      },
    },
    'done': {
      'type': 'array',
      'items': {'type': 'string'},
    },
    'todo': {
      'type': 'array',
      'items': {'type': 'string'},
    },
    'spent': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'amount': {'type': 'number'},
          'what': {'type': 'string'},
          'category': {
            'type': 'string',
            'enum': ['food', 'groceries', 'transport', 'bills', 'home', 'health', 'family', 'shopping', 'learning', 'charity', 'other'],
          },
        },
        'required': ['amount', 'what', 'category'],
        'additionalProperties': false,
      },
    },
    'note': {'type': 'string'},
  },
  'required': ['prayers', 'quran_pages', 'water_glasses', 'exercise_minutes', 'exercise_type', 'azkar', 'done', 'todo', 'spent', 'note'],
  'additionalProperties': false,
};

const dayLogPrompt = 'إنت بتحوّل كلام المستخدم عن يومه لبيانات تتسجّل في دفتره. سجّل بس اللي قاله صراحةً، وما تخمّنش.\n'
    'prayers: الصلوات اللي قال إنه صلاها (fajr الفجر، dhuhr الضهر، asr العصر، maghrib المغرب، isha العشا). on_time=false لو قال إنه أخّرها أو قضاها. focused=false لو قال إنه ماكانش مركّز أو سرحان.\n'
    'quran_pages: عدد صفحات القرآن (0 لو ماقالش). water_glasses: كوبايات المية. exercise_minutes ودقايق الرياضة، و exercise_type نوعها.\n'
    'azkar: morning لو قال أذكار الصبح، evening لو أذكار المسا، sleep لو أذكار النوم.\n'
    'done: حاجات تانية عملها (زي "غسلت سناني")، كل واحدة في كلمتين تلاتة. todo: حاجات ناوي يعملها بعدين.\n'
    'spent: فلوس صرفها: amount الرقم و what صرفها في إيه و category من: food أكل، groceries بقالة، transport مواصلات وبنزين، bills فواتير، home بيت، health صحة، family عيلة، shopping تسوّق، learning تعلّم، charity صدقة، other تاني.\n'
    'note: أي إحساس أو ملاحظة قالها.\n'
    'اكتب النصوص بالعامية زي ما قالها. لو حاجة مش موجودة سيبها فاضية أو 0. رد بـ JSON بس.';
