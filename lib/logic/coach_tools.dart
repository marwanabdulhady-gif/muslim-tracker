import 'package:flutter/material.dart' show DateUtils;
import 'package:intl/intl.dart';

import '../data/docs/expenses.dart';
import '../data/docs/heart.dart';
import '../data/docs/library.dart';
import '../data/docs/plans.dart';
import '../data/docs/relatives.dart';
import '../data/docs/synced_doc.dart';
import '../l10n/app_localizations.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'bank_sms.dart' show normalizeDigits;
import 'day_log.dart';
import 'day_score.dart';
import 'insights.dart';
import 'period_summary.dart' show weekStart, westernDigits;

// The coach's tools. A small model only decides WHAT to look up or do, as JSON
// locked to [toolSchema]. The app corrects what it can read from the question
// itself (dates, amounts, names), does the searching and the arithmetic, and
// turns every change into a button the user has to tap.

// ---------------------------------------------------------------- the call

const _lookTools = {'look_days', 'look_spending', 'look_notes', 'look_family', 'look_plans', 'look_library'};
const _doTools = {'add_todo', 'finish_todo', 'set_main_task', 'remind', 'reached_relative', 'set_budget', 'make_plan', 'open', 'web_search'};

const toolAreas = ['all', 'prayer', 'quran', 'azkar', 'water', 'exercise', 'tasks', 'mood'];
const _openIds = {
  'prayer': 'prayer',
  'quran': 'quran',
  'azkar': 'quran',
  'water': 'water',
  'exercise': 'fitness',
  'tasks': 'tasks',
  'mood': 'mood',
};
const toolPeriods = ['none', 'today', 'yesterday', 'tomorrow', 'this_week', 'last_week', 'this_month', 'last_month', 'all'];

final toolSchema = <String, dynamic>{
  'type': 'object',
  'properties': {
    'calls': {
      'type': 'array',
      'items': {
        'type': 'object',
        'properties': {
          'tool': {
            'type': 'string',
            'enum': ['chat', ..._lookTools, ..._doTools, 'log_day'],
          },
          'area': {'type': 'string', 'enum': toolAreas},
          'period': {'type': 'string', 'enum': toolPeriods},
          'text': {'type': 'string'},
        },
        'required': ['tool', 'area', 'period', 'text'],
        'additionalProperties': false,
      },
      'minItems': 1,
      'maxItems': 3,
    },
  },
  'required': ['calls'],
  'additionalProperties': false,
};

const toolPrompt = 'إنت بتختار أدوات التطبيق المناسبة لكلام المستخدم. ما تردش على السؤال، اختار الأدوات بس.\n'
    'look_days: أرقام أيامه في area (صلاة، قرآن، أذكار، مية، رياضة، مهام، مزاج، أو all لليوم كله).\n'
    'look_spending: صرف كام. text: الحاجة اللي بيسأل عنها، أو فاضي لكل المصاريف.\n'
    'look_notes: يدوّر في خواطره ومهامه على كلمة. look_family: آخر مرة كلّم أو زار حد من أهله، text: مين.\n'
    'look_plans: مشاريعه وأهدافه. look_library: كتبه وكورساته.\n'
    'add_todo: يضيف مهمة. finish_todo: يعلّم على مهمة إنها خلصت. set_main_task: أهم مهمة في اليوم.\n'
    'remind: يفكّره بحاجة في وقت، text: الحاجة. reached_relative: بيقول إنه كلّم أو زار قريب، text: مين.\n'
    'set_budget: ميزانية الشهر. make_plan: يعمل خطة لمشروع أو هدف. open: يفتح قسم area.\n'
    'log_day: بيحكي حاجات عملها وعايز تتسجل (صلى، شرب، اتمرن، صرف).\n'
    'web_search: معلومة عامة مش من دفتره. chat: كلام أو نصيحة ومفيش أداة مناسبة.\n'
    'period: الوقت اللي قاله، أو none. أداة واحدة غالبًا، وأكتر بس لو طلب كذا حاجة.\n'
    'أمثلة:\n'
    'صرفت كام على القهوة الشهر ده؟ → look_spending, all, this_month, "القهوة"\n'
    'كلمت خالتي امتى؟ → look_family, all, none, "خالتي"\n'
    'كلمت خالتي النهارده → reached_relative, all, today, "خالتي"\n'
    'فكرني أدفع النت بكره الساعة 5 → remind, all, tomorrow, "أدفع النت"\n'
    'صليت الضهر وشربت كوبايتين مية → log_day, all, today, ""\n'
    'أنا زهقان → chat, all, none, ""\n'
    'رد بـ JSON بس.';

class ToolCall {
  final String tool, area, period, text;
  const ToolCall(this.tool, {this.area = 'all', this.period = 'none', this.text = ''});

  static ToolCall? fromJson(Object? j) {
    if (j is! Map) return null;
    final tool = '${j['tool']}';
    if (!_lookTools.contains(tool) && !_doTools.contains(tool) && tool != 'log_day') return null;
    final text = '${j['text'] ?? ''}'.replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'^["«\s]+|["»\s.؟?،]+$'), '');
    return ToolCall(
      tool,
      area: toolAreas.contains(j['area']) ? '${j['area']}' : 'all',
      period: toolPeriods.contains(j['period']) ? '${j['period']}' : 'none',
      text: text.length > 80 ? text.substring(0, 80).trim() : text,
    );
  }

  @override
  String toString() => '$tool($area, $period, "$text")';
}

/// The model's answer as calls, still to be checked by [settleCalls].
/// Empty means "just talk".
List<ToolCall> toolCallsFrom(Map<String, dynamic>? j) {
  final out = <ToolCall>[];
  final seen = <String>{};
  for (final x in (j?['calls'] is List ? j!['calls'] as List : const [])) {
    final c = ToolCall.fromJson(x);
    if (c != null && seen.add('$c')) out.add(c);
  }
  return out.take(3).toList();
}

// ---------------------------------------------------------------- reading words

/// Arabic text in one plain spelling, so "أمّي" finds "امى".
String foldText(String s) => normalizeDigits(s)
    .toLowerCase()
    .replaceAll(RegExp('[\u064B-\u065F\u0670\u0640]'), '')
    .replaceAll(RegExp('[أإآٱ]'), 'ا')
    .replaceAll('ى', 'ي')
    .replaceAll('ة', 'ه');

final _notWord = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
List<String> _words(String s) => foldText(s).split(_notWord).where((w) => w.isNotEmpty).toList();

/// A word without "و/ف/ب/ل/ك" and "ال" in front.
String _stem(String w) {
  for (final p in const ['وال', 'بال', 'فال', 'كال', 'لل', 'ال']) {
    if (w.startsWith(p) && w.length - p.length >= 2) return w.substring(p.length);
  }
  return w;
}

const _emptyWords = {
  'في', 'من', 'علي', 'عن', 'الي', 'انا', 'كان', 'كنت', 'كتبت', 'كتبته', 'كتبتها', 'كتبتهم', 'كاتب', 'ايه', 'اي', 'امتي', 'فين', 'كام', 'هل', 'ده', 'دي', 'اللي', 'حاجه',
  'دور', 'دورلي', 'دوري', 'لي', 'ليا', 'هات', 'هاتلي', 'وريني', 'اخر', 'مره', 'مرة', 'خواطري', 'خاطره', 'خواطر', 'مذكراتي', 'دفتري', 'الدفتر', 'ملاحظاتي',
  'و', 'او', 'لما', 'عشان', 'صرفت', 'مصاريف', 'مصروف', 'المصاريف', 'فلوس', 'قلت', 'سجلت', 'the', 'a', 'my', 'in', 'on', 'what', 'when', 'did', 'i', 'about',
  'find', 'search', 'how', 'much', 'was', 'write', 'wrote', 'notes', 'for', 'to', 'of',
};

