import '../l10n/app_localizations.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import '../data/docs/expenses.dart';
import 'bank_sms.dart' show guessCategory;
import 'day_score.dart';

/// What the user said they did, pulled out of a sentence like
/// "صليت العصر ودفعت 10 ريال في البنزين وغسلت سناني ومركزتش في الصلاة".
/// The model fills it as JSON locked to [dayLogSchema]; the user confirms
/// before anything is written.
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

  bool get isEmpty =>
      prayers.isEmpty &&
      quranPages == 0 &&
      water == 0 &&
      exerciseMinutes == 0 &&
      azkar.isEmpty &&
      done.isEmpty &&
      todo.isEmpty &&
      spent.isEmpty &&
      note.isEmpty;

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

  /// The lines shown to the user before saving.
  List<String> describe(AppLocalizations l10n) {
    String amt(num a) => a == a.roundToDouble() ? '${a.round()}' : '$a';
    return [
      for (final p in prayers)
        l10n.fmt(p.focused ? (p.onTime ? 'logPrayer' : 'logPrayerLate') : 'logPrayerUnfocused', {'p': l10n.get(p.prayer)}),
      if (quranPages > 0) l10n.fmt('logQuran', {'n': quranPages}),
      if (water > 0) l10n.fmt('logWater', {'n': water}),
      if (exerciseMinutes > 0) l10n.fmt('logExercise', {'n': exerciseMinutes, 'a': exercise.isEmpty ? '' : ' ($exercise)'}),
      for (final a in azkar) l10n.get('${a}Azkar'),
      for (final d in done) '✓ $d',
      for (final t in todo) l10n.fmt('logTodo', {'t': t}),
      for (final s in spent) l10n.fmt('logSpent', {'n': amt(s.amount), 'w': s.what}),
      if (note.isNotEmpty) '✎ $note',
    ];
  }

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
        for (final s in spent) l10n.fmt('logSpent', {'n': s.amount == s.amount.roundToDouble() ? '${s.amount.round()}' : '${s.amount}', 'w': s.what}),
      if (note.isNotEmpty) note,
    ];
    if (lines.isNotEmpty) {
      final r = e.reflection.trim();
      n.updateReflection([if (r.isNotEmpty) r, ...lines].join('\n'));
    }
  }
}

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
