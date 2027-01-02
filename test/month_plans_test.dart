// ignore_for_file: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/library.dart';
import 'package:muslim_leader/data/docs/month.dart';
import 'package:muslim_leader/data/docs/plans.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/month_page.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/garden_provider.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/periods/month_pots.dart';
import 'package:muslim_leader/widgets/plans/plan_pages.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_backup_test.dart' show FakeRemote;
import 'helpers/test_helper.dart';

Plan _plan(String id, {String held = '', List<String> done = const [], int steps = 3, String side = ''}) => Plan(
      id: id,
      kind: PlanKind.goal,
      title: 'plan $id',
      createdAt: DateTime(2026, 12),
      heldFrom: held,
      side: side,
      stages: [
        PlanStage(id: '${id}g', title: 'all', steps: [for (var i = 0; i < steps; i++) PlanStep(id: '$id$i', text: '$id step $i', done: i < done.length, doneOn: i < done.length ? done[i] : '')]),
      ],
    );

/// A plan just as the version before this one saved it.
Map<String, dynamic> _old(String id, {required int done}) => {
      'id': id,
      'kind': 'project',
      'title': 'plan $id',
      'createdAt': '2026-11-02T10:00:00.000',
      'due': '2027-02-01',
      'stages': [
        {'id': '${id}g', 'title': 'all', 'due': '2027-01-20', 'steps': [for (var i = 0; i < 3; i++) {'id': '$id$i', 'text': '$id step $i', 'done': i < done, if (i == 1) 'sentOn': '2026-12-30'}]},
      ],
    };