const _timeWords = {
  'شهر', 'اسبوع', 'اسبوعين', 'شهرين', 'سنه', 'يوم', 'ايام', 'فات', 'ماضي', 'نهارده', 'النهارده', 'انهارده', 'امبارح', 'قارن', 'بشهر', 'باسبوع', 'قد', 'اد', //
  'this', 'last', 'week', 'month', 'year', 'today', 'yesterday', 'many', 'days', 'day', 'spend', 'spent', 'compare', 'with',
};

List<String> _keywords(String s) =>
    [for (final w in _words(s)) if (!_emptyWords.contains(w)) _stem(w)].where((w) => w.length >= 2 && !_emptyWords.contains(w)).toList();

/// Whether [hay] holds every word of [words] (at the start of one of its words).
bool _holds(String hay, List<String> words) {
  final h = _words(hay);
  return words.every((w) => h.any((x) => x.startsWith(w) || _stem(x).startsWith(w)));
}

/// Whether [text] holds all of [words], in any Arabic spelling. No words: yes.
bool holdsWords(String text, String words) {
  final all = _words(words);
  final w = [for (final x in all) if (!_emptyWords.contains(x)) _stem(x)];
  return _holds(text, w.isEmpty ? all : w);
}

/// True when the message may need a tool, so it's worth asking the model
/// which. Anything else goes straight to a normal answer.
bool maySuitTool(String q) {
  final t = foldText(q);
  if (normalizeDigits(q).contains(RegExp(r'[\d؟?]'))) return true;
  final words = _words(q);
  return const [
    'كام', 'قد ايه', 'اد ايه', 'امتي', 'اخر مره', 'اول مره', 'امبارح', 'بكره', 'بكرا', 'الاسبوع', 'الشهر', 'النهارده', 'الساعه', //
    'فكرني', 'ذكرني', 'نبهني', 'دور', 'ابحث', 'هات', 'وريني', 'لخص', 'قارن', 'ايه اللي', 'عملت', 'كتبت', 'ميزاني', 'مصاريف', 'مصروف',
    'مشروع', 'خطه', 'خطط', 'خطوات', 'هدف', 'اهداف', 'الخطوه', 'صحيني', 'تنسني', 'وديني', 'مين من', 'بقالي', 'كتاب', 'كورس', 'علي النت', 'جوجل', 'مين هو', 'مين هي', 'يعني ايه', 'معلومات', 'معلومه',
    'how many', 'how much', 'when', 'last time', 'yesterday', 'tomorrow', 'today', 'week', 'month', 'remind', 'search', 'find', 'look up', 'show me',
    'add ', 'open ', 'budget', 'spent', 'spend', 'compare', 'project', 'plan', 'book', 'course', 'who is', 'what is',
  ].any(t.contains) ||
      const [
        'ضيف', 'ضيفلي', 'حط', 'حطلي', 'سجل', 'سجلي', 'سجللي', 'افتح', 'افتحلي', 'علم', 'خلصت', 'اعمل', 'اعملي', 'اعمللي', 'خلي', 'زود', //
        'صليت', 'شربت', 'قريت', 'اتمرنت', 'مشيت', 'جريت', 'دفعت', 'صرفت', 'كلمت', 'زرت', 'اشتريت', 'مهامي', 'المهام',
        'log', 'prayed', 'drank', 'finished', 'called', 'visited', 'paid', 'bought',
      ].any((w) => words.any((x) => x == w || x == 'و$w'));
}

/// The message is about how the user is doing in the journal, so the numbers
/// belong in the answer.
bool asksAboutSelf(String q) {
  final t = foldText(q);
  return _areaIn(t) != null || const ['ماشي كويس', 'شايفني', 'شايف اني', 'اسبوعي', 'يومي', 'ارقامي', 'مستواي', 'خطتي', 'هدفي', 'اهدافي', 'my week', 'my day', 'my goal', 'my plan', 'am i doing'].any(t.contains);
}

const _areaWords = {
  'prayer': ['صلا', 'صلي', 'فرض', 'فروض', 'الفجر', 'الضهر', 'العصر', 'المغرب', 'العشا', 'pray', 'fajr', 'dhuhr', 'asr', 'maghrib', 'isha'],
  'quran': ['قران', 'الورد', 'مصحف', 'ختم', 'quran'],
  'azkar': ['اذكار', 'azkar'],
  'water': ['ميه', 'مايه', 'مياه', 'water'],
  'exercise': ['رياض', 'تمرن', 'اتمرن', 'تمرين', 'تمارين', 'مشيت', 'جريت', 'جيم', 'exercis', 'workout', 'gym'],
  'mood': ['مزاج', 'mood'],
  'tasks': ['مهام', 'مهمه', 'مهمات', 'task', 'to-do', 'todo'],
};

/// The one area a question names, or null when it names none or several.
String? _areaIn(String t) {
  // by the start of a word: "مواصلات" is not about "صلا"
  final words = [
    for (final w in _words(t))
      if (!_stem(w).startsWith('رياضيات')) ...[w, _stem(w), if (w.length > 3 && 'بوهلن'.contains(w[0])) w.substring(1)],
  ];
  final hit = [for (final e in _areaWords.entries) if (e.value.any((k) => words.any((w) => w.startsWith(k)))) e.key];
  return hit.length == 1 ? hit.first : null;
}

