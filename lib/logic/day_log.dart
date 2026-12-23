import '../l10n/app_localizations.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import '../data/docs/expenses.dart';
import 'bank_sms.dart' show guessCategory;
import 'coach_tools.dart' show foldText;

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
  });

  factory DayLog.fromWords(String text) => _read(text);

  /// Something counted: a prayer, pages, water, exercise, adhkar or spending.
  bool get hasFacts => prayers.isNotEmpty || quranPages > 0 || water > 0 || exerciseMinutes > 0 || azkar.isNotEmpty || spent.isNotEmpty;

  /// Nothing to write but feelings: that is talk, not a log.
  bool get isTalk => !hasFacts && done.isEmpty && todo.isEmpty;

  bool get isEmpty => isTalk && note.isEmpty;

  /// The lines shown to the user before saving.
  List<String> describe(AppLocalizations l10n) {
    String amt(num a) => a == a.roundToDouble() ? '${a.round()}' : '$a';
    return [
      for (final p in prayers)
        l10n.fmt(p.focused ? (p.onTime ? 'logPrayer' : 'logPrayerLate') : 'logPrayerUnfocused', {'p': l10n.get(p.prayer)}),
      if (quranPages > 0) l10n.fmt('logQuran', {'n': quranPages}),
      if (water > 0) l10n.fmt('logWater', {'n': water}),
      if (exerciseMinutes > 0) l10n.fmt('logExercise', {'n': exerciseMinutes, 'a': exercise.isEmpty ? '' : ' ($exercise)'}),
      for (final a in azkar) l10n.get(a == 'morning' ? 'morningAzkar' : 'eveningAzkar'),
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
final _planned = RegExp(r'^(?:عايز|عاوز|عايزه|ناوي|ناويه|لازم|نفسي|المفروض|محتاج|بكره|بكرا|هبقي|فكرني|ضيف|ضيفلي|حط|حطلي|زود|خلي|remind|add|set|will|want|need|tomorrow|should|plan)$'
    r'|^ه(?:صل|شر|قر|تم|عم|رو|كل|دف|شت|جي|خل|ذاك|زور|نام|بد|حض|غس|رت|كت|ساف|قاب|شوف|سجل|راجع)');
// words that end like "I did", and aren't something done
const _notDeeds = {
  'كنت', 'وقت', 'بيت', 'بنت', 'موت', 'صوت', 'نت', 'انت', 'اخت', 'زيت', 'تلت', 'سكت', 'تحت', 'سبت', 'بقيت', 'لقيت', 'حسيت', 'زهقت', 'تعبت', 'زعلت', //
  'اتضايقت', 'اضايقت', 'اتخنقت', 'خفت', 'قلقت', 'اتاخرت', 'تاخرت', 'فرحت', 'اتبسطت', 'عرفت', 'فكرت', 'حبيت', 'كرهت', 'نسيت', 'ندمت', 'كويت', 'سرحت', 'بجد',
};
const _englishDeeds = {'went', 'read', 'drank', 'ate', 'ran', 'did', 'made', 'bought', 'met', 'wrote', 'paid', 'spent', 'took', 'slept', 'swam'};
const _joins = {'و', 'بس', 'لكن', 'بعدين', 'وبعدين', 'بعدها', 'وبعدها', 'وبعد', 'ثم', 'and', 'then', 'but'};
const _spendVerbs = {'صرفت', 'دفعت', 'اشتريت', 'شريت', 'جبت', 'spent', 'paid', 'bought'};
final _currency = RegExp(r'^(?:ريال|ريالات|جنيه|جنيهات|جنيهه|دولار|sar|egp|riyals?|pounds?|dollars?)$');
final _pages = RegExp(r'^(?:صفح\p{L}*|pages?)$', unicode: true);
final _glasses = RegExp(r'^(?:كوباي\p{L}*|كباي\p{L}*|كوب|اكواب|كاس|كاسات|glass|glasses|cups?)$', unicode: true);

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
      final second = _deed(w.t) && !const {'ولا', 'ما'}.contains(now.lastOrNull?.t) && now.any((x) => _deed(x.t) || _negated.hasMatch(x.t) || x.t == 'كنت');
      if (joined || second) close();
      now.add(joined ? (raw: w.raw.replaceFirst('و', ''), t: w.n != null ? w.t : w.t.substring(1), n: w.n) : w);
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

DayLog _read(String text) {
  final prayers = <String, ({String prayer, bool onTime, bool focused})>{};
  var last = <String>[]; // the prayers just named, for "… بس كنت سرحان"
  var pages = 0, water = 0, minutes = 0;
  var sport = '';
  var spending = false;
  final azkar = <String>{}, done = <String>[], todo = <String>[], notes = <String>[];
  final spent = <({num amount, String what, String category})>[];

  for (final c in _clauses(text)) {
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
    if (any(['كل', 'خمس', 'جميع', 'all']) && noun) named = [..._prayerNames.keys];
    final told = verb || (last.isNotEmpty && _isPrayer(t.first)) || ((noun || named.isNotEmpty) && (wandered || any(['وقته', 'وقتها', 'حاضر', 'جماعه', 'مسجد', 'قضا']) || (noun && late)));
    if (named.isNotEmpty && told && !no && !plan && !any(['سنه', 'نافله', 'تراويح', 'وتر', 'ضحي', 'ركعتين'])) {
      for (final p in named) {
        prayers[p] = (prayer: p, onTime: !late, focused: !wandered);
      }
      last = named;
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
          sport = any(['مشيت']) ? 'مشي' : any(['جريت']) ? 'جري' : any(['سبحت']) ? 'سباحة' : [for (final w in c) if (const ['جيم', 'كوره', 'عجله', 'gym'].contains(_bare(w.t))) w.raw].firstOrNull ?? sport;
          used = true;
        }
      }
      final paid = any(_spendVerbs), money = t.any(_currency.hasMatch);
      final amounts = [for (final w in c) if (w.n != null) w];
      if (amounts.isNotEmpty && (paid || money || (spending && c.first.n != null)) && !part(['مرتب', 'قبضت', 'استلمت', 'ميزاني', 'salary', 'budget'])) {
        final what = [
          for (final w in c)
            if (w.n == null && !_currency.hasMatch(w.t) && !_spendVerbs.contains(w.t) && !const {'في', 'علي', 'ب', 'بـ', 'من', 'ل', 'عند', 'انا', 'النهارده', 'for', 'on', 'in', 'at', 'i', 'the', 'a', 'today'}.contains(w.t)) w.raw,
        ].take(5).join(' ');
        // "3 تفاحات بـ 15 ريال": the amount is the one beside the currency
        final at = c.indexWhere((w) => _currency.hasMatch(w.t));
        final amount = (at > 0 ? c[at - 1].n : null) ?? amounts.last.n!;
        if (amount > 0) {
          spent.add((amount: amount, what: what, category: guessCategory(what)));
          used = spending = true;
        }
      } else {
        spending = false;
      }
    }
    if (used) continue;

    const small = {'انا', 'النهارده', 'يعني', 'i', 'today'};
    if (t.any(_questions.contains)) {
      notes.add(said());
    } else if (plan && !no) {
      final x = said({...small, 'عايز', 'عاوز', 'عايزه', 'ناوي', 'ناويه', 'لازم', 'نفسي', 'المفروض', 'محتاج'});
      if (x.isNotEmpty) todo.add(x);
    } else if (!no && t.any(_deed)) {
      done.add(said(small));
    } else if (c.length > 1 || no) {
      notes.add(said());
    }
  }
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
    note: notes.join('، '),
  );
}

/// The user wants an answer, or to be heard: not only to log.
bool wantsTalk(String text) {
  final t = foldText(text);
  final words = t.split(RegExp(r'[^\p{L}\p{N}]+', unicode: true));
  return text.contains(RegExp('[؟?]')) ||
      words.any(_questions.contains) ||
      const ['مش عارف', 'اعمل اي', 'ازاي', 'محتار', 'مضايق', 'متضايق', 'مضيق', 'مخنوق', 'زهقان', 'زعلان', 'خايف', 'قلقان', 'حاسس', 'تعبان نفسي', "don't know", 'what should', 'how do'].any(t.contains);
}