void _saved(String key, Map<String, dynamic> data, {String user = 'guest', String at = '2026-12-31T10:00:00.000'}) => Hive.box('user_docs').put('${user}_$key', jsonEncode({'data': data, 'updatedAt': at}));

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
    await Hive.box('settings').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  group('plans', () {
    test('those saved before all come back: one under way waits, a finished one is in the drawer with its tree', () {
      _saved('plans', {'items': [_old('a', done: 1), _old('b', done: 3)]});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final all = c.read(plansProvider);
      expect(all, hasLength(2));
      expect((all[0].waiting, all[0].doneCount, all[0].due, all[0].stages.single.due), (true, 1, DateTime(2027, 2, 1), DateTime(2027, 1, 20)));
      expect(all[0].steps.elementAt(1).sentOn, '2026-12-30');
      expect((all[1].inDrawer, all[1].hasTree, all[1].inHand, all[1].waiting), (true, true, false, false));
      expect(c.read(planTreesProvider).single.$1.id, 'b');
    });

    test('two pots and no more, and resting one makes room with nothing lost', () {
      final n = PlansNotifier()..save([_plan('a', done: ['2026-12-20']), _plan('b'), _plan('c')]);
      addTearDown(n.dispose);
      expect((n.hold('a', '2027-01-01'), n.hold('b', '2027-01-01'), n.hold('c', '2027-01-02')), (true, true, false));
      expect(n.hold('a', '2027-01-09'), isTrue); // it's there already
      expect(n.byId('a')!.heldFrom, '2027-01-01');
      n.rest('a');
      expect((n.byId('a')!.waiting, n.byId('a')!.doneCount, n.hold('c', '2027-01-02')), (true, 1, true));
    });

    test('the last step sends it to the garden and the drawer; undone the same day, it is as it was', () {
      final n = PlansNotifier()..save([_plan('a', held: '2027-01-01', done: ['2027-01-02', '2027-01-03'])]);
      addTearDown(n.dispose);
      n.setDone('a', 'a2', true, day: '2027-01-05');
      expect((n.byId('a')!.inDrawer, n.byId('a')!.hasTree, n.byId('a')!.finishedOn), (true, true, '2027-01-05'));
      n.setDone('a', 'a2', false, day: '2027-01-05');
      expect((n.byId('a')!.inHand, n.byId('a')!.hasTree), (true, false));
      // days later the tree isn't pulled up
      n.setDone('a', 'a2', true, day: '2027-01-05');
      n.setDone('a', 'a2', false, day: '2027-01-09');
      expect((n.byId('a')!.inDrawer, n.byId('a')!.hasTree), (false, true));
    });

    test('let go of, it keeps its papers and has no tree, and comes back out', () {
      final n = PlansNotifier()..save([_plan('a', held: '2027-01-01', done: ['2027-01-02'])]);
      addTearDown(n.dispose);
      n.letGo('a');
      expect((n.byId('a')!.inDrawer, n.byId('a')!.hasTree, n.byId('a')!.doneCount), (true, false, 1));
      n.takeOut('a');
      expect((n.byId('a')!.waiting, n.hold('a', '2027-02-01')), (true, true));
    });

    test('a day has one step of it, and the same one tomorrow if it was left', () {
      final p = _plan('a', held: '2027-01-01', done: ['2027-01-02']);
      expect(p.stepFor('2027-01-02')!.id, 'a0');
      expect((p.stepFor('2027-01-03')!.id, p.stepFor('2027-01-20')!.id), ('a1', 'a1'));
    });
  });

  group('the month', () {
    final jan = DateTime(2027, 1), feb = DateTime(2027, 2);
    const none = MonthNotes();
    MonthPlans at(List<Plan> plans, MonthNotes notes, DateTime month, DateTime today) => MonthPlans.of(plans, notes, month, today);

    test('begins, is asked to be quiet, and grows', () {
      final plans = [_plan('a'), _plan('b', held: '2027-01-02', done: ['2027-01-03'])];
      expect(at([plans.first], none, jan, DateTime(2027, 1, 12)).head, MonthHead.begins);
      expect(at([plans.first], const MonthNotes(skipped: '2027-01'), jan, DateTime(2027, 1, 12)).head, MonthHead.quiet);
      expect(at([plans.first], const MonthNotes(skipped: '2027-01'), feb, DateTime(2027, 2, 1)).head, MonthHead.begins);
      expect(at(plans, none, jan, DateTime(2027, 1, 12)).head, MonthHead.grows);
      expect(at(plans, none, feb, DateTime(2027, 1, 12)).head, MonthHead.none); // still to come
      expect(at(plans, none, DateTime(2026, 12), DateTime(2027, 1, 12)).head, MonthHead.none); // nothing in it
    });

    test('ends on its last day, and can still be closed for a week', () {
      final plans = [_plan('b', held: '2027-01-02', done: ['2027-01-03'])];
      expect(at(plans, none, jan, DateTime(2027, 1, 31)).head, MonthHead.ends);
      final after = at(plans, none, feb, DateTime(2027, 2, 1));
      expect((after.head, after.closesLast, after.carried), (MonthHead.grows, true, true));
      expect(at(plans, none, jan, DateTime(2027, 2, 7)).head, MonthHead.ends);
      expect(at(plans, none, feb, DateTime(2027, 2, 8)).closesLast, isFalse);
      // left alone it goes on by itself, and January keeps what grew in it
      final gone = at(plans, none, jan, DateTime(2027, 2, 20));
      expect((gone.head, gone.held.single.id), (MonthHead.gone, 'b'));
      const said = MonthNotes(month: '2027-01', said: {'b': MonthSaid.goesOn});
      expect(at(plans, said, feb, DateTime(2027, 2, 1)).closesLast, isFalse);
    });

    test('what was said stays on the page that was closed', () {
      final n = PlansNotifier()..save([_plan('b', held: '2027-01-02')]);
      addTearDown(n.dispose);
      n.letGo('b');
      const said = MonthNotes(month: '2027-01', said: {'b': MonthSaid.left});
      final m = at(n.state, said, jan, DateTime(2027, 1, 31));
      expect((m.head, m.held.length, m.set.single.id), (MonthHead.ends, 0, 'b'));
    });
  });

  group('kept in the cloud', () {
    const uid = 'user-1';
    Map<String, dynamic> doc(String key, [String user = uid]) => Map<String, dynamic>.from((jsonDecode(Hive.box('user_docs').get('${user}_$key') as String) as Map)['data'] as Map);

    /// A phone with a pot, a finished plan, a book for the pot and a closed month.
    ProviderContainer full() {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(plansProvider.notifier)
        ..save([_plan('a'), _plan('b')])
        ..hold('a', '2027-01-01')
        ..setSide('a', 'rug')
        ..setDone('a', 'a0', true, day: '2027-01-02');
      for (final (i, d) in const ['2026-12-02', '2026-12-04', '2026-12-09'].indexed) {
        c.read(plansProvider.notifier).setDone('b', 'b$i', true, day: d);
      }
      c.read(libraryProvider.notifier).add(LibItem(id: 'x', type: LibType.book, title: 'A book', total: 100, createdAt: DateTime(2026), forWhat: 'plan:a'));
      c.read(monthNotesProvider.notifier)
        ..say('2026-12', 'a', MonthSaid.goesOn)
        ..skip('2026-11');
      return c;
    }

    void whole(ProviderContainer c, {int done = 1}) {
      final plans = c.read(plansProvider), a = plans.firstWhere((p) => p.id == 'a');
      expect((a.inHand, a.heldFrom, a.side, a.doneCount, a.doneIn('2027-01')), (true, '2027-01-01', 'rug', done, 1));
      expect(c.read(libraryProvider).single.forWhat, 'plan:a');
      expect(c.read(monthNotesProvider).of('2026-12'), {'a': MonthSaid.goesOn});
      expect(c.read(monthNotesProvider).skipped, '2026-11');
    }

    test('nothing new is written in the documents an older version writes', () {
      full();
      final plan = (doc('plans', 'guest')['items'] as List).first as Map, step = ((plan['stages'] as List).single as Map)['steps'] as List;
      expect(plan.keys.toSet(), {'id', 'kind', 'title', 'createdAt', 'stages'});
      expect((step.first as Map).keys.toSet(), {'id', 'text', 'done'});
      expect(((doc('library', 'guest')['items'] as List).single as Map).containsKey('forWhat'), isFalse);
    });

    test('a new phone gets all of it back: the month, the shelf and the drawer', () async {
      full();
      final box = Hive.box('user_docs'), cloud = FakeRemote();
      for (final k in ['plans', 'library', 'month']) {
        await box.put('${uid}_$k', box.get('guest_$k'));
      }
      await Hive.box('settings').put('onboarded', true);
      await CloudBackup(uid, cloud).sync();
      expect(cloud.docRows.keys, containsAll(['plans', 'library', 'month']));

      await Hive.box('settings').clear();
      await box.clear();
      expect(await CloudBackup(uid, cloud).sync(), isTrue);
      for (final k in ['plans', 'library', 'month']) {
        await box.put('guest_$k', box.get('${uid}_$k')); // read as the one signed in
      }
      final c = ProviderContainer();
      addTearDown(c.dispose);
      whole(c);
      final b = c.read(plansProvider).firstWhere((p) => p.id == 'b');
      expect((b.inDrawer, b.hasTree, b.finishedOn), (true, true, '2026-12-09'));
    });

    test('an older version ticks a step and writes the whole plans: the pots, the shelf and the month are whole', () {
      full();
      // what test 362 does: reads what it knows, and writes that alone
      final old = doc('plans', 'guest');
      (((((old['items'] as List).first as Map)['stages'] as List).single as Map)['steps'] as List)[1]['done'] = true;
      _saved('plans', old, at: '2027-01-03T10:00:00.000');
      final c = ProviderContainer();
      addTearDown(c.dispose);
      whole(c, done: 2);
    });

    test('an older version finishes a plan in hand: it goes to the drawer and its tree is there', () {
      full();
      final old = doc('plans', 'guest');
      for (final s in (((old['items'] as List).first as Map)['stages'] as List).single['steps'] as List) {
        s['done'] = true;
      }
      _saved('plans', old);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final a = c.read(plansProvider).first;
      expect((a.inDrawer, a.hasTree, a.inHand), (true, true, false));
    });

    test('a plan deleted on another phone leaves nothing broken', () {
      full();
      final old = doc('plans', 'guest');
      (old['items'] as List).removeAt(0);
      _saved('plans', old);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final plans = c.read(plansProvider), notes = c.read(monthNotesProvider);
      expect([for (final p in plans) p.id], ['b']);
      for (final day in [DateTime(2027, 1, 1), DateTime(2027, 1, 12), DateTime(2027, 1, 31), DateTime(2027, 2, 2)]) {
        expect(MonthPlans.of(plans, notes, day, day).held, isEmpty);
        expect(MonthPlans.of(plans, notes, DateTime(2026, 12), day).finished.single.id, 'b');
      }
      expect(c.read(planTreesProvider), hasLength(1));
      // room for two others
      c.read(plansProvider.notifier)..add(_plan('c'))..add(_plan('d'));
      expect((c.read(plansProvider.notifier).hold('c', '2027-01-04'), c.read(plansProvider.notifier).hold('d', '2027-01-04')), (true, true));
    });

    test('deleted here, its plant goes with it, and another phone\'s plants stay', () {
      final c = full();
      c.read(monthNotesProvider.notifier).keepPlants({'z': const Plant(heldFrom: '2027-01-01')}); // from a plan not here yet
      c.read(plansProvider.notifier).remove('a');
      expect(c.read(monthNotesProvider).plants.keys.toSet(), {'b', 'z'});
    });

    test('the month coming from another phone fills the pots at once', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(plansProvider.notifier).save([_plan('a')]);
      expect(c.read(plansProvider).single.waiting, isTrue);
      c.read(monthNotesProvider.notifier).save(MonthNotes.fromJson({'plants': {'a': const Plant(heldFrom: '2027-01-01', side: 'mat').toJson()}}));
      expect((c.read(plansProvider).single.inHand, c.read(plansProvider).single.side), (true, 'mat'));
    });

    test('two copies combined: what was put back stays back, and months do not mix', () {
      MonthNotes both(MonthNotes newer, MonthNotes older) => MonthNotes.fromJson(mergeDocs(newer.toJson(), older.toJson()));
      expect(both(const MonthNotes(plants: {'a': Plant(away: PlanAway.out)}), const MonthNotes(plants: {'a': Plant(heldFrom: '2027-01-01', away: PlanAway.left)})).plants['a'], const Plant(away: PlanAway.out));
      expect(both(const MonthNotes(things: {'x': ''}), const MonthNotes(things: {'x': 'plan:a'})).things['x'], '');
      expect(both(const MonthNotes(month: '2027-02'), const MonthNotes(month: '2027-01', said: {'a': MonthSaid.waits})).of('2027-02'), isEmpty);
    });
  });

  Future<ProviderContainer> show(WidgetTester t, Widget page, {required List<Plan> plans, List<LibItem> books = const [], DateTime? now}) async {
    t.view.physicalSize = const Size(1080, 3400);
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        if (now != null) ...clockAt(now),
        if (now != null) currentDateProvider.overrideWith((ref) => now),
        
      ],
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('en')],
        home: Scaffold(body: SingleChildScrollView(child: page)),
      ),
    ));
    await t.pump();
    final c = ProviderScope.containerOf(t.element(find.byType(Scaffold)));
    c.read(plansProvider.notifier).save(plans);
    c.read(libraryProvider.notifier).save(books);
    await t.pump();
    await t.pump(const Duration(seconds: 2));
    return c;
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  final l10n = AppLocalizations(const Locale('en'));

  testWidgets('a step on the day is ticked on its plan and on the list, both ways', (t) async {
    final now = DateTime.now(), today = dayKey(now);
    final c = await show(t, const DaySteps(), plans: [_plan('a', held: today), _plan('b')]);
    expect(find.text('a step 0'), findsOneWidget);
    expect(find.text('b step 0'), findsNothing); // it waits
    c.read(plansProvider.notifier).markSent('a', 'a0', today);
    c.read(dailyEntryProvider.notifier).updateRoleTask('a step 0', false);
    await t.pump();
    await t.tap(find.text('a step 0'));
    await t.pump(const Duration(seconds: 2));
    expect(c.read(plansProvider).first.doneIn(monthKey(now)), 1);
    expect(c.read(dailyEntryProvider).roleSpecificTasks['a step 0'], isTrue);
    expect(find.text('a step 0'), findsOneWidget); // it stays for the day, and the next waits for tomorrow
    c.read(dailyEntryProvider.notifier).updateRoleTask('a step 0', false); // from the list
    await t.pump();
    expect(c.read(plansProvider).first.doneCount, 0);
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('a packet is planted with a tap, and can be taken back', (t) async {
    final now = DateTime(2027, 1, 2, 12);
    final c = await show(t, MonthPots(month: DateTime(2027)), plans: [_plan('a')], now: now);
    await t.tap(find.bySemanticsLabel('plan a'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(c.read(plansProvider).single.heldFrom, '2027-01-02');
    await t.tap(find.text(l10n.get('undo')));
    await t.pump(const Duration(seconds: 1));
    expect(c.read(plansProvider).single.waiting, isTrue);
    await t.tap(find.text(l10n.get('mgLater')));
    await t.pump(const Duration(seconds: 1));
    expect(c.read(monthNotesProvider).skipped, '2027-01');
    expect(find.text(l10n.get('mgPlantMonth')), findsOneWidget);
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('the month is closed: one goes on, one waits, and it can be undone', (t) async {
    final c = await show(t, MonthPots(month: DateTime(2027)), plans: [_plan('a', held: '2027-01-01', done: ['2027-01-05']), _plan('b', held: '2027-01-01')], now: DateTime(2027, 1, 31, 12));
    await t.tap(find.text(l10n.get('mgGoesOn')).first);
    await t.pump(const Duration(seconds: 1));
    expect(c.read(plansProvider).first.inHand, isTrue);
    await t.tap(find.text(l10n.get('mgWaits')));
    await t.pump(const Duration(seconds: 1));
    expect(c.read(plansProvider).last.waiting, isTrue);
    expect(find.text(l10n.get('mgWaits')), findsNothing);
    expect(c.read(monthNotesProvider).of('2027-01'), {'a': MonthSaid.goesOn, 'b': MonthSaid.waits});
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text(l10n.get('undo')).last);
    await t.pump(const Duration(seconds: 1));
    expect(c.read(plansProvider).last.inHand, isTrue);
    expect(t.takeException(), isNull);
    await close(t);
  });

  testWidgets('with two in hand, planting asks which one waits; a book goes on the shelf', (t) async {
    final c = await show(t, const PlansPage(),
        plans: [_plan('a', held: '2027-01-01'), _plan('b', held: '2027-01-01'), _plan('c')],
        books: [LibItem(id: 'x', type: LibType.book, title: 'A book', total: 100, createdAt: DateTime(2026))],
        now: DateTime(2027, 1, 12, 12));
    await t.tap(find.bySemanticsLabel('plan c'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.text(l10n.get('ppPlant')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text(l10n.get('ppWhich')), findsOneWidget);
    await t.tap(find.text('plan b'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect([for (final p in c.read(plansProvider)) p.inHand], [true, false, true]);
    await t.tap(find.bySemanticsLabel(l10n.get('ppThingsAdd')));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.tap(find.bySemanticsLabel('A book'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(c.read(libraryProvider).single.forWhat, 'plan:c');
    expect(find.bySemanticsLabel('A book'), findsOneWidget);
    await t.tap(find.text(l10n.get('ppAll')));
    await t.pump(const Duration(seconds: 1));
    expect(find.text(l10n.get('ppWait')), findsOneWidget);
    expect(t.takeException(), isNull);
    await close(t);
  });
}