/// Checks the model's choice against the user's own words. Small models mix up
/// "did I…?" with "I did…", and like to offer things nobody asked for.
List<ToolCall> settleCalls(List<ToolCall> calls, String question) {
  final t = foldText(question);
  final words = _words(question);
  bool has(List<String> w) => w.any(t.contains);
  final asks = question.contains(RegExp('[؟?]')) ||
      has(['امتي', 'قد ايه', 'اد ايه', 'اخر مره', 'قارن', 'وريني', 'لخص', 'how m', 'when', 'last time', 'compare', 'show me']) ||
      words.any(const ['كام', 'ايه', 'هل', 'مين', 'فين', 'what', 'did', 'who', 'which'].contains);
  final area = _areaIn(t);
  final book = words.any(const ['كتب', 'كتبي', 'الكتب'].contains) || has(['كتاب', 'كورس', 'مكتب', 'مسلسل', 'بودكاست', 'book', 'course', 'library', 'podcast']);
  final kin = has(['اهل', 'عيل', 'قراي', 'رحم', 'family', 'relative', 'كلمت', 'زرت', 'called', 'visited']) ||
      _relationWords.values.any((v) => v.any((w) => words.contains(w) || words.contains('ل$w')));
  final out = <ToolCall>[];
  for (final c in calls) {
    var tool = c.tool;
    if (tool == 'log_day' && asks) tool = area == null && kin && has(['كلمت', 'زرت']) ? 'look_family' : 'look_days';
    if (has(['افتح', 'وديني', 'open ', 'go to']) && !asks) tool = 'open';
    if (tool == 'look_spending' && !asks && has(['صرفت', 'دفعت', 'spent', 'paid']) && t.contains(RegExp(r'\d'))) tool = 'log_day';
    if (tool == 'finish_todo' && asks) tool = 'look_days';
    if (tool == 'reached_relative' && asks) tool = 'look_family';
    if (tool == 'look_family' && !asks && has(['كلمت', 'زرت', 'زورت', 'رحت', 'called', 'visited'])) tool = 'reached_relative';
    if (tool == 'look_family' && t.contains(RegExp(r'(?:قلت|كتبت)\s+(?:\S+\s+)?عن\s'))) tool = 'look_notes';
    if (tool == 'look_family' && !kin) tool = area != null ? 'look_days' : (has(['مين هو', 'مين هي', 'who is']) ? 'web_search' : tool);
    if (tool == 'look_library' && !book) tool = area != null ? 'look_days' : 'look_notes';
    if (tool == 'look_days' && area == null && has(['مشروع', 'هدف', 'اهداف', 'خطط', 'خطتي', 'project', 'goal'])) tool = 'look_plans';
    if (tool == 'web_search' && book && has(['وصلت', 'فاضل', 'خلصت', 'قريت'])) tool = 'look_library';
    final asked = switch (tool) {
      'remind' => has(['فكر', 'ذكر', 'نبه', 'صحيني', 'تنسني', 'remind', 'wake me']),
      'make_plan' => has(['خطه', 'خطط', 'خطوات', 'قسم', 'مشروع', 'هدف', 'plan', 'project', 'goal', 'road']),
      'open' => has(['افتح', 'وديني', 'open', 'go to']),
      'set_budget' => has(['ميزاني', 'budget']),
      'web_search' => !has(['صرفت', 'مصاريف', 'صليت', 'قريت كام']),
      'finish_todo' => has(['خلص', 'علم', 'شطب', 'عملت', 'done', 'finish', 'tick']),
      'reached_relative' => has(['كلمت', 'زرت', 'زورت', 'رحت', 'بعت', 'called', 'visited', 'messaged', 'talked']),
      'log_day' => !has(['فكرني', 'ضيف']),
      // a tiny model may repeat an example from its instructions: look only for
      // what the message is about
      'look_spending' => t.contains(RegExp(r'\d')) || has(['صرف', 'خد مني', 'خدت مني', 'مصاريف', 'فلوس', 'دفع', 'ميزاني', 'كلف', 'اشتري', 'جبت', 'بكام', 'ريال', 'جنيه', 'spen', 'paid', 'cost', 'money', 'budget', 'bought']),
      'look_family' => kin,
      'look_plans' => has(['مشروع', 'مشاريع', 'هدف', 'اهداف', 'خطه', 'خطط', 'خطتي', 'الخطوه', 'project', 'goal', 'plan', 'step']),
      'look_library' => book,
      // "تعبت من الشغل النهارده" is talk, not a question about the day
      'look_days' => (asks || has(['شوف', 'هات', 'اعرض', 'راجع', 'قول', 'tell', 'show', 'did i'])) && (area != null || rangeInText(question, DateTime.now()) != null || has(['عملت', 'انجز', 'ماشي', 'يومي', 'did i', 'my day', 'اسبوعي', 'شهري'])),
      'look_notes' => has(['كتب', 'قلت', 'خواطر', 'خاطر', 'دفتر', 'دور', 'ابحث', 'فين', 'لاقي', 'هات', 'ملاحظ', 'مذكر', 'wrote', 'note', 'find', 'search', 'look']),
      _ => true,
    };
    if (!asked) continue;
    final next = ToolCall(tool, area: area ?? c.area, period: c.period, text: c.text);
    if (!out.any((o) => o.tool == next.tool && (o.text == next.text || tool == 'log_day' || tool == 'look_days'))) out.add(next);
  }
  if (has(['علي النت', 'جوجل', 'search the web', 'google'])) out.removeWhere((c) => c.tool == 'look_days' || c.tool == 'look_notes');
  if (out.any((c) => c.tool == 'open')) return [out.firstWhere((c) => c.tool == 'open')];
  if (out.length > 1) {
    // the extra guesses of a small model: the web, or plans when making one
    if (!has(['النت', 'جوجل', 'مين هو', 'مين هي', 'يعني ايه', 'ابحث', 'web', 'google', 'search', 'online'])) out.removeWhere((c) => c.tool == 'web_search');
    if (out.any((c) => c.tool == 'make_plan')) out.removeWhere((c) => c.tool == 'look_plans');
  }
  if (out.isEmpty && asks && area == 'tasks') out.add(const ToolCall('look_days', area: 'tasks'));
  if (out.isEmpty && has(['يعني ايه', 'مين هو', 'مين هي', 'علي النت', 'who is', 'what is a', 'search the web'])) {
    out.add(ToolCall('web_search', text: question.replaceAll(RegExp('[؟?]'), '').replaceFirst(RegExp(r'^\s*(?:يعني\s+(?:إيه|ايه)|مين\s+(?:هو|هي)|(?:دور|ابحث)\S*\s+(?:على|علي)\s+النت\s+(?:عن|على|علي))\s+'), '').trim()));
  }
  return out;
}

// ---------------------------------------------------------------- reading time

/// Whole days, both ends included. [key] names it (an l10n key or ready text).
class DayRange {
  final DateTime from, to;
  final String key;
  const DayRange(this.from, this.to, this.key);
  int get length => DateUtils.dateOnly(to).difference(DateUtils.dateOnly(from)).inHours ~/ 23.5 + 1;
  bool holds(DateTime d) => !d.isBefore(from) && !d.isAfter(to);
}

DateTime _plus(DateTime d, int days) => DateTime(d.year, d.month, d.day + days);

const _months = {
  1: ['يناير', 'january'],
  2: ['فبراير', 'february'],
  3: ['مارس', 'march'],
  4: ['ابريل', 'april'],
  5: ['مايو'],
  6: ['يونيو', 'june'],
  7: ['يوليو', 'july'],
  8: ['اغسطس', 'august'],
  9: ['سبتمبر', 'september'],
  10: ['اكتوبر', 'october'],
  11: ['نوفمبر', 'november'],
  12: ['ديسمبر', 'december'],
};
const _weekdays = {
  1: ['الاتنين', 'الاثنين', 'monday'],
  2: ['التلات', 'الثلاثاء', 'tuesday'],
  3: ['الاربع', 'wednesday'],
  4: ['الخميس', 'thursday'],
  5: ['الجمعه', 'friday'],
  6: ['السبت', 'saturday'],
  7: ['الاحد', 'يوم الحد', 'sunday'],
};

/// The past days a question talks about, read from its own words (surer than
/// the model). Null when it names none.
DayRange? rangeInText(String q, DateTime now) {
  final t = foldText(q);
  final today = DateUtils.dateOnly(now);
  bool has(List<String> w) => w.any(t.contains);
  final n = RegExp(r'(?:اخر|last|past)\s+(\d{1,3})\s*(يوم|ايام|day|اسبوع|اسابيع|week|شهر|شهور|اشهر|month)').firstMatch(t);
  if (n != null) {
    final k = int.parse(n.group(1)!).clamp(1, 366);
    final unit = n.group(2)!;
    final days = (unit.contains('سب') || unit == 'week' ? k * 7 : unit.contains('ش') || unit == 'month' ? k * 30 : k).clamp(1, 731);
    return DayRange(_plus(today, 1 - days), today, 'ctLastDays:$days');
  }
  final prev = !has(['الاسبوع ده', 'الشهر ده', 'this week', 'this month']) && has(['اللي فات', 'الي فات', 'الماضي', 'اللي قبل', 'last ']);
  if (has(['اول امبارح', 'day before yesterday'])) return DayRange(_plus(today, -2), _plus(today, -2), 'ctDay');
  if (has(['امبارح', 'yesterday'])) return DayRange(_plus(today, -1), _plus(today, -1), 'ctYesterday');
  if (t.contains('اسبوعين')) return DayRange(_plus(today, -13), today, 'ctLastDays:14');
  if (t.contains('شهرين')) return DayRange(_plus(today, -59), today, 'ctLastDays:60');
  if (has(['اسبوع', 'week'])) {
    if (has(['اخر اسبوع'])) return DayRange(_plus(today, -6), today, 'ctLastDays:7');
    final s = weekStart(today);
    return prev ? DayRange(_plus(s, -7), _plus(s, -1), 'ctLastWeek') : DayRange(s, today, 'ctThisWeek');
  }
  for (final m in _months.entries) {
    if (m.value.any(t.contains) || RegExp('شهر ${m.key}(?!\\d)').hasMatch(t)) {
      final y = m.key > now.month ? now.year - 1 : now.year;
      final end = DateTime(y, m.key + 1, 0);
      return DayRange(DateTime(y, m.key), end.isAfter(today) ? today : end, 'ctMonth');
    }
  }
  if (has(['شهر', 'month'])) {
    if (has(['اخر شهر'])) return DayRange(_plus(today, -29), today, 'ctLastDays:30');
    return prev
        ? DayRange(DateTime(now.year, now.month - 1), DateTime(now.year, now.month, 0), 'ctLastMonth')
        : DayRange(DateTime(now.year, now.month), today, 'ctThisMonth');
  }
  if (has(['السنه', 'this year'])) return DayRange(DateTime(now.year), today, 'ctThisYear');
  if (has(['النهارده', 'انهارده', 'النهاردة', 'اليوم ده', 'today'])) return DayRange(today, today, 'ctToday');
  for (final w in _weekdays.entries) {
    if (w.value.any(t.contains)) {
      final back = (today.weekday - w.key) % 7;
      final d = _plus(today, -(back == 0 && prev ? 7 : back));
      return DayRange(d, d, 'ctDay');
    }
  }
  return null;
}

