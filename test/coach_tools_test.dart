import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/heart.dart';
import 'package:muslim_leader/data/docs/library.dart';
import 'package:muslim_leader/data/docs/plans.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/coach_tools.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/services/web_search.dart';

import 'helpers/test_helper.dart';

final _now = DateTime(2026, 12, 22, 14); // a Tuesday; the week starts on Saturday 19

DailyEntry _page(String day, {int fard = 0, int water = 0, int quran = 0, int sport = 0, String note = '', String main = '', bool mainDone = false, Map<String, bool> todos = const {}}) {
  const order = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];
  final e = DailyEntry.createDefault('${day}_adultMale_u', mainTask: main);
  return e.copyWith(
    prayerStatus: {for (var i = 0; i < 5; i++) order[i]: PrayerDetails(fard: i < fard, onTime: i == 0 && fard > 0)},
    waterIntake: water,
    quranPages: quran,
    quranRead: quran > 0,
    fitnessDuration: sport,
    reflection: note,
    mainTaskCompleted: mainDone,
    roleSpecificTasks: {...e.roleSpecificTasks, ...todos},
  );
}

Expense _spent(String day, double n, String category, [String note = '']) => Expense(id: '$day$n', day: day, amount: n, category: category, note: note);

CoachToolbox _box([String lang = 'ar']) => CoachToolbox(
      role: UserRole.adultMale,
      now: _now,
      l10n: AppLocalizations(Locale(lang)),
      history: [
        _page('2026-12-22', fard: 2, water: 3, main: 'أجهز العرض', todos: {'تصحيح الكراسات': false, 'أكلم السباك': false}),
        _page('2026-12-21', fard: 5, water: 6, quran: 4, note: 'المدرسة كانت زحمة\nبس اليوم عدّى'),
        _page('2026-12-20', fard: 4, water: 5, sport: 30),
        _page('2026-12-13', fard: 1, quran: 2),
        _page('2026-11-10', fard: 3, sport: 20, note: 'أول يوم في المدرسة الجديدة'),
      ],
      expenses: ExpensesDoc(currency: 'SAR', monthlyBudget: 1000, items: [
        _spent('2026-12-20', 50, 'transport', 'بنزين'),
        _spent('2026-12-05', 1200.5, 'home', 'إيجار'),
        _spent('2026-11-18', 70, 'transport', 'بنزين'),
        _spent('2026-11-25', 20, 'transport', 'أوبر'),
        _spent('2026-11-29', 35, 'food', 'غدا'),
      ]),
      relatives: const RelativesDoc(people: [
        Relative(id: 'm', name: 'ماما', relation: 'mother'),
        Relative(id: 's', name: 'منى', relation: 'sister'),
        Relative(id: 'g', name: 'جدو حسن', relation: 'grandfather', passedAway: true),
      ], done: {
        '2026-12-19': {'m': 'call'},
      }),
      heart: const HeartDoc(moods: {
        '2026-12-21': {'morning': '🙂', 'night': '🙂'},
      }),
      plans: [
        Plan(id: 'p', kind: PlanKind.project, title: 'لعبة الكسور', createdAt: DateTime(2026, 12, 1), stages: const [
          PlanStage(id: 'g', title: 'بداية', steps: [PlanStep(id: '1', text: 'اختار الدرس', done: true), PlanStep(id: '2', text: 'ارسم اللوحة')]),
        ]),
      ],
      library: [LibItem(id: 'b', type: LibType.book, title: 'العادات الذرية', total: 300, createdAt: DateTime(2026, 12, 1), log: const {'2026-12-02': 40})],
    );

