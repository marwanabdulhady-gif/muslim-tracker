import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/plans.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/insights.dart';
import 'package:muslim_leader/logic/next_step.dart';
import 'package:muslim_leader/logic/plan_draft.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/plan_screens.dart';
import 'package:muslim_leader/services/local_coach.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/journal/ink_text.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

const _request = PlanRequest(kind: PlanKind.project, idea: 'A maths game for my students', weeks: 4);

/// Answers like a small model: numbering, repeats, and a stage it can't do.
Future<Map<String, dynamic>?> _model({
  required String system,
  required String user,
  required Map<String, dynamic> schema,
  required int maxTokens,
}) async {
  if (schema == planOutlineSchema) {
    return {
      'title': 'Maths game',
      'stages': ['1. Pick the lesson', '- Draw the board', 'Draw the board', 'Try it in class'],
    };
  }
  if (user.endsWith('Pick the lesson')) return {'steps': ['1) Choose one lesson', 'Ask two teachers', 'Choose one lesson']};
  if (user.endsWith('Draw the board')) return {'steps': ['Choose one lesson', 'Sketch it on paper', 7]};
  return null;
}

class _FakeLocal extends LocalCoachNotifier {
  final bool hasModel;
  _FakeLocal(this.hasModel) {
    state = LocalCoachState(hasModel ? LocalStage.ready : LocalStage.absent);
  }
  @override
  Future<void> open() async {}
  @override
  Future<void> release() async {}
  @override
  Future<Map<String, dynamic>?> askJson({
    required String system,
    required String user,
    required Map<String, dynamic> schema,
    required int maxTokens,
    double temp = 0.4,
  }) =>
      _model(system: system, user: user, schema: schema, maxTokens: maxTokens);
}