DayRange? _rangeNamed(String period, DateTime now) => switch (period) {
      'today' => rangeInText('today', now),
      'yesterday' => rangeInText('yesterday', now),
      'this_week' => rangeInText('this week', now),
      'last_week' => rangeInText('last week', now),
      'this_month' => rangeInText('this month', now),
      'last_month' => rangeInText('last month', now),
      _ => null,
    };

/// The matching earlier days, for "compared to before". A week or month that
/// isn't over is compared with the same days of the one before.
DayRange _before(DayRange r) {
  switch (r.key) {
    case 'ctThisWeek':
      return DayRange(_plus(r.from, -7), _plus(r.to, -7), 'ctSameLastWeek');
    case 'ctThisMonth' || 'ctLastMonth' || 'ctMonth':
      final from = DateTime(r.from.year, r.from.month - 1);
      final lastDay = DateTime(r.from.year, r.from.month, 0).day;
      final whole = DateTime(r.to.year, r.to.month + 1, 0).day == r.to.day;
      return DayRange(from, DateTime(from.year, from.month, whole ? lastDay : r.to.day.clamp(1, lastDay)), r.key == 'ctThisMonth' ? 'ctSameLastMonth' : 'ctMonth');
    default:
      return DayRange(_plus(r.from, -r.length), _plus(r.from, -1), 'ctBefore');
  }
}

bool _asksCompare(String q) {
  final t = foldText(q);
  return ['قارن', 'مقارنه', 'زاد', 'احسن من', 'اكتر من', 'اقل من', 'compare', 'more than', 'less than', 'better than'].any(t.contains);
}

bool _asksLastTime(String q) {
  final t = foldText(q);
  return ['امتي', 'اخر مره', 'when', 'last time'].any(t.contains);
}

const _hourWords = {
  'واحده': 1, 'اتنين': 2, 'تلاته': 3, 'ثلاثه': 3, 'اربعه': 4, 'خمسه': 5, 'سته': 6, 'سبعه': 7, 'تمانيه': 8, 'ثمانيه': 8, 'تسعه': 9, 'عشره': 10, //
  'حداشر': 11, 'اتناشر': 12,
};

/// When to remind, read from the question: "بعد نص ساعة", "الساعة 6 ونص",
/// "بكره الصبح". Null when it names no time.
DateTime? timeInText(String q, DateTime now) {
  final t = foldText(q);
  final tomorrow = t.contains('بكره') || t.contains('بكرا') || t.contains('tomorrow');
  bool has(List<String> w) => w.any(t.contains);
  final after = RegExp(r'(?:بعد|كمان|in)\s+(\d{1,3}|نص|ربع|half an)?\s*(دقيقه|دقايق|دقائق|minute|ساعتين|ساعه|ساعات|hour)').firstMatch(t);
  if (after != null) {
    final n = after.group(1), unit = after.group(2)!;
    final hour = unit.startsWith('ساع') || unit == 'hour';
    final minutes = unit == 'ساعتين'
        ? 120
        : n == 'نص' || n == 'half an'
            ? 30
            : n == 'ربع'
                ? 15
                : (int.tryParse(n ?? '') ?? 1) * (hour ? 60 : 1);
    return now.add(Duration(minutes: minutes));
  }
  int? h;
  var min = 0;
  final digits = RegExp(r'(?:الساعه|ساعه|at)\s+(\d{1,2})(?::(\d{2}))?').firstMatch(t) ?? RegExp(r'\b(\d{1,2}):(\d{2})\b').firstMatch(t);
  if (digits != null) {
    h = int.parse(digits.group(1)!);
    min = int.tryParse(digits.group(2) ?? '') ?? 0;
  } else {
    final w = RegExp(r'الساعه\s+(\S+)').firstMatch(t)?.group(1);
    h = _hourWords[w];
  }
  if (h != null) {
    if (h > 23 || min > 59) return null;
    if (min == 0) {
      if (RegExp(r'\sو\s?نص').hasMatch(t)) min = 30;
      if (RegExp(r'\sو\s?ربع').hasMatch(t)) min = 15;
      if (RegExp(r'\sو\s?تلت').hasMatch(t)) min = 20;
    }
  }
  final morning = has(['الصبح', 'صباح', 'الفجر', ' am', 'morning']);
  final evening = has(['بالليل', 'بليل', 'مساء', 'المغرب', 'العصر', 'العشا', 'الضهر', 'الظهر', ' pm', 'evening', 'tonight', 'afternoon']);
  if (h == null) {
    if (!tomorrow && !morning && !evening) return null;
    h = has(['الفجر'])
        ? 5
        : morning
            ? 9
            : has(['الضهر', 'الظهر'])
                ? 13
                : has(['العصر', 'afternoon'])
                    ? 16
                    : has(['المغرب'])
                        ? 18
                        : evening
                            ? 20
                            : 9;
  } else if (h <= 12) {
    if (evening && h < 12) h += 12;
    if (morning && h == 12) h = 0;
    if (evening && h == 12 && has(['بالليل', 'بليل'])) h = 0;
    if (!morning && !evening) {
      if (tomorrow) {
        if (h < 7) h += 12;
      } else if (h < 12 && !DateTime(now.year, now.month, now.day, h, min).isAfter(now)) {
        h += 12; // the next time the clock shows it
      }
    }
  }
  var at = DateTime(now.year, now.month, now.day + (tomorrow ? 1 : 0), h, min);
  if (!at.isAfter(now)) at = DateTime(at.year, at.month, at.day + 1, h, min);
  return at;
}

// ---------------------------------------------------------------- the tools

/// What the tools found and what they offer to do.
class ToolResult {
  final List<String> facts; // written by the app, never by the model
  final List<CoachAction> actions; // each one runs only when tapped
  final bool logDay; // the message tells what the user did: use the day log
  final String logText; // only these words of it, or '' for all
  const ToolResult({this.facts = const [], this.actions = const [], this.logDay = false, this.logText = ''});
  bool get isEmpty => facts.isEmpty && actions.isEmpty && !logDay;
}

const _relationWords = {
  'mother': ['ماما', 'امي', 'والدتي', 'mom', 'mum', 'mother'],
  'father': ['بابا', 'ابويا', 'والدي', 'ابي', 'dad', 'father'],
  'grandmother': ['تيته', 'ستي', 'جدتي', 'grandma', 'grandmother'],
  'grandfather': ['جدو', 'جدي', 'سيدي', 'grandpa', 'grandfather'],
  'sister': ['اختي', 'sister'],
  'brother': ['اخويا', 'اخي', 'brother'],
  'maternalAunt': ['خالتي', 'خالتو', 'aunt'],
  'paternalAunt': ['عمتي', 'عمتو', 'aunt'],
  'maternalUncle': ['خالي', 'خالو', 'uncle'],
  'paternalUncle': ['عمي', 'عمو', 'uncle'],
  'child': ['ابني', 'بنتي', 'son', 'daughter'],
  'cousin': ['cousin'],
};

const _prayerWords = {
  'fajr': ['الفجر', 'fajr'],
  'dhuhr': ['الضهر', 'الظهر', 'dhuhr'],
  'asr': ['العصر', 'asr'],
  'maghrib': ['المغرب', 'maghrib'],
  'isha': ['العشا', 'isha'],
};

/// The user's own data, and the tools that search it.
class CoachToolbox {
  final List<DailyEntry> history;
  final UserRole role;
  final DateTime now;
  final AppLocalizations l10n;
  final ExpensesDoc expenses;
  final RelativesDoc relatives;
  final HeartDoc heart;
  final List<Plan> plans;
  final List<LibItem> library;

