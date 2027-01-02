import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/farm.dart';
import 'package:muslim_leader/logic/garden.dart';
import 'package:muslim_leader/logic/small_step.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/garden_provider.dart';
import 'package:muslim_leader/widgets/garden/farm_card.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart' show FarmPlaces;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting();
    await openTestBoxes();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x', debug: false);
  });
  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  final l10n = AppLocalizations(const Locale('ar'));
  // a Tuesday
  final today = DateTime(2027, 1, 5, 12, 30);
  DateTime ago(int n) => DateTime(today.year, today.month, today.day - n);
  List<GardenPlotData> plots(Map<int, double> grown) => [for (var i = 27; i >= 0; i--) GardenPlotData(ago(i), grown.containsKey(i) ? GardenPlotState.full : GardenPlotState.values.firstWhere((s) => s != GardenPlotState.full && s != GardenPlotState.light), grown[i] ?? 0)];
  Farm farm(SmallSteps s, {int done = 0, bool brings = true}) => Farm.of(plots: plots(const {0: 0.2}), steps: s, done: done, brings: brings);

  group('the days', () {
    test('begin with the first page, so the land of a new user is not full of empty beds', () {
      final days = Farm.daysOf(plots(const {0: 0.1}));
      expect(days, hasLength(1));
      expect(days.single, (week: 3, day: 3, grown: 0.1), reason: 'Tuesday is the fourth day from Saturday');
    });

    test('a day missed is an empty bed, and takes nothing from the others', () {
      final days = Farm.daysOf(plots(const {4: 1, 2: 0.6, 0: 0.3}));
      expect([for (final d in days) d.grown], [1, null, 0.6, null, 0.3]);
      expect(days.first, (week: 2, day: 6, grown: 1.0), reason: 'Friday is the end of the week before');
    });

    test('today waits with its seed before anything is written', () {
      expect(Farm.daysOf(plots(const {})).single.grown, 0);
    });

    test('every bed has a place of its own on the land, in both directions', () {
      for (final rtl in [true, false]) {
        final at = {for (var w = 0; w < Farm.weeks; w++) for (var d = 0; d < 7; d++) FarmPlaces.bed(w, d, rtl)};
        expect(at, hasLength(28));
        expect(at.every(FarmPlaces.land.contains), isTrue);
      }
    });
  });

  group('what a step brings', () {
    test('worship grows its tree and brings nothing else', () {
      for (final k in [StepKind.fajr, StepKind.quran, StepKind.azkar]) {
        final s = SmallSteps(now: SmallStep(k, 3, dayKey(ago(3))), planted: const [(StepKind.fajr, 3), (StepKind.quran, 5), (StepKind.azkar, 3)]);
        final f = farm(s, done: 3);
        expect(f.trees, hasLength(3));
        expect(f.things, 0);
        expect(f.coming, isNull, reason: '$k is not a price for anything');
        expect(Farm.broughtBy(s, 2), isNull);
      }
      expect({for (final k in StepKind.values) if (k.brings) k}, {StepKind.move, StepKind.family});
    });

    test('movement and family bring the house one thing at a time, in order, and it stays', () {
      var s = const SmallSteps();
      for (final (i, thing) in FarmThing.values.indexed) {
        s = s.begin(i.isEven ? StepKind.move : StepKind.family, today);
        final f = farm(s);
        expect(f.coming, thing);
        expect(f.things, i);
        s = s.plant();
        expect(Farm.broughtBy(s, i), thing);
        expect(farm(s).has(thing), isTrue);
      }
      // and after them all, a step is still a tree
      s = s.begin(StepKind.move, today);
      expect(farm(s).coming, isNull);
      s = s.plant();
      expect(farm(s).trees, hasLength(9));
      expect(farm(s).things, 8);
      expect(Farm.broughtBy(s, 8), isNull);
    });

    test('leaving a step takes back nothing that came', () {
      final s = const SmallSteps(planted: [(StepKind.move, 3)]).begin(StepKind.family, today).leave();
      expect(farm(s).has(FarmThing.radio), isTrue);
      expect(farm(s).trees, hasLength(1));
    });

    test('nothing is promised to whoever follows neither', () => expect(farm(const SmallSteps(), brings: false).next, isNull));
  });

  test('a tree never moves when another comes', () {
    final steps = {for (var i = 0; i < 40; i++) FarmPlaces.tree(i)}, plans = [for (var i = 0; i < 7; i++) FarmPlaces.tree(i, plan: true)];
    expect(steps.take(7).toSet().intersection(plans.toSet()), isEmpty);
    expect({for (final (at, _) in steps.take(28)) at}, hasLength(28));
  });

  test('one line says what is next and how far', () {
    Farm f(StepKind k, int done, int goal, [int had = 0]) => farm(SmallSteps(now: SmallStep(k, goal, dayKey(ago(9))), planted: [for (var i = 0; i < had; i++) (StepKind.move, 3)]), done: done);
    expect(farmSays(l10n, farm(const SmallSteps())), 'خلّص خطوة، بيتك يكبر');
    expect(farmSays(l10n, farm(const SmallSteps()), her: true), 'خلّصي خطوة، بيتك يكبر');
    expect(farmSays(l10n, f(StepKind.move, 1, 3)), 'كمان يومين حركة، ويشتغل الراديو');
    expect(farmSays(l10n, f(StepKind.family, 2, 3, 1)), 'كمان يوم مع الأهل، وتيجي الفراخ');
    expect(farmSays(l10n, f(StepKind.quran, 0, 3)), 'كمان 3 أيام، وشجرتك تكبر');
    expect(farmSays(l10n, f(StepKind.move, 1, 13, 8)), 'كمان 12 يوم حركة، وشجرتك تكبر');
    for (final lang in ['ar', 'en']) {
      final words = AppLocalizations(Locale(lang));
      for (final t in FarmThing.values) {
        for (final key in ['farmThen_${t.name}', 'farmCame_${t.name}']) {
          expect(words.get(key), isNot(key));
        }
      }
    }
  });

  testWidgets('the slip plants the tree, and what came is there at once and after', (t) async {
    await t.runAsync(() async {
      for (var i = 0; i < 3; i++) {
        final e = DailyEntry.createDefault('${dayKey(ago(i))}_adultMale_guest')..fitnessDuration = 20;
        await Hive.box<DailyEntry>('daily_entries').put(e.id, e);
      }
      await Hive.box('settings').putAll({'userRole': UserRole.adultMale.index, SmallSteps.key: SmallSteps(now: SmallStep(StepKind.move, 3, dayKey(ago(5)))).encode()});
    });
    ({StepKind kind, FarmThing? thing})? came;
    await t.pumpWidget(ProviderScope(
      overrides: clockAt(today),
      child: MaterialApp(
        locale: const Locale('ar'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('ar')],
        home: Scaffold(body: Center(child: SizedBox(width: 220, child: Consumer(builder: (context, ref, _) => FarmCard(farm: ref.watch(farmProvider)!, onPlant: () => came = plantStep(ref)))))),
      ),
    ));
    await t.pump();
    expect(find.text(l10n.get('stepPlant')), findsOneWidget);
    await t.tap(find.byType(FarmCard));
    await t.pump(const Duration(seconds: 1));
    expect(came, (kind: StepKind.move, thing: FarmThing.radio));
    final c = ProviderScope.containerOf(t.element(find.byType(FarmCard)));
    expect(c.read(farmProvider)!.has(FarmThing.radio), isTrue);
    expect(c.read(radioNewProvider), isTrue, reason: 'the room colours it in when it is next seen');
    expect(SmallSteps.decode(Hive.box('settings').get(SmallSteps.key)).planted, [(StepKind.move, 3)]);
    expect(find.text(l10n.get('stepBegin')), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 2));
  });

  test('a child has no farm', () async {
    await Hive.box('settings').put('userRole', UserRole.child.index);
    final c = ProviderContainer(overrides: clockAt(today));
    expect(c.read(farmProvider), isNull);
    c.dispose();
  });
}
