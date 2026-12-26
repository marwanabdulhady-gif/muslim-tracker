import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/library.dart';
import 'package:muslim_leader/data/docs/plans.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/coach_agent.dart';
import 'package:muslim_leader/logic/coach_tools.dart';
import 'package:muslim_leader/logic/dialect_profile.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/services/ai_coach.dart';
import 'package:muslim_leader/services/coach_api.dart';
import 'package:muslim_leader/services/local_coach.dart';
import 'package:muslim_leader/services/web_search.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ai/ai_widgets.dart';
import 'package:muslim_leader/widgets/ai/coach_api_widgets.dart';
import 'package:muslim_leader/widgets/journal/ink_text.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

final _now = DateTime(2026, 12, 22, 14);
const _key = 'sk-test-SECRET';

CoachToolbox _box({String lang = 'ar', DateTime? now}) => CoachToolbox(
      role: UserRole.adultMale,
      now: now ?? _now,
      l10n: AppLocalizations(Locale(lang)),
      history: [
        DailyEntry.createDefault('2026-12-22_adultMale_u').copyWith(
            prayerStatus: {'fajr': PrayerDetails(fard: true, onTime: true)}, roleSpecificTasks: {'أكلم السباك': false}, reflection: 'سر خاص بيا'),
        DailyEntry.createDefault('2026-12-20_adultMale_u').copyWith(quranPages: 7, waterIntake: 5),
      ],
      expenses: const ExpensesDoc(currency: 'SAR', items: [
        Expense(id: 'x1', day: '2026-12-20', amount: 20, category: 'food', note: 'قهوة'),
        Expense(id: 'x2', day: '2026-12-21', amount: 50, category: 'transport', note: 'بنزين'),
      ]),
      relatives: const RelativesDoc(people: [Relative(id: 'm', name: 'سعاد', relation: 'mother')]),
      plans: [
        Plan(id: 'p', kind: PlanKind.project, title: 'لعبة', createdAt: DateTime(2026, 12, 1), stages: const [
          PlanStage(id: 'g', title: 'بداية', steps: [PlanStep(id: '2', text: 'ارسم اللوحة')]),
        ]),
      ],
      library: [LibItem(id: 'b', type: LibType.book, title: 'كتاب', total: 300, createdAt: DateTime(2026, 12, 1), log: const {'2026-12-22': 5})],
    );

/// Answers each request with the next of [replies]; keeps what was sent.
class _Server {
  final List<Object> replies; // a body, or a status code
  final sent = <http.Request>[];
  _Server(this.replies);
  Map<String, dynamic> body(int i) => jsonDecode(sent[i].body) as Map<String, dynamic>;
  late final api = CoachApi(() => MockClient((r) async {
        sent.add(r);
        final next = replies.removeAt(0);
        return next is int
            ? http.Response('{"error":{"message":"no $_key"}}', next)
            : http.Response.bytes(utf8.encode(jsonEncode(next)), 200);
      }));
}

Map<String, Object> _oa(String? text, [Map<String, Object> calls = const {}]) => {
      'choices': [
        {
          'finish_reason': calls.isEmpty ? 'stop' : 'tool_calls',
          'message': {
            'role': 'assistant',
            'content': text,
            if (calls.isNotEmpty)
              'tool_calls': [
                for (final (i, c) in calls.entries.indexed)
                  {
                    'id': 'c$i',
                    'type': 'function',
                    'extra_content': {'google': {'thought_signature': 'sig$i'}},
                    'function': {'name': c.key, 'arguments': c.value is String ? c.value : jsonEncode(c.value)},
                  },
              ],
          },
        },
      ],
    };

const _gemini = ApiSetup(kind: ApiKind.gemini, key: _key, model: 'gemini-flash-latest');
const _claude = ApiSetup(kind: ApiKind.claude, key: _key, model: 'claude-opus-5-6');

Future<AgentReply> _ask(_Server s, ApiSetup setup, CoachDesk desk) => runCoachAgent(
    api: s.api, setup: setup, desk: desk, system: agentPrompt(desk), chat: [{'role': 'user', 'content': 'السؤال'}]);

Future<Map<String, dynamic>> _run(CoachDesk d, String tool, Map<String, dynamic> args) async =>
    jsonDecode((await d.run(ApiCall('1', tool, args))).result) as Map<String, dynamic>;