  const CoachToolbox({
    required this.history,
    required this.role,
    required this.now,
    required this.l10n,
    this.expenses = const ExpensesDoc(),
    this.relatives = const RelativesDoc(),
    this.heart = const HeartDoc(),
    this.plans = const [],
    this.library = const [],
  });

  DateTime get _today => DateUtils.dateOnly(now);
  String _t(String k, [Map<String, Object> a = const {}]) => a.isEmpty ? l10n.get(k) : l10n.fmt(k, a);

  String _date(DateTime d) => westernDigits(DateFormat('EEEE d MMMM', l10n.locale.languageCode).format(d));

  String _name(DayRange r) {
    final [key, ...rest] = r.key.split(':');
    return switch (key) {
      'ctDay' => _date(r.from),
      'ctMonth' => westernDigits(DateFormat('MMMM y', l10n.locale.languageCode).format(r.from)),
      _ => _t(key, {if (rest.isNotEmpty) 'n': rest.first}),
    };
  }

  String _ago(String day) {
    final d = DateTime.tryParse(day);
    if (d == null) return day;
    final n = (_today.difference(DateUtils.dateOnly(d)).inHours / 24).round();
    final when = n <= 0 ? _t('ctToday') : (n == 1 ? _t('ctYesterday') : _t('ctDaysAgo', {'n': n}));
    return n <= 1 ? when : '$when (${_date(d)})';
  }

  /// What a plain, single request needs, read without the model (on a phone it
  /// takes many seconds to choose). Null when unsure: then the model decides.
  List<ToolCall>? obvious(String question) {
    final t = foldText(question);
    final words = _words(question);
    if (words.length > 12) return null;
    if (['المفروض', 'لازم', 'ينفع', 'should', 'ازاي'].any(t.contains)) return null; // advice, not their numbers
    bool has(List<String> w) => w.any(t.contains);
    final how = words.contains('كام') || has(['قد ايه', 'اد ايه', 'how many', 'how much']);
    final when = has(['امتي', 'اخر مره', 'last time']);
    final compare = _asksCompare(question);
    final spend = has(['صرفت', 'مصاريف', 'دفعت', 'اشتريت', 'كلفت', 'كلفني', 'spent', 'spend']);
    final remind = has(['فكرني', 'ذكرني', 'نبهني', 'remind me']);
    final add = const ['ضيف', 'ضيفلي', 'حطلي', 'add'].contains(words.firstOrNull) || t.startsWith(RegExp(r'(?:زود|حط|سجل)(?:لي)?\s+(?:في|علي|ع)\s+(?:المهام|مهامي)\s'));
    final met = has(['كلمت', 'زرت']) && _who(question).isNotEmpty;
    final area = _areaIn(t);
    if ([remind, add, spend, met].where((x) => x).length > 1) return null;
    // "… و صرفت", "… وفكرني": more than one request
    if (RegExp(r'\sو\s?(?:فكر|ذكر|نبه|ضيف|حط|صرف|دفع|صل|شرب|قري|كلم|زر|اتمر|كام|افتح|سجل)').hasMatch(t)) return null;
    if (remind) {
      final text = _task(question.replaceAll(RegExp(r'[؟?.]'), ''));
      return timeInText(question, now) != null && _keywords(text).isNotEmpty ? [ToolCall('remind', text: text)] : null;
    }
    if (add) {
      final text = _task(question);
      return _keywords(text).isEmpty || has(['خطه', 'ميزاني', 'اهم مهمه', 'main task']) ? null : [ToolCall('add_todo', text: text)];
    }
    if (spend && (how || compare || has(['مصاريف']))) {
      final what = [
        for (final w in _keywords(question))
          if (!_timeWords.contains(w) && !w.startsWith('مصاريف') && !w.startsWith('مصروف') && !w.startsWith('كلفت') && !w.startsWith(RegExp(r'\d')) && !_months.values.any((m) => m.contains(w))) w,
      ];
      if (what.isEmpty) return [const ToolCall('look_spending')];
      final known = expenseCategories.any((c) => _keywords(_t(c.labelKey)).any(what.contains)) || expenses.items.any((e) => _holds(e.note, what));
      return known ? [ToolCall('look_spending', text: what.join(' '))] : null;
    }
    if (t.startsWith(RegExp(r'(?:انا\s+)?(?:خلصت|شطبت|finished|i finished)\s')) && !question.contains(RegExp('[؟?]')) && openTodo(question) != null) {
      return [ToolCall('finish_todo', text: question.trim())];
    }
    final about = RegExp(r'(?:كتبت|كتبته|كتبتها)\s+(?:\S+\s+)?عن\s+(.+)$').firstMatch(question.replaceAll(RegExp('[؟?.]'), '').trim());
    if (about != null && !has(['النت', 'جوجل']) && _keywords(about.group(1)!).isNotEmpty) return [ToolCall('look_notes', text: about.group(1)!)];
    if (t.startsWith(RegExp(r'لخص(?:لي)?\s+(?:ال)?(?:اسبوع|شهر|يوم)'))) return [const ToolCall('look_days')];
    if (met && (when || how)) return [const ToolCall('look_family')];
    if (area != null && area != 'tasks' && !spend && !met && (how || when || compare)) return [ToolCall('look_days', area: area)];
    return null;
  }

  /// A message whose every part is plain, answered without the model: one
  /// request, or several joined with "و" ("صرفت كام الشهر ده وفكرني…").
  ToolResult? plain(String question) {
    final whole = obvious(question);
    if (whole != null) return run(whole, question);
    final parts = [
      for (final x in question.split(_nextRequest))
        if (x.trim().isNotEmpty) x.trim().replaceFirst(RegExp(r'^و\s?(?=\S{3})'), ''),
    ];
    if (parts.length < 2 || parts.length > 4) return null;
    final facts = <String>{}, logs = <String>[];
    final actions = <CoachAction>[];
    for (final x in parts) {
      final calls = obvious(x);
      if (calls != null) {
        final r = run(calls, x);
        facts.addAll(r.facts);
        actions.addAll(r.actions);
      } else if (!x.contains(RegExp('[؟?]')) && DayLog.fromWords(x).hasFacts) {
        logs.add(x);
      } else {
        return null; // one unclear part: leave the whole message to the model
      }
    }
    if (logs.length == parts.length) return null; // all of it is the day's log
    return ToolResult(facts: facts.toList(), actions: actions, logDay: logs.isNotEmpty, logText: logs.join('، '));
  }

  static final _nextRequest = RegExp(
      r'\s+(?=و\s?(?:فكر|ذكر|نبه|ضيف|صرف|دفع|صل[يّ]|شرب|قري|كلم|زر|[إا]تمر|افتح|كام|آخر مر|اخر مر))');

  /// "وامبارح؟", "طب والقرآن؟", "وبابا؟": the whole question, filled in from
  /// the one before it. Null when [q] isn't a follow-up.
  String? followUp(String q, String before) {
    final bare = foldText(q).replaceAll(RegExp('[؟?.!،]'), ' ').trim();
    final said = _words(q);
    if (said.isEmpty || said.length > 6 || !RegExp(r'^(?:طب|طيب|و|and |what about|how about)').hasMatch(bare)) return null;
    if (obvious(q) != null || DayLog.fromWords(q).hasFacts) return null;
    final last = obvious(before);
    if (last == null || last.length != 1) return null;
    final text = bare.replaceFirst(RegExp(r'^(?:طب|طيب)\s+'), '').replaceFirst(RegExp(r'^(?:و\s?|and (?:what about )?|what about |how about )'), '').trim();
    if (text.isEmpty) return null;
    final newTime = rangeInText(text, now) != null, oldTime = _timePhrase(before);
    final tool = last.single.tool;
    final what = _keywords(text).where((w) => !_timeWords.contains(w)).toList();
    if (newTime && (tool == 'look_days' || tool == 'look_spending')) {
      final area = _areaIn(text);
      if (area == null) return '${foldText(before).replaceAll(_time, ' ').replaceAll(RegExp(r'\s+'), ' ').trim()} $text';
      return tool == 'look_days' ? 'كام $text' : null;
    }
    if (tool == 'look_days' && _areaIn(text) != null) {
      return _asksLastTime(before) ? 'آخر مرة $text امتى' : 'كام $text $oldTime'.trim();
    }
    if (tool == 'look_family' && _who(text).isNotEmpty) return 'كلمت $text امتى';
    if (tool == 'look_spending' && what.isNotEmpty) {
      final asked = 'صرفت كام على ${what.join(' ')} $oldTime'.trim();
      return obvious(asked) == null ? null : asked;
    }
    return null;
  }