/// Runs what the model said, as the app does.
ToolResult _run(String q, List<ToolCall> model, [String lang = 'ar']) => _box(lang).run(settleCalls(model, q), q);
String _facts(String q, ToolCall c, [String lang = 'ar']) => _run(q, [c], lang).facts.join('\n');

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting();
    await openTestBoxes();
  });
  tearDownAll(Hive.close);

  group('reading the model', () {
    test('drops unknown tools, repeats and nonsense', () {
      expect(toolCallsFrom(null), isEmpty);
      expect(toolCallsFrom({'calls': 'x'}), isEmpty);
      final c = toolCallsFrom({
        'calls': [
          {'tool': 'delete_everything', 'text': 'x'},
          {'tool': 'chat'},
          {'tool': 'add_todo', 'area': 'moon', 'period': 7, 'text': ' "أشتري  لبن." '},
          {'tool': 'add_todo', 'text': 'أشتري لبن'},
        ],
      });
      expect(c.map((x) => '$x'), ['add_todo(all, none, "أشتري لبن")']);
    });

    test('a question is never taken for something the user did', () {
      String settled(String q, String tool) => settleCalls([ToolCall(tool)], q).map((c) => '${c.tool}/${c.area}').join();
      expect(settled('صليت الفجر كام مرة الأسبوع اللي فات؟', 'log_day'), 'look_days/prayer');
      expect(settled('آخر مرة كلمت ماما امتى؟', 'reached_relative'), 'look_family/all');
      expect(settled('كلمت بابا امبارح', 'look_family'), 'reached_relative/all');
      expect(settled('صليت العصر وشربت مية', 'log_day'), startsWith('log_day'));
      expect(settled('صرفت 40 ريال على الغدا', 'look_spending'), startsWith('log_day'));
    });

    test('nothing is offered that was not asked for', () {
      for (final tool in ['remind', 'make_plan', 'open', 'set_budget', 'finish_todo', 'reached_relative']) {
        expect(settleCalls([ToolCall(tool, text: 'كلمة')], 'قولي كلمة تشجعني بكره'), isEmpty, reason: tool);
      }
    });

    test('an example repeated from the instructions is ignored', () {
      String settled(String q, List<ToolCall> c) => settleCalls(c, q).join(' ');
      const spend = ToolCall('look_spending', text: 'القهوة'), aunt = ToolCall('look_family', text: 'خالتي');
      expect(settled('يعني إيه Action Mapping؟', const [spend, aunt]), 'web_search(all, none, "Action Mapping")');
      expect(settled('إزاي أنظم وقتي الأسبوع ده؟', const [ToolCall('look_plans')]), '');
      expect(settled('ابحث على النت عن فوائد الشوفان', const [ToolCall('look_days'), ToolCall('web_search', text: 'فوائد الشوفان')]), 'web_search(all, none, "فوائد الشوفان")');
    });

    test('plain talk skips the tools', () {
      expect(maySuitTool('أنا زهقان'), isFalse);
      expect(maySuitTool('شكرا يا مرشد'), isFalse);
      expect(maySuitTool('ضيفلي مهمة'), isTrue);
      expect(maySuitTool('صرفت كام'), isTrue);
    });
  });

  group('time', () {
    test('past days', () {
      String r(String q) {
        final x = rangeInText(q, _now);
        String d(DateTime d) => '${d.month}/${d.day}';
        return x == null ? '-' : '${d(x.from)}-${d(x.to)}';
      }

      expect(r('امبارح'), '12/21-12/21');
      expect(r('أول امبارح'), '12/20-12/20');
      expect(r('الأسبوع ده'), '12/19-12/22');
      expect(r('الأسبوع اللي فات'), '12/12-12/18');
      expect(r('الشهر اللي فات'), '11/1-11/30');
      expect(r('آخر ٣ أيام'), '12/20-12/22');
      expect(r('آخر 2 شهور'), '10/24-12/22');
      expect(r('في نوفمبر'), '11/1-11/30');
      expect(r('شهر 1'), '1/1-1/31');
      expect(r('يوم الجمعة'), '12/18-12/18');
      expect(r('last week'), '12/12-12/18');
      expect(r('عامل إيه'), '-');
      expect(rangeInText('آخر 30 يوم', _now)!.length, 30);
    });

    test('when to remind', () {
      String at(String q) {
        final x = timeInText(q, _now);
        return x == null ? '-' : '${x.day} ${x.hour}:${x.minute.toString().padLeft(2, '0')}';
      }

      expect(at('فكرني الساعة 5'), '22 17:00');
      expect(at('فكرني الساعة 2'), '23 14:00');
      expect(at('فكرني الساعة 6 ونص الصبح'), '23 6:30');
      expect(at('فكرني بكره الساعة خمسة'), '23 17:00');
      expect(at('فكرني بكره الساعة 9'), '23 9:00');
      expect(at('فكرني بعد نص ساعة'), '22 14:30');
      expect(at('فكرني بعد ساعتين'), '22 16:00');
      expect(at('فكرني كمان 10 دقايق'), '22 14:10');
      expect(at('فكرني بالليل'), '22 20:00');
      expect(at('remind me tomorrow at 7:15 pm'), '23 19:15');
      expect(at('فكرني أكلم المدير'), '-');
    });
  });

  group('searching the journal', () {
    test('spending: by word, by category, by month, and compared', () {
      expect(_facts('صرفت كام على البنزين الشهر اللي فات؟', const ToolCall('look_spending', text: 'البنزين')), '💸 البنزين، الشهر اللي فات: 70 SAR (عدد المصاريف: 1)');
      expect(_facts('صرفت كام على المواصلات الشهر اللي فات؟', const ToolCall('look_spending', text: 'المواصلات')), contains('90 SAR'));
      final all = _facts('مصاريفي كام؟', const ToolCall('look_spending'));
      expect(all, contains('1,250.5 SAR'));
      expect(all, contains('بيت 1,200.5'));
      expect(all, contains('عدّيت ميزانية الشهر (1,000) بـ 250.5 SAR'));
      final both = _facts('قارن مصاريف الشهر ده بالشهر اللي فات', const ToolCall('look_spending'));
      expect(both, contains('SAR'));
      expect(_facts('امتى آخر مرة جبت بنزين؟', const ToolCall('look_spending', text: 'بنزين')), contains('من 2 يوم'));
      expect(_facts('صرفت كام على القطط؟', const ToolCall('look_spending', text: 'القطط')), contains('مفيش'));
    });

    test('a word the model made up does not narrow the search', () {
      expect(_facts('مصاريفي كام الشهر اللي فات؟', const ToolCall('look_spending', text: 'سفر')), contains('125 SAR'));
    });

    test('days: totals, one prayer, last time, comparing, empty days', () {
      final week = _facts('صليت كام فرض الأسبوع ده؟', const ToolCall('look_days'));
      expect(week, contains('11 من 15 فرض'));
      expect(_facts('صليت الفجر كام مرة الأسبوع ده؟', const ToolCall('look_days')), contains('الفجر: 3 من 3 يوم، منهم 3'));
      expect(_facts('آخر مرة اتمرنت امتى؟', const ToolCall('look_family')), contains('من 2 يوم'));
      final both = _facts('قارن صلاتي الأسبوع ده بالأسبوع اللي فات', const ToolCall('log_day'));
      expect(both, contains('نفس الأيام من الأسبوع اللي فات'));
      expect(both, contains('1 من 5 فرض'));
      expect(_facts('عملت إيه في أكتوبر؟', const ToolCall('look_days')), contains('مفيش حاجة متسجلة'));
      final day = _facts('عملت إيه امبارح؟', const ToolCall('log_day'));
      expect(day, allOf(contains('5 من 5'), contains('صفحات القرآن: 4'), contains('🙂×2')));
      expect(_facts('How many prayers this week?', const ToolCall('look_days'), 'en'), contains('11 of 15'));
    });

    test('notes: any spelling, newest first, within the time asked', () {
      final r = _run('دورلي على اللي كتبته عن المدرسه', [const ToolCall('look_notes', text: 'المدرسه')]).facts;
      expect(r, hasLength(3));
      expect(r[1], contains('زحمة'));
      expect(r[2], contains('أول يوم'));
      expect(_facts('كتبت إيه عن المدرسة الشهر اللي فات؟', const ToolCall('look_notes', text: 'المدرسة')), isNot(contains('زحمة')));
      expect(_facts('دور على البحر', const ToolCall('look_notes', text: 'البحر')), contains('ما لقيتش'));
      expect(_facts('هات الخواطر اللي كتبتها امبارح', const ToolCall('look_notes', text: 'الخواطر')), contains('زحمة'));
    });

    test('family, plans and library', () {
      expect(_facts('كلمت أمي امتى؟', const ToolCall('look_family')), contains('من 3 يوم'));
      expect(_facts('كلمت أختي امتى؟', const ToolCall('look_family')), contains('منى: لسه مفيش'));
      final all = _facts('مين من أهلي بقالي كتير ما كلمتوش؟', const ToolCall('look_family'));
      expect(all, startsWith('منى'));
      expect(all, isNot(contains('جدو')));
      expect(_facts('كلمت خالي امتى؟', const ToolCall('look_family', text: 'خالي')), contains('مش لاقي'));
      expect(_facts('مشروعي وصل لفين؟', const ToolCall('look_plans')), contains('1 من 2 خطوة. الجاية: ارسم اللوحة'));
      expect(_facts('وصلت لفين في الكتاب؟', const ToolCall('web_search')), contains('40 من 300'));
    });
  });

  test('talk about the day is not a question about it', () {
    expect(settleCalls([const ToolCall('look_days', period: 'today')], 'تعبت من الشغل النهارده'), isEmpty);
    expect(settleCalls([const ToolCall('look_family', text: 'ابني')], 'قلت إيه عن ابني الشهر اللي فات؟').single.tool, 'look_notes');
    expect(settleCalls([const ToolCall('open', text: 'القهوة'), const ToolCall('open', text: 'خالتي')], 'ودّيني لصفحة الكتب'), hasLength(1));
    expect(settleCalls([const ToolCall('look_days', period: 'today')], 'عملت إيه النهارده؟'), isNotEmpty);
  });

  test('plain requests need no model; anything else is left to it', () {
    final box = _box();
    String? got(String q) => box.obvious(q)?.join(' ');
    for (final (q, want) in [
      ('صرفت كام على البنزين الشهر اللي فات؟', 'look_spending(all, none, "بنزين")'),
      ('صرفت كام على المواصلات في نوفمبر؟', 'look_spending(all, none, "مواصلات")'),
      ('المواصلات كلفتني كام آخر 30 يوم؟', 'look_spending(all, none, "مواصلات")'),
      ('هو أنا بصلي العصر كام مرة؟', 'look_days(prayer, none, "")'),
      ('مصاريفي كام الأسبوع ده؟', 'look_spending(all, none, "")'),
      ('صليت الفجر كام مرة الأسبوع اللي فات؟', 'look_days(prayer, none, "")'),
      ('آخر مرة اتمرنت امتى؟', 'look_days(exercise, none, "")'),
      ('آخر مرة كلمت ماما امتى؟', 'look_family(all, none, "")'),
      ('فكرني أكلم المدير الساعة 5', 'remind(all, none, "أكلم المدير")'),
      ('فكرني بعد نص ساعة أطفي الفرن', 'remind(all, none, "أطفي الفرن")'),
      ('remind me tomorrow at 7 to call dad', 'remind(all, none, "call dad")'),
      ('ضيفلي بكره أشتري لبن', 'add_todo(all, none, "أشتري لبن")'),
      ('زود في المهام أكلم الكهربائي', 'add_todo(all, none, "أكلم الكهربائي")'),
      ('لخصلي أسبوعي', 'look_days(all, none, "")'),
      ('حط في مهامي أراجع الإيميلات', 'add_todo(all, none, "أراجع الإيميلات")'),
      ('خلصت تصحيح الكراسات', 'finish_todo(all, none, "خلصت تصحيح الكراسات")'),
      ('كتبت إيه عن المدرسة؟', 'look_notes(all, none, "المدرسة")'),
    ]) {
      expect(got(q), want, reason: q);
    }
    for (final q in [
      'صرفت كام على القطط؟', // no such spending: the model may know better
      'أكتر حاجة صرفت عليها إيه الشهر ده',
      'آخر مرة كلمت ماما امتى وفكرني أكلمها بكره الساعة 6',
      'صرفت كام على الأكل وشربت مية قد إيه؟',
      'صليت العصر ودفعت 10 ريال بنزين',
      'فكرني أكلم المدير',
      'أعمل إيه عشان أصحى للفجر؟',
      'المفروض أشرب كام كوباية مية؟',
      'أنا زهقان',
      'خلصت يومي وأنا مبسوط', // no such task
      'زود الميزانية 200',
    ]) {

      expect(got(q), isNull, reason: q);
    }
  });

  group('things to do are only offered', () {
    test('each becomes a button with the right value', () {
      String act(String q, ToolCall c) => _run(q, [c]).actions.map((a) => '${a.type}=${a.value}').join();
      expect(act('ضيف مهمة أشتري لبن', const ToolCall('add_todo', text: 'أشتري لبن')), 'add_todo=أشتري لبن');
      expect(act('ضيفلي بكره أشتري لبن', const ToolCall('add_todo', text: 'بكره أشتري لبن')), 'add_todo_tomorrow=أشتري لبن');
      expect(act('خلصت تصحيح الكراسات', const ToolCall('finish_todo', text: 'الكراسات')), 'finish_todo=تصحيح الكراسات');
      expect(act('فكرني أكلم المدير الساعة 5', const ToolCall('remind', text: 'أكلم المدير الساعة 5')), 'remind_at=2026-12-22T17:00:00.000|أكلم المدير');
      expect(act('فكرني بالصلاة', const ToolCall('remind')), 'enable_reminder=prayers');
      expect(act('كلمت ماما امبارح', const ToolCall('reached_relative')), 'reached_relative=2026-12-21|m|call');
      expect(act('خلي الميزانية ٣٬٠٠٠'.replaceAll('٬', ','), const ToolCall('set_budget', text: '9')), 'set_budget=3000.0');
      expect(act('افتح المصاريف', const ToolCall('look_spending')), 'open_section=money');
      expect(act('مين هو ابن الهيثم؟', const ToolCall('web_search', text: 'ابن الهيثم')), 'web_search=ابن الهيثم');
    });

    test('says what is missing instead of guessing', () {
      final r = _run('خلصت غسيل العربية', [const ToolCall('finish_todo', text: 'غسيل العربية')]);
      expect(r.actions, isEmpty);
      expect(r.facts.single, contains('مش لاقي'));
      expect(_run('خلي الميزانية أقل', [const ToolCall('set_budget', text: '500')]).actions, isEmpty);
    });

    test('a search and a reminder in one message', () {
      final r = _run('آخر مرة كلمت ماما امتى وفكرني أكلمها بكره الساعة 6',
          [const ToolCall('look_family', text: 'ماما'), const ToolCall('remind', text: 'أكلم ماما')]);
      expect(r.facts.single, contains('من 3 يوم'));
      expect(r.actions.single.value, '2026-12-23T18:00:00.000|أكلم ماما');
    });
  });

  test('every text exists in both languages', () {
    for (final lang in ['ar', 'en']) {
      final l10n = AppLocalizations(Locale(lang));
      for (final a in [...toolAreas.skip(1), 'money']) {
        expect(l10n.get('ctArea_$a'), isNot(startsWith('ct')), reason: '$lang $a');
      }
      for (final f in [
        for (final c in ['look_days', 'look_spending', 'look_notes', 'look_family', 'look_plans', 'look_library'])
          ..._box(lang).run([ToolCall(c)], 'x').facts,
      ]) {
        expect(f, isNot(matches(RegExp(r'\bct[A-Z]|\{\w+\}'))), reason: f);
      }
    }
  });

  test('the comment keeps no number the app did not give', () {
    expect(keepTrueNumbers('عاش عليك! صرفت 90 بس. كمّل كده 3 أيام.', ['المجموع 90 SAR']), 'عاش عليك! صرفت 90 بس.');
    expect(keepTrueNumbers('صرفت ١٬٢٠٠'.replaceAll('٬', ','), ['1,200 SAR']), isNotEmpty);
  });

  test('one-off reminders are kept in order, and past ones go', () async {
    final soon = DateTime.now().add(const Duration(hours: 1)), later = DateTime.now().add(const Duration(days: 1));
    await NotificationService.remindOnce(later, 'later');
    await NotificationService.remindOnce(soon, 'soon | now');
    await NotificationService.remindOnce(soon, 'soon | now');
    expect(NotificationService.onceReminders().map((r) => r.text), ['soon | now', 'later']);
    expect(NotificationService.onceReminders(later), isEmpty);
  });

  group('web', () {
    Map<String, Object?> page(int index, String title, String text) =>
        {'index': index, 'title': title, 'extract': text, 'fullurl': 'https://ar.wikipedia.org/wiki/$index'};

    test('sends only the words, and falls back to the other language', () async {
      final asked = <Uri>[];
      final web = WebSearch(() => MockClient((r) async {
            asked.add(r.url);
            final pages = r.url.host.startsWith('en') ? [page(2, 'B', 'second'), page(1, 'A', 'first ' * 200)] : null;
            return http.Response(jsonEncode({if (pages != null) 'query': {'pages': pages}}), 200);
          }));
      final found = await web.find(' نظرية ');
      expect(asked.map((u) => u.host), ['ar.wikipedia.org', 'en.wikipedia.org']);
      expect(asked.first.queryParameters['gsrsearch'], 'نظرية');
      expect(found.map((p) => p.title), ['A', 'B']);
      expect(found.first.text.length, lessThan(425));
    });

    test('a short "busy" is waited out once', () async {
      var n = 0;
      final web = WebSearch(() => MockClient((_) async => n++ == 0
          ? http.Response('', 429, headers: {'retry-after': '0'})
          : http.Response(jsonEncode({'query': {'pages': [page(1, 'A', 'text')]}}), 200, headers: {'content-type': 'application/json'})));
      expect((await web.find('a')).single.title, 'A');
      expect(n, 2);
    });

    test('a failure is an error, not an empty answer', () {
      expect(WebSearch(() => MockClient((_) async => http.Response('', 429))).find('x'), throwsA(isA<http.ClientException>()));
      expect(WebSearch.readPages({'error': 1}), isEmpty);
    });
  });

  group('without a model', () {
    test('a follow-up takes the rest of the question before it', () {
      final box = _box();
      String? next(String q, String before) => box.followUp(q, before);
      expect(rangeInText(next('وامبارح؟', 'صليت كام النهارده؟')!, _now)!.key, 'ctYesterday');
      expect(box.plain(next('وامبارح؟', 'شربت كام كوباية مية النهارده؟')!)!.facts.join(), contains('6'));
      expect(box.plain(next('والشهر اللي فات؟', 'صرفت كام الشهر ده؟')!)!.facts.join(), contains('125 SAR'));
      expect(box.plain(next('طب والأكل؟', 'صرفت كام على المواصلات الشهر اللي فات؟')!)!.facts.join(), contains('35 SAR'));
      expect(box.plain(next('ومنى؟', 'كلمت ماما امتى؟')!)!.facts.join(), contains('منى'));
      expect(box.plain(next('والقرآن؟', 'صليت كام الأسبوع ده؟')!)!.facts.join(), contains('4'));
    });

    test('what is not a follow-up is left alone', () {
      final box = _box();
      expect(box.followUp('وامبارح؟', 'أنا زهقان'), isNull);
      expect(box.followUp('والله تعبان', 'صرفت كام الشهر ده؟'), isNull);
      expect(box.followUp('وصليت العصر', 'صليت كام النهارده؟'), isNull);
      expect(box.followUp('صرفت كام امبارح؟', 'صليت كام النهارده؟'), isNull);
    });

    test('several plain requests in one message are all answered', () {
      final r = _box().plain('صرفت كام الشهر ده وفكرني أدفع النت بكره الساعة 5 وضيف مهمة أشتري لبن')!;
      expect(r.facts.join(), contains('1,250.5'));
      expect(r.actions.map((a) => a.type), ['remind_at', 'add_todo']);
      final mixed = _box().plain('فكرني أكلم ماما بكره الساعة 6 وصليت الضهر')!;
      expect(mixed.actions.single.type, 'remind_at');
      expect(mixed.logText, contains('صليت الضهر'));
      expect(_box().plain('صليت الضهر وشربت كوبايتين مية'), isNull); // the day's log
    });
  });
}