class _Secrets implements SecretStore {
  final saved = <String, String>{};
  bool broken = false;
  @override
  Future<String?> read(String name) async => broken ? throw Exception('unreadable') : saved[name];
  @override
  Future<void> write(String name, String? value) async => value == null ? saved.remove(name) : saved[name] = value;
}

class _NoWeb extends WebSearch {
  final asked = <String>[];
  @override
  Future<List<WebPage>> find(String words) async {
    asked.add(words);
    return const [];
  }
}

class _NoLocal extends LocalCoachNotifier {
  int opened = 0;
  _NoLocal() {
    state = const LocalCoachState(LocalStage.absent);
  }
  @override
  Future<void> open() async => opened++;
  @override
  Future<void> release() async {}
}

class _NoCloud implements AiCoachClient {
  @override
  Future<bool> hasAccess() async => false;
  @override
  Future<Map<String, dynamic>> call(String action, Map<String, dynamic> body) => throw StateError('nothing may go there');
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
  });

  group('the steps', () {
    test("OpenAI's format: reads, reads again, prepares, answers", () async {
      final s = _Server([
        _oa('', {'read_spending': {'from': '2026-12-01', 'to': '2026-12-22'}}),
        _oa(null, {'edit_expense': {'id': 'x1', 'amount': 25}, 'add_tasks': {'tasks': ['أشتري بن'], 'day': '2026-12-24'}}),
        _oa('**جهّزتلك** الاتنين:\n- القهوة'),
      ]);
      final r = await _ask(s, _gemini, CoachDesk(_box()));
      expect(r.text, startsWith('جهّزتلك الاتنين:\n• القهوة'));
      expect(r.actions.map((a) => a.type), ['edit_expense', 'add_todo_on']);
      expect(jsonDecode(r.actions.first.value)['amount'], 25);
      expect(r.actions.last.value, '2026-12-24|أشتري بن');
      expect(s.sent.first.url.toString(), 'https://generativelanguage.googleapis.com/v1beta/openai/chat/completions');
      expect(s.sent.first.headers['Authorization'], 'Bearer $_key');
      final last = s.body(2)['messages'] as List;
      // the model's own message goes back unchanged, signature included
      expect(last[2]['tool_calls'][0]['extra_content']['google']['thought_signature'], 'sig0');
      expect(jsonDecode(last[3]['content'])['total'], 70);
      expect([last[5]['tool_call_id'], last[6]['tool_call_id']], ['c0', 'c1']);
    });

    test("Claude's format: thinking goes back unchanged, results in one message", () async {
      final thought = {'type': 'thinking', 'thinking': '', 'signature': 'abc'};
      final s = _Server([
        {
          'stop_reason': 'tool_use',
          'content': [
            thought,
            {'type': 'tool_use', 'id': 't1', 'name': 'read_plans', 'input': {}},
            {'type': 'tool_use', 'id': 't2', 'name': 'plan_step_today', 'input': {'step_id': 'p/nope'}},
          ],
        },
        {'stop_reason': 'end_turn', 'content': [{'type': 'text', 'text': 'تمام'}]},
      ]);
      final r = await _ask(s, _claude, CoachDesk(_box()));
      expect(r.text, 'تمام');
      expect(r.actions, isEmpty);
      expect(s.sent.first.headers['x-api-key'], _key);
      expect(s.sent.first.headers['anthropic-version'], '2026-10-21');
      final m = s.body(1)['messages'] as List;
      expect(m[1]['content'][0], thought);
      expect(m, hasLength(3));
      expect((m[2]['content'] as List).map((x) => x['tool_use_id']), ['t1', 't2']);
      expect(m[2]['content'][0].containsKey('is_error'), isFalse);
      expect(m[2]['content'][1]['is_error'], isTrue);
      expect((s.body(0)['tools'] as List).first.keys, containsAll(['name', 'description', 'input_schema']));
    });

    test('a call that was cut short never runs, and a refusal is said', () async {
      final cut = _Server([
        {'stop_reason': 'max_tokens', 'content': [{'type': 'text', 'text': 'نص'}, {'type': 'tool_use', 'id': 't', 'name': 'set_budget', 'input': {'amount': 5}}]},
      ]);
      expect((await _ask(cut, _claude, CoachDesk(_box()))).actions, isEmpty);
      final no = _Server([{'stop_reason': 'refusal', 'content': []}]);
      expect(_ask(no, _claude, CoachDesk(_box())), throwsA(isA<ApiProblem>().having((e) => e.code, 'code', 'refusal')));
    });

    test('bad arguments and unknown tools are explained to the model', () async {
      final s = _Server([_oa('', {'add_tasks': '{"tasks": [', 'drop_everything': {}}), _oa('معلش')]);
      final r = await _ask(s, _gemini, CoachDesk(_box()));
      expect(r.actions, isEmpty);
      final m = s.body(1)['messages'] as List;
      expect(m[3]['content'], contains('not valid JSON'));
      expect(m[4]['content'], contains('no such tool'));
    });

    test('stops after its steps, and keeps what is ready when the line drops', () async {
      final loop = _Server([for (var i = 0; i < 20; i++) _oa('', {'read_plans': {}})]);
      await _ask(loop, _gemini, CoachDesk(_box()));
      expect(loop.sent, hasLength(8));
      final drop = _Server([_oa('', {'set_budget': {'amount': 900}}), 400]);
      expect((await _ask(drop, _gemini, CoachDesk(_box()))).actions.single.type, 'set_budget');
    });

    test('"done" without a tool: the model is told, and the user is never misled', () async {
      final fixed = _Server([_oa('تم تسجيل المصروف وضفتلك المهمة'), _oa('', {'set_budget': {'amount': 900}}), _oa('الميزانية جاهزة')]);
      final r = await _ask(fixed, _gemini, CoachDesk(_box()));
      expect(r.actions, hasLength(1));
      expect(r.text, contains('دوس على')); // it still waits for a tap
      expect((fixed.body(1)['messages'] as List).last['content'], contains('No tool was called'));
      final stubborn = _Server([_oa('ضفتلك المهمة'), _oa('ضفتلك المهمة')]);
      expect((await _ask(stubborn, _gemini, CoachDesk(_box()))).text, contains('لسه مفيش حاجة اتجهّزت'));
      // asked plainly and still nothing: the app's own rules prepare it
      final rules = _Server([_oa('تمام'), _oa('تمام')]);
      final saved = await runCoachAgent(
          api: rules.api, setup: _gemini, desk: CoachDesk(_box()), system: '', chat: [{'role': 'user', 'content': 'صليت الضهر وشربت كوبايتين مية'}]);
      expect(saved.log!.water, 2);
      for (final claim in ['تمام، أنا سجلت لك الصلاة', '• حطيت تذكير بكرة', "I've added it"]) {
        expect(claimsChange(claim), isTrue, reason: claim);
      }
      expect(wantsChange('نسيت أقولك: صرفت 25 ريال قهوة امبارح، وفكرني بكره'), isTrue);
      expect(wantsChange('صرفت كام على القهوة؟'), isFalse);
      expect(wantsChange('أنا مخنوق ومش قادر أعمل حاجة'), isFalse);
      for (final fine in ['سجلت 11 صلاة من 15', 'إنت ضفت المهمة دي امبارح', 'صرفت 50 ريال', 'You logged 3 glasses']) {
        expect(claimsChange(fine), isFalse, reason: fine);
      }
    });

    test('what went wrong is told apart, and the key is in no message', () async {
      for (final (status, code) in [(401, 'bad_key'), (402, 'no_money'), (404, 'no_model'), (429, 'limit'), (400, 'server')]) {
        await expectLater(_ask(_Server([status]), _gemini, CoachDesk(_box())),
            throwsA(isA<ApiProblem>().having((e) => e.code, 'code', code).having((e) => '$e', 'text', isNot(contains(_key)))));
      }
      expect('$_gemini', isNot(contains(_key)));
    });

    test("it answers in the user's own dialect, and the city's only when that isn't clear", () {
      final jeddah = agentPrompt(CoachDesk(_box()), dialect: DialectProfile.fromCity(cities.firstWhere((c) => c.id == 'jeddah')));
      expect(jeddah, allOf(contains('the same spoken Arabic dialect the user writes in'), contains('حجازية')));
      expect(agentPrompt(CoachDesk(_box())), contains('Egyptian Arabic'));
    });

    test("Google's answer to a wrong key, as it really comes", () async {
      final google = CoachApi(() => MockClient((_) async =>
          http.Response('[{"error": {"code": 400, "message": "Please pass a valid API key", "status": "INVALID_ARGUMENT"}}]', 400)));
      await expectLater(google.models(_gemini), throwsA(isA<ApiProblem>().having((e) => e.code, 'code', 'bad_key')));
    });

    test('newer OpenAI models get the setting that lets them use tools', () async {
      for (final (model, has) in [('gpt-6.2-sol', true), ('gpt-5-mini', false)]) {
        final s = _Server([_oa('ok')]);
        await _ask(s, ApiSetup(kind: ApiKind.openai, key: _key, model: model), CoachDesk(_box()));
        expect(s.body(0).containsKey('reasoning_effort'), has);
      }
    });
  });

  test('models: only those for chat, the best fit first', () async {
    final s = _Server([
      {'data': [for (final id in ['models/gemini-2.5-flash', 'models/gemini-3.8-flash', 'models/gemini-3.5-flash-lite', 'models/gemini-embedding-1', 'models/gemini-3-pro-image', 'models/gemini-4-argon']) {'id': id}]},
    ]);
    final m = await s.api.models(_gemini);
    expect(m.map((x) => x.id), ['gemini-2.5-flash', 'gemini-3.8-flash', 'gemini-3.5-flash-lite', 'gemini-4-argon']);
    expect(CoachApi.bestFor(ApiKind.gemini, m), ['gemini-3.8-flash', 'gemini-2.5-flash', 'gemini-3.5-flash-lite']);
    expect(CoachApi.bestFor(ApiKind.claude, const [ApiModel('claude-haiku-5-5'), ApiModel('claude-opus-4-8'), ApiModel('claude-opus-5-6')]).first, 'claude-opus-5-6');
    expect(CoachApi.bestFor(ApiKind.openai, const [ApiModel('gpt-6-luna'), ApiModel('gpt-6.3-astra'), ApiModel('gpt-6.2-sol')]).first, 'gpt-6.2-sol');
  });

  test('a key and an address are cleaned; plain http is refused', () {
    expect(cleanKey(' sk-a\nb\u200F '), 'sk-ab');
    expect(cleanAddress('api.example.com/v1/chat/completions/'), 'https://api.example.com/v1');
    expect(cleanAddress('http://api.example.com/v1'), isNull);
    expect(cleanAddress('https://u:p@example.com'), isNull);
  });

  group('the tools', () {
    test('without permission, reflections and relatives are out of reach', () async {
      final d = CoachDesk(_box());
      expect(d.tools.map((t) => t.name), isNot(anyOf(contains('read_family'), contains('reached_relative'))));
      final all = [
        await _run(d, 'read_days', {'from': '2026-12-01', 'to': '2026-12-31'}),
        await _run(d, 'search_journal', {'words': 'سر'}),
        await _run(d, 'read_family', {}),
        await _run(d, 'read_plans', {}),
      ];
      expect('$all${agentPrompt(d)}', isNot(anyOf(contains('سر خاص'), contains('سعاد'))));
      final open = CoachDesk(_box(), personal: true);
      expect('${await _run(open, 'search_journal', {'words': 'سر'})}', contains('سر خاص'));
      expect('${await _run(open, 'read_family', {})}', contains('سعاد'));
    });

    test('days come with their sums, long stretches by month', () async {
      final r = await _run(CoachDesk(_box()), 'read_days', {'from': '2026-12-01', 'to': '2027-01-05'});
      expect(r['to'], '2026-12-22'); // nothing after today
      expect(r['totals']['prayers_marked'], '1 of 10');
      expect(r['totals']['quran_pages'], 7);
      expect(r['days'], hasLength(2));
      expect((await _run(CoachDesk(_box()), 'read_days', {'from': '2026-02-31', 'to': '2026-12-22'}))['error'], contains('real day'));
    });

    test('names never go to the web', () async {
      final web = _NoWeb();
      final d = CoachDesk(_box(), web: web, userName: 'مروان');
      expect((await _run(d, 'look_up', {'words': 'علاج سعاد'}))['error'], isNotNull);
      expect((await _run(d, 'look_up', {'words': 'مروان'}))['error'], isNotNull);
      expect(web.asked, isEmpty);
      await _run(d, 'look_up', {'words': 'ابن الهيثم'});
      expect(web.asked, ['ابن الهيثم']);
    });

    test('changes are prepared, checked and never doubled', () async {
      final d = CoachDesk(_box(), personal: true);
      Future<bool> bad(String t, Map<String, dynamic> a) async => (await _run(d, t, a)).containsKey('error');
      expect(await bad('remind', {'at': '2026-12-22T10:00', 'text': 'حاجة'}), isTrue); // passed
      expect(await bad('add_tasks', {'tasks': ['حاجة'], 'day': '2026-12-21'}), isTrue);
      expect(await bad('add_expense', {'day': '2026-12-25', 'amount': 5, 'category': 'food', 'note': ''}), isTrue);
      expect(await bad('add_expense', {'day': '2026-12-20', 'amount': -5, 'category': 'food', 'note': ''}), isTrue);
      expect(await bad('delete_expense', {'id': 'nope'}), isTrue);
      expect(await bad('edit_expense', {'id': 'x1', 'amount': 20}), isTrue); // the same
      expect(d.actions, isEmpty);

      await _run(d, 'remind', {'at': '2026-12-23T17:00:00+03:00', 'text': 'أدفع النت'});
      await _run(d, 'remind', {'at': '2026-12-23T17:00', 'text': 'أدفع النت'});
      expect(d.actions.single.value, '2026-12-23T17:00:00.000|أدفع النت');
      await _run(d, 'finish_task', {'task': 'السباك'});
      expect(d.actions.last.value, 'أكلم السباك');
      await _run(d, 'library_progress', {'id': 'b', 'units': 10});
      expect(d.actions.last.value, 'b|2026-12-22|15'); // on top of today's 5
      await _run(d, 'reached_relative', {'id': 'm', 'way': 'call', 'day': '2026-12-21'});
      expect(d.actions.last.value, '2026-12-21|m|call');
      await _run(d, 'create_plan', {
        'kind': 'goal',
        'title': 'أحفظ جزء عم',
        'due': '2027-01-22',
        'stages': [{'title': 'أول أسبوع', 'steps': ['سورة النبأ', 'سورة النازعات']}, {'title': 'فاضية', 'steps': []}],
      });
      final plan = Plan.fromJson(jsonDecode(d.actions.last.value) as Map);
      expect(plan.stages.single.steps.map((x) => x.id).toSet(), hasLength(2));
      expect(plan.stages.single.due, isNotNull);
      final log = await _run(d, 'log_today', {'things': ['صليت الضهر', 'شربت 3 كوبايات مية', 'أنا كويس']});
      expect(log['waiting_for_review'], hasLength(2));
      expect(log['not_understood'], ['أنا كويس']);
      expect(d.log!.water, 3);
    });
  });

  test('the chat history: only what was said to the key, and nothing private once that is off', () {
    final chat = [
      {'role': 'user', 'content': 'كلام على الموبايل', 'local': true},
      {'role': 'user', 'content': 'أ', 'api': 'basic'},
      {'role': 'assistant', 'content': 'ب', 'api': 'basic'},
      {'role': 'user', 'content': 'خاص', 'api': 'personal'},
      {'role': 'assistant', 'content': 'رد خاص', 'api': 'personal'},
      {'role': 'user', 'content': 'ج', 'api': 'basic'},
    ];
    expect(agentHistory(chat, personal: false).map((m) => m['content']), ['أ', 'ب', 'ج']);
    expect(agentHistory(chat, personal: true).map((m) => m['content']), ['أ', 'ب', 'خاص', 'رد خاص', 'ج']);
  });

  group('on the page', () {
    late _Secrets secrets;
    late _NoLocal local;
    setUp(() => secrets = _Secrets());

    Future<ProviderContainer> open(WidgetTester t, _Server server, Widget page, {UserRole role = UserRole.adultMale}) async {
      t.view.physicalSize = const Size(1080, 2600);
      t.view.devicePixelRatio = 2.5;
      addTearDown(t.view.reset);
      await t.pumpWidget(ProviderScope(
        overrides: [
          aiClientProvider.overrideWithValue(_NoCloud()),
          localCoachProvider.overrideWith((ref) => local = _NoLocal()),
          coachApiProvider.overrideWithValue(server.api),
          secretStoreProvider.overrideWithValue(secrets),
          webSearchProvider.overrideWithValue(_NoWeb()),
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(role)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          home: Scaffold(body: page),
        ),
      ));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
    }

    Finder ink(String s) => find.byWidgetPredicate((w) => w is InkText && w.data == s);
    Future<void> say(WidgetTester t, String text) async {
      await t.enterText(find.byType(TextField), text);
      await t.testTextInput.receiveAction(TextInputAction.send);
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(seconds: 1));
      }
    }

    Future<void> close(WidgetTester t) async {
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 12));
    }

    testWidgets('a key is tried, then kept only in the secure store', (t) async {
      final server = _Server([
        {'data': [{'id': 'models/gemini-3.8-flash'}, {'id': 'models/gemini-3.5-flash-lite'}]},
        429, // the first model has no free allowance
        _oa('ok'),
      ]);
      final c = await open(t, server, const CoachApiSheet());
      await t.enterText(find.byType(TextField), ' $_key\n');
      await t.ensureVisible(ink('Agree, try it and save'));
      await t.pump(const Duration(seconds: 1));
      await t.tap(ink('Agree, try it and save'));
      for (var i = 0; i < 4; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(c.read(apiSetupProvider)!.model, 'gemini-3.5-flash-lite');
      expect(c.read(apiSetupProvider)!.personal, isFalse);
      expect(secrets.saved.values.single, contains(_key));
      for (final box in ['settings', userDocsBox]) {
        expect('${Hive.box(box).toMap()}', isNot(contains(_key)));
      }
      expect(find.textContaining('It works'), findsWidgets);
      await t.tap(ink('Remove the key'));
      await t.pump(const Duration(seconds: 1));
      expect(secrets.saved, isEmpty);
      expect(c.read(apiSetupProvider), isNull);
      await close(t);
    });

    testWidgets('a refused key is not saved', (t) async {
      final c = await open(t, _Server([401]), const CoachApiSheet());
      await t.enterText(find.byType(TextField), _key);
      await t.ensureVisible(ink('Agree, try it and save'));
      await t.pump(const Duration(seconds: 1));
      await t.tap(ink('Agree, try it and save'));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(ink('The key was refused. Copy it again in full, or make a new one.'), findsOneWidget);
      expect(c.read(apiSetupProvider), isNull);
      await close(t);
    });

    testWidgets('the coach answers through the key, and changes wait for a tap', (t) async {
      final today = dayKey(DateTime.now());
      secrets.saved['coach_api_guest'] = jsonEncode(_gemini.toJson());
      final server = _Server([
        _oa('', {
          'add_expense': {'day': today, 'amount': 30, 'category': 'food', 'note': 'lunch'},
          'set_budget': {'amount': 900},
          'log_today': {'things': ['شربت 3 كوبايات مية']},
        }),
        _oa('Ready for you.'),
        401,
      ]);
      final c = await open(t, server, const CoachScreen());
      c.read(aiDocProvider.notifier).clearChat();
      expect(local.opened, 0); // the phone's model stays asleep
      await say(t, 'I had lunch for 30, set my budget to 900');
      expect(find.byWidgetPredicate((w) => w is InkText && w.data.startsWith('Ready for you.')), findsOneWidget);
      expect(c.read(expensesProvider).items, isEmpty);
      expect(find.text('Save'), findsNothing); // sanity: labels are drawn
      await t.ensureVisible(ink('✓ Do them all'));
      await t.pump(const Duration(seconds: 1));
      await t.tap(ink('✓ Do them all'));
      await t.pump(const Duration(seconds: 1));
      await t.pump(const Duration(seconds: 1));
      expect(c.read(expensesProvider).items.single.amount, 30);
      expect(c.read(expensesProvider).monthlyBudget, 900);
      expect(ink('✓ Do them all'), findsNothing);
      expect(c.read(aiDocProvider).chat.last['done'], [0, 1]); // can't be added twice
      expect(c.read(dailyEntryProvider).waterIntake, 0); // still under review
      await t.pump(const Duration(seconds: 5));

      // the key stops working: the phone still does what it can
      await say(t, 'remind me tomorrow at 7 to call dad');
      expect(find.byWidgetPredicate((w) => w is InkText && w.data.contains('⏰') && w.data.contains('call dad')), findsOneWidget);
      expect(local.opened, 1);
      expect(t.takeException(), isNull);
      c.read(aiDocProvider.notifier).clearChat();
      await close(t);
    });

    testWidgets("nothing from a child's page goes out", (t) async {
      secrets.saved['coach_api_guest'] = jsonEncode(_gemini.toJson());
      final server = _Server([]);
      final c = await open(t, server, const CoachScreen(), role: UserRole.child);
      expect(c.read(activeApiProvider), isNull);
      await say(t, 'How do I sleep earlier?');
      expect(server.sent, isEmpty);
      c.read(aiDocProvider.notifier).clearChat();
      await close(t);
    });

    test('an unreadable key counts as no key', () async {
      final n = ApiSetupNotifier(_Secrets()..broken = true, 'u');
      await n.ready;
      expect(n.state, isNull);
    });
  });
}