  static final _time = RegExp('(?:في\\s+)?(?:اول امبارح|امبارح|النهارده|انهارده|(?:اخر|last|past)\\s+(?:\\d+\\s*)?\\S+|(?:ال)?(?:اسبوع|شهر)(?:\\s+(?:ده|اللي فات|الي فات|الماضي|اللي قبله))?|السنه(?: دي)?|(?:this|last)\\s+\\S+|yesterday|today)');
  static String _timePhrase(String q) => _asksLastTime(q) ? '' : _time.firstMatch(foldText(q))?[0] ?? '';

  /// Runs what was chosen for [question].
  ToolResult run(List<ToolCall> calls, String question) {
    final facts = <String>[];
    final actions = <CoachAction>[];
    for (final c in calls) {
      if (c.tool == 'log_day') return ToolResult(facts: facts, actions: actions, logDay: true);
      switch (c.tool) {
        case 'look_days':
          facts.addAll(_days(c, question));
        case 'look_spending':
          facts.addAll(_spending(c, question));
        case 'look_notes':
          facts.addAll(_notes(c, question));
        case 'look_family':
          facts.addAll(_family(c, question));
        case 'look_plans':
          facts.addAll(_plans());
        case 'look_library':
          facts.addAll(_library());
        default:
          final (action, problem) = _act(c, question);
          if (action != null && !actions.any((a) => a.type == action.type && a.value == action.value)) actions.add(action);
          if (problem != null) facts.add(problem);
      }
    }
    return ToolResult(facts: {...facts}.toList(), actions: actions);
  }

  // The words the model picked, but only those the user really said.
  List<String> _asked(ToolCall c, String question) {
    final said = _keywords(question).toSet();
    return _keywords(c.text).where(said.contains).toList();
  }

  // ------------------------------------------------ days

  List<(DateTime, DailyEntry)> _pages(DayRange r) {
    final byDay = <String, DailyEntry>{};
    for (final e in history) {
      byDay.putIfAbsent(e.id.split('_').first, () => e);
    }
    final out = <(DateTime, DailyEntry)>[];
    byDay.forEach((k, e) {
      final d = DateTime.tryParse(k);
      if (d != null && r.holds(DateUtils.dateOnly(d))) out.add((DateUtils.dateOnly(d), e));
    });
    out.sort((a, b) => b.$1.compareTo(a.$1));
    return out;
  }

  DayRange get _everything => DayRange(DateTime(2000), _today, 'ctAll');

  List<String> _days(ToolCall c, String question) {
    final t = foldText(question);
    final prayer = _prayerWords.entries.where((e) => e.value.any(t.contains)).map((e) => e.key).firstOrNull;
    final area = c.area == 'all' && prayer != null ? 'prayer' : c.area;
    final named = rangeInText(question, now) ?? _rangeNamed(c.period, now);
    if (_asksLastTime(question) && area != 'all' && area != 'mood') {
      final last = _pages(named ?? _everything).where((p) => _did(area, p.$2, prayer)).firstOrNull;
      final what = _t(prayer != null && area == 'prayer' ? prayer : 'ctArea_$area');
      return [last == null ? _t('ctNeverDone', {'w': what}) : _t('ctLastDone', {'w': what, 'd': _ago(dayKey(last.$1))})];
    }
    final r = named ?? (area == 'all' ? DayRange(_today, _today, 'ctToday') : DayRange(_plus(_today, -6), _today, 'ctLastDays:7'));
    final all = area == 'all' ? toolAreas.skip(1) : [area];
    List<String> of(DayRange r) {
      final pages = _pages(r);
      final lines = [for (final a in all) ..._area(a, r, pages, prayer, brief: area == 'all')];
      if (lines.isEmpty) return [_t('ctNoPages', {'r': _name(r)})];
      return [r.length > 1 ? _t('ctOnDays', {'r': _name(r), 'n': pages.length}) : _name(r), ...lines];
    }

    return [...of(r), if (_asksCompare(question)) ...of(_before(r))];
  }

  bool _did(String area, DailyEntry e, String? prayer) => switch (area) {
        'prayer' => prayer != null ? e.prayerStatus[prayer]?.fard == true : fardPrayers.any((k) => e.prayerStatus[k]?.fard == true),
        'quran' => e.quranRead || e.quranPages > 0,
        'azkar' => e.azkar.values.any((v) => v),
        'water' => e.waterIntake > 0,
        'exercise' => e.fitnessDuration > 0,
        'tasks' => e.mainTaskCompleted || e.roleSpecificTasks.entries.any((t) => t.value && isCustomTodoKey(t.key)),
        _ => false,
      };

  List<String> _area(String area, DayRange r, List<(DateTime, DailyEntry)> pages, String? prayer, {required bool brief}) {
    if (area == 'mood') {
      final count = <String, int>{};
      for (var d = r.to; !d.isBefore(r.from) && r.length <= 731; d = _plus(d, -1)) {
        for (final m in heart.moodsOn(dayKey(d)).values) {
          count[m] = (count[m] ?? 0) + 1;
        }
      }
      final top = count.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      if (top.isEmpty) return const [];
      return [_t('ctMood', {'m': top.map((e) => '${e.key}×${e.value}').join('  ')})];
    }
    if (pages.isEmpty) return const [];
    final e = [for (final p in pages) p.$2];
    int sum(int Function(DailyEntry) f) => e.fold(0, (a, x) => a + f(x));
    final days = e.where((x) => _did(area, x, prayer)).length;
    switch (area) {
      case 'prayer' when prayer != null:
        return [_t('ctOnePrayer', {'p': _t(prayer), 'n': days, 'of': e.length, 't': e.where((x) => x.prayerStatus[prayer]?.fard == true && x.prayerStatus[prayer]!.onTime).length})];
      case 'prayer':
        final done = sum((x) => fardPrayers.where((k) => x.prayerStatus[k]?.fard == true).length);
        final missed = r.length == 1 && done < 5 ? [for (final k in fardPrayers) if (e.first.prayerStatus[k]?.fard != true) _t(k)] : const <String>[];
        return [
          _t('ctPrayers', {'n': done, 'of': e.length * 5}),
          if (missed.isNotEmpty && done > 0) _t('ctNotMarked', {'l': missed.join(_t('ctComma'))}),
        ];
      case 'quran':
        final pagesRead = sum((x) => x.quranPages);
        return brief && days == 0 ? const [] : [r.length == 1 ? _t('ctQuranDay', {'n': pagesRead}) : _t('ctQuran', {'n': pagesRead, 'd': days})];
      case 'azkar':
        final am = sum((x) => x.azkar['morning'] == true ? 1 : 0), pm = sum((x) => x.azkar['evening'] == true ? 1 : 0);
        return brief && days == 0 ? const [] : [_t('ctAzkar', {'a': am, 'b': pm})];
      case 'water':
        final cups = sum((x) => x.waterIntake);
        final avg = (cups / e.length).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
        return brief && days == 0 ? const [] : [r.length == 1 ? _t('ctWaterDay', {'n': cups}) : _t('ctWater', {'n': cups, 'a': avg})];
      case 'exercise':
        final min = sum((x) => x.fitnessDuration);
        return brief && days == 0 ? const [] : [r.length == 1 ? _t('ctExerciseDay', {'n': min}) : _t('ctExercise', {'n': min, 'd': days})];
      case 'tasks':
        final done = <String>{}, left = <String>{};
        for (final x in e) {
          if (x.mainTask.trim().isNotEmpty) (x.mainTaskCompleted ? done : left).add(x.mainTask.trim());
          x.roleSpecificTasks.forEach((k, v) {
            if (isCustomTodoKey(k)) (v ? done : left).add(k);
          });
        }
        left.removeAll(done); // an unfinished task carries over to the next day
        String list(Set<String> s) => s.take(5).join(_t('ctComma')) + (s.length > 5 ? '…' : '');
        return [
          if (done.isNotEmpty) _t('ctTasksDone', {'n': done.length, 'l': list(done)}),
          if (left.isNotEmpty) _t('ctTasksLeft', {'n': left.length, 'l': list(left)}),
          if (done.isEmpty && left.isEmpty && !brief) _t('ctNoTasks'),
        ];
    }
    return const [];
  }