Plan _plan({DateTime? due, String sentOn = ''}) => Plan(id: 'p', kind: PlanKind.goal, title: 'English', createdAt: DateTime(2026, 12, 1), due: due, stages: [
      PlanStage(id: 'g1', title: 'Start', steps: [
        PlanStep(id: 's1', text: 'Read a page', sentOn: sentOn),
        const PlanStep(id: 's2', text: 'Learn ten words'),
        const PlanStep(id: 's3', text: 'Watch a talk'),
      ]),
      const PlanStage(id: 'g2', title: 'Speak', steps: [PlanStep(id: 's4', text: 'Call a friend')]),
    ]);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
  });
  tearDownAll(Hive.close);

  setUp(() async {
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  group('drafting', () {
    test('cleans what the model writes and fills in stage by stage', () async {
      final drafts = await draftPlan(_request, _model, ar: false).toList();
      expect(drafts, hasLength(4)); // the stages, then the steps of each
      expect(drafts.first.stages.every((s) => s.steps.isEmpty), isTrue);
      final d = drafts.last;
      expect(d.title, 'Maths game');
      expect([for (final s in d.stages) s.title], ['Pick the lesson', 'Draw the board', 'Try it in class']);
      expect([for (final s in d.stages) [for (final x in s.steps) x.text]], [
        ['Choose one lesson', 'Ask two teachers'],
        ['Sketch it on paper'], // the repeat from the first stage is dropped
        <String>[], // the user can add steps here
      ]);
    });

    test('draws nothing when the model fails, and the general plan steps in', () async {
      Future<Map<String, dynamic>?> broken({required String system, required String user, required Map<String, dynamic> schema, required int maxTokens}) async => null;
      expect(await draftPlan(_request, broken, ar: true).toList(), isEmpty);
      for (final lang in ['ar', 'en']) {
        for (final kind in PlanKind.values) {
          final t = templatePlan(PlanRequest(kind: kind, idea: 'x y'), AppLocalizations(Locale(lang)));
          expect(t.stages, hasLength(4));
          final texts = [for (final s in t.stages) ...[s.title, for (final x in s.steps) x.text]];
          expect(texts.where((x) => x.startsWith('plT_')), isEmpty, reason: '$lang ${kind.name}');
        }
      }
    });

    test('lines: Arabic numbering goes, long text is cut at a word', () {
      expect(cleanLine('٢- اكتب   الفكرة\nفي سطر'), 'اكتب الفكرة في سطر');
      expect(cleanLine('3 books to read'), '3 books to read');
      expect(cleanLine('word ' * 40).length, lessThanOrEqualTo(91));
      expect(cleanLine(5), '');
      expect(cleanLine('خطط للدراسة ورتب أولوياتك،'), 'خطط للدراسة ورتب أولوياتك');
    });

    test('spots a plan in a question', () {
      expect(soundsLikePlan('عندي فكرة مشروع عايز أشتغل عليه'), isTrue);
      expect(soundsLikePlan('شربت مية قد إيه؟'), isFalse);
      final l10n = AppLocalizations(const Locale('ar'));
      const picked = CoachAction('open_section', '', 'quran');
      expect(mergeActions(picked, localActionsFor('عندي هدف في القرآن والصلاة', l10n)).first.type, 'make_plan');
    });
  });

  test('dates are shared by steps and end on the deadline', () {
    final s = spreadDates(_plan().stages, DateTime(2026, 12, 1, 18), DateTime(2026, 12, 29));
    expect([for (final g in s) g.due], [DateTime(2026, 12, 22), DateTime(2026, 12, 29)]);
    expect(spreadDates(_plan().stages, DateTime(2026, 12, 1), null).first.due, isNull);
  });

  test('a plan survives saving, and a tick on the to-do list ticks its step', () {
    final n = PlansNotifier()..add(_plan(due: DateTime(2027, 1, 5)));
    n.setDone('p', 's2', true);
    n.markSent('p', 's1', '2026-12-22');
    final again = PlansNotifier(); // as after a restart
    final p = again.byId('p')!;
    expect(p.due, DateTime(2027, 1, 5));
    expect((p.doneCount, p.total, p.next!.id), (1, 4, 's1'));

    final day = DailyEntry.createDefault('2026-12-22_x');
    final listed = day.copyWith(roleSpecificTasks: {'Read a page': false, 'Watch a talk': false});
    final ticked = day.copyWith(roleSpecificTasks: {'Read a page': true, 'Watch a talk': true});
    again.followDay(DailyEntry.createDefault('2026-12-21_x'), ticked); // only another day opening
    expect(again.byId('p')!.doneCount, 1);
    again.followDay(listed, ticked);
    expect(again.byId('p')!.next!.id, 's3'); // s3 was never sent, so it isn't the same task
    again.followDay(ticked, listed);
    expect(again.byId('p')!.next!.id, 's1');
    n.dispose();
    again.dispose();
  });

  test('the next step comes from the plan, unless it is on the list already', () {
    final day = DateTime(2026, 12, 22);
    final schedule = PrayerSchedule.of(cityById(null), day);
    final blank = DailyEntry.createDefault('2026-12-22_adultMale_guest');
    List<String> ids(DailyEntry e, UserRole r) => [
          for (final s in findNextSteps(today: e, role: r, schedule: schedule, now: schedule.dhuhr, plan: _plan())) s.id,
        ];
    expect(ids(blank, UserRole.adultMale), contains('plan_s1'));
    expect(ids(blank, UserRole.child), isNot(contains('plan_s1')));
    expect(ids(blank.copyWith(roleSpecificTasks: {'Read a page': false}), UserRole.adultMale), isNot(contains('plan_s1')));
  });

  for (final lang in ['en', 'ar']) {
    for (final model in [true, false]) {
      testWidgets('$lang: from an idea to today\'s list ${model ? 'with a model' : 'without one'}', (tester) async {
        tester.view.physicalSize = const Size(1080, 5200);
        tester.view.devicePixelRatio = 3;
        addTearDown(tester.view.reset);
        final l10n = AppLocalizations(Locale(lang));
        Hive.box('settings').put('localModel', 'nile4b'); // the hint is for those still on it
        addTearDown(() => Hive.box('settings').delete('localModel'));
        await tester.pumpWidget(ProviderScope(
          overrides: [localCoachProvider.overrideWith((ref) => _FakeLocal(model))],
          child: MaterialApp(
            locale: Locale(lang),
            theme: AppThemes.getTheme(UserRole.adultMale, lang: lang),
            localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
            supportedLocales: [Locale(lang)],
            home: const PlansScreen(),
          ),
        ));
        await tester.pump(const Duration(seconds: 1));
        final c = ProviderScope.containerOf(tester.element(find.byType(PlansScreen)));
        await tester.tap(find.bySemanticsLabel(l10n.get('plNew')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text(l10n.get('plGo')));
        await tester.pump();
        expect(find.text(l10n.get('plSave')), findsNothing); // nothing to plan yet
        await tester.enterText(find.byType(TextField).first, 'A maths game for my students');
        await tester.tap(find.text(l10n.get('plGo')));
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        expect(tester.takeException(), isNull);
        expect(find.text(l10n.get(model ? 'plReview' : 'plTemplate')), findsOneWidget);
        // Nile-Chat is weak at Arabic plans, and the page says which is better
        expect(find.byWidgetPredicate((w) => w is InkText && w.data == '💡 ${l10n.get('plBetter')}'), model && lang == 'ar' ? findsOneWidget : findsNothing);
        expect(c.read(plansProvider), isEmpty); // only a draft so far
        final save = find.text(l10n.get('plSave'));
        await tester.ensureVisible(save);
        await tester.pump();
        await tester.tap(save);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        final plan = c.read(plansProvider).single;
        expect(plan.stages, hasLength(model ? 3 : 4));
        expect(plan.stages.every((g) => g.steps.isNotEmpty), isTrue); // an empty stage became its own step
        expect(plan.stages.last.due, plan.due);
        expect(tester.takeException(), isNull);

        // it waits in its packet; its papers put a step on today's list
        final packet = find.bySemanticsLabel(plan.title);
        await tester.ensureVisible(packet.first);
        await tester.tap(packet.first);
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
        await tester.tap(find.text(l10n.get('plToday')));
        await tester.pump(const Duration(seconds: 1));
        final text = plan.next!.text;
        expect(c.read(dailyEntryProvider).roleSpecificTasks[text], isFalse);
        c.read(dailyEntryProvider.notifier).updateRoleTask(text, true); // ticked on the day's page
        await tester.pump();
        expect(c.read(plansProvider).single.doneCount, 1);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 12));
      });
    }
  }
}