  // ------------------------------------------------ spending

  List<String> _spending(ToolCall c, String question) {
    final asked = _asked(c, question);
    // "الأكل", "المواصلات": the name of a category rather than a word in a note
    final category = asked.isEmpty
        ? null
        : expenseCategories.where((x) => x.id != 'other' && _keywords(_t(x.labelKey)).any((w) => asked.contains(w))).map((x) => x.id).firstOrNull;
    final what = category != null ? _t('cat_$category') : asked.isEmpty ? '' : c.text;
    bool match(Expense e) => asked.isEmpty || e.category == category || _holds(e.note, asked);
    final named = rangeInText(question, now) ?? _rangeNamed(c.period, now);
    if (_asksLastTime(question) && !_words(question).contains('كام')) {
      final last = expenses.items.where(match).fold<Expense?>(null, (a, e) => a == null || e.day.compareTo(a.day) >= 0 ? e : a);
      if (last == null) return [_t('ctNoSpending', {'w': what, 'r': _t('ctAll')})];
      return [_t('ctLastSpent', {'d': _ago(last.day), 'n': money(last.amount), 'c': expenses.currency, 'w': last.note.isEmpty ? _t('cat_${last.category}') : last.note})];
    }
    final r = named ?? DayRange(DateTime(now.year, now.month), _today, 'ctThisMonth');
    List<String> of(DayRange r) {
      final from = dayKey(r.from), to = dayKey(r.to);
      final items = expenses.items.where((e) => e.day.compareTo(from) >= 0 && e.day.compareTo(to) <= 0 && match(e)).toList();
      if (items.isEmpty) return [_t(what.isEmpty ? 'ctNoSpendingAll' : 'ctNoSpending', {'w': what, 'r': _name(r)})];
      final total = items.fold<double>(0, (a, e) => a + e.amount);
      final by = <String, double>{};
      for (final e in items) {
        by[e.category] = (by[e.category] ?? 0) + e.amount;
      }
      final top = by.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
      return [
        _t(what.isEmpty ? 'ctSpentAll' : 'ctSpent', {'r': _name(r), 'n': money(total), 'c': expenses.currency, 'w': what, 'k': items.length}),
        if (what.isEmpty && top.length > 1) _t('ctSpentMost', {'l': top.take(3).map((e) => '${_t('cat_${e.key}')} ${money(e.value)}').join(_t('ctComma'))}),
      ];
    }

    final lines = [...of(r), if (_asksCompare(question)) ...of(_before(r))];
    final budget = expenses.monthlyBudget;
    if (r.key == 'ctThisMonth' && what.isEmpty && budget > 0) {
      final left = budget - expenses.monthTotal(now);
      lines.add(_t(left >= 0 ? 'ctBudgetLeft' : 'ctBudgetOver', {'n': money(left.abs()), 'b': money(budget), 'c': expenses.currency}));
    }
    return lines;
  }

  // ------------------------------------------------ words

  List<String> _notes(ToolCall c, String question) {
    var words = _asked(c, question);
    final r = rangeInText(question, now) ?? _rangeNamed(c.period, now);
    if (words.isEmpty && r == null) words = _keywords(question);
    if (r != null) {
      // the time words are not what to look for
      words = words.where((w) => rangeInText(w, now) == null && !const ['فات', 'ده', 'week', 'month', 'last', 'this'].contains(w)).toList();
    }
    final found = <(String, String)>[];
    final seen = <String>{};
    void look(String day, String icon, String text) {
      final s = text.trim();
      if (s.isEmpty || !_holds(s, words) || (r != null && (day.compareTo(dayKey(r.from)) < 0 || day.compareTo(dayKey(r.to)) > 0))) return;
      if (seen.add('$icon$s')) found.add((day, '$icon ${_around(s, words)}'));
    }

    for (final (d, e) in _pages(_everything)) {
      final day = dayKey(d);
      for (final line in e.reflection.split('\n')) {
        look(day, '✎', line);
      }
      if (words.isEmpty) continue; // no word: only what was written that day
      look(day, '🎯', e.mainTask);
      e.roleSpecificTasks.forEach((k, v) {
        if (isCustomTodoKey(k)) look(day, v ? '✓' : '☐', k);
      });
      look(day, '📚', e.knowledgeTask);
    }
    if (words.isNotEmpty) {
      for (final e in expenses.items) {
        if (e.note.isNotEmpty) look(e.day, '💸', '${e.note} (${money(e.amount)} ${expenses.currency})');
      }
      for (final p in plans) {
        for (final s in [p.title, for (final x in p.steps) x.text]) {
          look(dayKey(p.createdAt), '🗺️', s);
        }
      }
      for (final b in library) {
        look(dayKey(b.createdAt), '📖', b.title);
      }
    }
    final w = words.isEmpty ? '' : (c.text.isEmpty || _asked(c, question).isEmpty ? words.join(' ') : c.text);
    if (found.isEmpty) return [w.isEmpty ? _t('ctNoNotes') : _t('ctNotFound', {'w': w})];
    found.sort((a, b) => b.$1.compareTo(a.$1));
    return [
      _t('ctFound', {'n': found.length}),
      for (final f in found.take(5)) '${_date(DateTime.parse(f.$1))}: ${f.$2}',
      if (found.length > 5) _t('ctMore', {'n': found.length - 5}),
    ];
  }

  /// A long note, cut around the word that was looked for.
  String _around(String s, List<String> words, {int max = 110}) {
    if (s.length <= max) return s;
    final f = foldText(s);
    final at = words.isEmpty ? 0 : f.indexOf(words.first);
    final from = (at - 40).clamp(0, s.length - max);
    return '${from > 0 ? '…' : ''}${s.substring(from, from + max).trim()}…';
  }

  // ------------------------------------------------ family, plans, library

  List<Relative> _who(String text) {
    final said = _words(text);
    if (said.isEmpty) return const [];
    final words = {...said, for (final w in said) if (w.startsWith('ل') || w.startsWith('ب') || w.startsWith('و')) w.substring(1)};
    final byName = relatives.people.where((p) => _keywords(p.name).any(words.contains)).toList();
    if (byName.isNotEmpty) return byName;
    return relatives.people.where((p) => (_relationWords[p.relation] ?? const []).any(words.contains)).toList();
  }

  List<String> _family(ToolCall c, String question) {
    final who = _who(question);
    if (who.isEmpty && relatives.people.isEmpty) return [_t('ctNoRelatives')];
    if (who.isEmpty && _asked(c, question).isNotEmpty && c.text.isNotEmpty && !_generalFamily(question)) {
      return [_t('ctNoRelative', {'w': c.text})];
    }
    // the longest without a call or visit first
    final byContact = relatives.living..sort((a, b) => (relatives.lastContact(a.id) ?? '').compareTo(relatives.lastContact(b.id) ?? ''));
    final list = who.isNotEmpty ? who.take(3).toList() : byContact.take(5).toList();
    return [
      for (final p in list)
        if (p.passedAway)
          _t('ctPassed', {'w': p.name})
        else if (relatives.lastContact(p.id) case final day?)
          _t('ctLastContact', {'w': p.name, 'd': _ago(day), 'e': tieWayEmoji[TieWay.values.asNameMap()[relatives.done[day]?[p.id]]] ?? ''})
        else
          _t('ctNoContact', {'w': p.name}),
    ];
  }

  bool _generalFamily(String q) => ['اهل', 'عيل', 'قراي', 'رحم', 'مين', 'family', 'relative', 'who'].any(foldText(q).contains);

  List<String> _plans() {
    if (plans.isEmpty) return [_t('plNone')];
    return [
      for (final p in plans.take(4))
        p.next == null ? _t('ctPlanDone', {'t': p.title}) : _t('ctPlan', {'t': p.title, 'n': p.doneCount, 'of': p.total, 's': p.next!.text}),
    ];
  }

  List<String> _library() {
    if (library.isEmpty) return [_t('ctNoLibrary')];
    final open = library.where((b) => !b.finished).toList();
    return [
      for (final b in open.take(5)) _t('ctBook', {'t': b.title, 'n': b.done, 'of': b.total, 'u': _t(b.type.unitKey)}),
      if (library.length > open.length) _t('ctBooksDone', {'n': library.length - open.length}),
    ];
  }

  // ------------------------------------------------ things to do

  /// The button for a call, or why there isn't one.
  (CoachAction?, String?) _act(ToolCall c, String question) {
    CoachAction button(String type, String key, String value, [Map<String, Object> more = const {}]) =>
        CoachAction(type, _t(key, {'t': value, ...more}), value);
    final t = foldText(question);
    final tomorrow = t.contains('بكره') || t.contains('بكرا') || t.contains('tomorrow');
    final text = _task(c.text);
    switch (c.tool) {
      case 'add_todo':
        if (text.isEmpty) return (null, _t('ctWhatTask'));
        return (tomorrow ? button('add_todo_tomorrow', 'ctAddTomorrow', text) : button('add_todo', 'ctAddToday', text), null);
      case 'set_main_task':
        if (text.isEmpty) return (null, _t('ctWhatTask'));
        return (button('set_main_task', 'ctMainTask', text), null);
      case 'finish_todo':
        final best = openTodo(text);
        return best == null ? (null, _t('ctNoSuchTask', {'t': text})) : (button('finish_todo', 'ctFinish', best), null);
      case 'remind':
        final at = timeInText(question, now);
        if (at == null) {
          // no time: the app's own daily reminders, or a plain to-do
          final kind = _reminderKind(t);
          if (kind != null) return (CoachAction('enable_reminder', _t('ctDaily', {'w': _t('ctArea_$kind')}), kind == 'prayer' ? 'prayers' : kind), null);
          return text.isEmpty ? (null, _t('ctWhen')) : (button('add_todo', 'ctAddToday', text), _t('ctWhen'));
        }
        final what = text.isEmpty ? _t('ctReminder') : text;
        final day = DateUtils.isSameDay(at, now) ? _t('ctToday') : (DateUtils.isSameDay(at, _plus(_today, 1)) ? _t('ctTomorrow') : _date(at));
        final hour = westernDigits(DateFormat.jm(l10n.locale.languageCode).format(at));
        return (CoachAction('remind_at', _t('ctRemindAt', {'t': what, 'd': day, 'h': hour}), '${at.toIso8601String()}|$what'), null);
      case 'reached_relative':
        final who = _who(question).where((p) => !p.passedAway).toList();
        if (who.isEmpty) return (null, _t('ctNoRelative', {'w': c.text}));
        final way = ['زرت', 'زورت', 'رحت', 'visit'].any(t.contains)
            ? TieWay.visit
            : ['رساله', 'بعت', 'واتس', 'message', 'text'].any(t.contains)
                ? TieWay.message
                : TieWay.call;
        final yesterday = rangeInText(question, now)?.key == 'ctYesterday';
        final day = dayKey(yesterday ? _plus(_today, -1) : _today);
        return (CoachAction('reached_relative', _t('ctReached', {'w': who.first.name, 'e': tieWayEmoji[way]!}), '$day|${who.first.id}|${way.name}'), null);
      case 'set_budget':
        final n = double.tryParse(RegExp(r'\d[\d,]*(?:\.\d+)?').firstMatch(normalizeDigits(question))?.group(0)?.replaceAll(',', '') ?? '');
        if (n == null || n <= 0) return (null, _t('ctWhatBudget'));
        return (CoachAction('set_budget', _t('ctBudget', {'n': money(n), 'c': expenses.currency}), '$n'), null);
      case 'make_plan':
        return (CoachAction('make_plan', _t('plMake'), question), null);
      case 'open':
        final id = ['مصاريف', 'فلوس', 'مصروف', 'money', 'spending'].any(t.contains) ? 'money' : _openIds[c.area];
        return id == null ? (null, null) : (CoachAction('open_section', _t('ctOpen', {'w': _t(id == 'money' ? 'ctArea_money' : 'ctArea_${c.area}')}), id), null);
      case 'web_search':
        final q = c.text.isEmpty ? question : c.text;
        return (CoachAction('web_search', _t('ctWebFor', {'t': q}), q), null);
    }
    return (null, null);
  }

  String? _reminderKind(String t) {
    final area = _areaIn(t);
    return const ['prayer', 'water', 'azkar', 'exercise'].contains(area) ? area : null;
  }

  /// Today's unfinished task that shares the most words with [text].
  String? openTodo(String text) {
    final page = _pages(DayRange(_today, _today, '')).firstOrNull?.$2;
    final open = [
      if (page != null && page.mainTask.trim().isNotEmpty && !page.mainTaskCompleted) page.mainTask,
      ...?page?.roleSpecificTasks.entries.where((x) => !x.value && isCustomTodoKey(x.key)).map((x) => x.key),
    ];
    final words = _keywords(text).toSet();
    int score(String s) => _keywords(s).where(words.contains).length;
    return open.where((s) => score(s) > 0).fold<String?>(null, (a, s) => a == null || score(s) > score(a) ? s : a);
  }

  /// A short task, without the "remind me to" and the time around it.
  String _task(String s) {
    var x = s.trim();
    x = x.replaceFirst(RegExp(r'^(?:فكرني|ذكرني|نبهني|ضيف(?:لي)?|حط(?:لي)?|زود(?:لي)?|سجل(?:لي)?|remind me(?: to)?|add)\s+(?:(?:في|على|ع)\s+(?:المهام|مهامي)\s+)?(?:مهمة\s+|إني\s+|اني\s+)?', caseSensitive: false), '');
    x = x.replaceAll(RegExp(r'\s*(?:^|\s)(?:النهارده|النهاردة|بكره|بكرة|بكرا|tomorrow|today)(?=\s|$)', caseSensitive: false), '');
    x = x.replaceAll(RegExp(r'\s*(?:بعد|كمان|in)\s+(?:\S+\s+)?(?:دقيقة|دقيقه|دقايق|دقائق|ساعة|ساعه|ساعتين|ساعات|minutes?|hours?)(?=\s|$)', caseSensitive: false), '').trim();
    x = x.replaceAll(RegExp(r'\s*(?:الساعة|الساعه|\bat(?=\s+\d))\s+\S+(?:\s+و\s?(?:نص|ربع|تلت))?', caseSensitive: false), '').trim();
    x = x.replaceFirst(RegExp(r'^to\s+', caseSensitive: false), '');
    return x.length > 60 ? x.substring(0, 60).trim() : x;
  }
}

// ---------------------------------------------------------------- checks

final _number = RegExp(r'\d+(?:[.,]\d+)*');

/// Drops the sentences holding a number the app didn't give.
String keepTrueNumbers(String comment, Iterable<String> sources) {
  Set<String> numbers(String s) => {for (final m in _number.allMatches(normalizeDigits(s))) m[0]!.replaceAll(',', '')};
  final known = numbers(sources.join(' '));
  final sentences = comment.split(RegExp(r'(?<=[.!؟?])\s+|\n+'));
  return sentences.where((s) => s.trim().isNotEmpty && numbers(s).every(known.contains)).join(' ').trim();
}
