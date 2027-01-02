import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/gamiya.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/account_deletion.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/family/gamiya_page.dart';
import 'package:muslim_leader/widgets/family/gamiya_scene.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart' show OnTable;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_backup_test.dart' show FakeRemote;
import 'helpers/test_helper.dart';

void main() {
  final ar = AppLocalizations(const Locale('ar')), now = DateTime(2027, 1, 2, 15, 50);

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    // its own fonts: whether the words fit depends on them
    for (final f in jsonDecode(await rootBundle.loadString('FontManifest.json')) as List) {
      final font = FontLoader(f['family'] as String);
      for (final a in f['fonts'] as List) {
        font.addFont(rootBundle.load(a['asset'] as String));
      }
      await font.load();
    }
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
    await openTestBoxes();
  });
  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
    Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99, 'locale': 'ar', 'lastSeenDay': DateTime.now().toIso8601String().substring(0, 10)});
    RoomHome.opened = false;
  });
  tearDownAll(Hive.close);

  /// Six months from November: me in April, Tariq in February, Hoda keeps it.
  Gamiya sample({String keeper = 'hoda', String id = 'g'}) => Gamiya(
        id: id,
        name: 'جمعية العيلة',
        share: 1000,
        unit: 'ريال',
        start: DateTime(2026, 11),
        day: 5,
        keeper: keeper,
        seats: const [
          GamiyaSeat(id: 'me', name: 'مروان', me: true, turn: 5),
          GamiyaSeat(id: 'hoda', name: 'هدى', turn: 0),
          GamiyaSeat(id: 'mona', name: 'منى', quarters: 2, turn: 1),
          GamiyaSeat(id: 'sara', name: 'سارة', quarters: 2, turn: 1),
          GamiyaSeat(id: 'omar', name: 'عمر', turn: 2),
          GamiyaSeat(id: 'tariq', name: 'طارق', turn: 3),
          GamiyaSeat(id: 'hassan', name: 'حسن', turn: 4),
        ],
        paid: {for (final m in [0, 1]) for (final s in ['me', 'hoda', 'mona', 'sara', 'omar', 'tariq', 'hassan']) '$m|$s': true},
        handed: const {'0': true, '1': true},
      );

  group('by the week and by the day', () {
    Gamiya small(GamiyaEvery every) => sample().copyWith(every: every, start: DateTime(2026, 12, 31), paid: {}, handed: {});

    test('the turns follow each other through the end of a year', () {
      final day = small(GamiyaEvery.day), week = small(GamiyaEvery.week);
      expect([day.month(1), day.month(5)], [DateTime(2027, 1, 1), DateTime(2027, 1, 5)]);
      expect([week.month(1), week.dueOn(5)], [DateTime(2027, 1, 7), DateTime(2027, 2, 4)]);
      for (var i = 0; i < 40; i++) {
        final at = DateTime(2026, 12, 31 + i, i % 24);
        expect(day.at(at), i);
        expect(week.at(at), i ~/ 7);
      }
      expect((day.at(DateTime(2026, 12, 30)), week.at(DateTime(2026, 12, 30))), (-1, -1));
    });

    test('a word comes the day before by the week, and on the day by the day', () {
      int? days(Gamiya g, DateTime d) => gamiyaDue(GamiyaDoc(all: [g]), d, heard: (_) => false)?.days;
      final week = small(GamiyaEvery.week).copyWith(paid: {'0|me': true});
      expect([for (final d in [5, 6, 7, 8]) days(week, DateTime(2027, 1, d))], [null, 1, 0, null]);
      final day = small(GamiyaEvery.day).copyWith(paid: {'0|me': true, '2|me': true});
      expect([for (final d in [1, 2, 3]) days(day, DateTime(2027, 1, d))], [0, null, 0]);
      expect(days(day.copyWith(later: {'1|me': '2027-01-09'}, paid: {for (var i = 2; i < 6; i++) '$i|me': true, '0|me': true}), DateTime(2027, 1, 9)), 0, reason: 'a share put off is still remembered');
    });

    test('they are kept, and a book by the month is kept just as it always was', () {
      for (final e in GamiyaEvery.values) {
        final g = small(e), back = Gamiya.read(jsonDecode(jsonEncode(g.toJson())))!;
        expect((back.every, back.month(0)), (e, e == GamiyaEvery.month ? DateTime(2026, 12) : DateTime(2026, 12, 31)));
      }
      final old = sample().toJson();
      expect(old.containsKey('every'), isFalse);
      expect(old['start'], '2026-11');
      final back = Gamiya.read(old)!;
      expect((back.every, back.months, back.dueOn(2), back.toJson().toString()), (GamiyaEvery.month, 6, DateTime(2027, 1, 5), old.toString()));
    });
  });

  group('the turns', () {
    test('every month holds one whole share, however they are cut and drawn', () {
      final r = math.Random(4);
      for (var round = 0; round < 400; round++) {
        final cuts = [for (var i = 0; i < 1 + r.nextInt(12); i++) const [4, 2, 1][r.nextInt(3)]];
        while (cuts.fold(0, (a, b) => a + b) % 4 != 0) {
          cuts.add(1);
        }
        final seats = [for (final (i, q) in cuts.indexed) GamiyaSeat(id: '$i', name: '$i', quarters: q)];
        for (final out in [inTurns(seats), inTurns(seats, chance: math.Random(round))]) {
          expect([for (final s in out) s.id], [for (final s in seats) s.id]);
          final g = sample().copyWith(seats: out);
          for (var m = 0; m < g.months; m++) {
            expect(g.turn(m).fold(0, (n, s) => n + s.quarters), 4, reason: '$cuts month $m');
          }
          expect(out.every((s) => s.turn < g.months && !s.moved), isTrue);
        }
      }
    });

    test('the draw favours nobody', () {
      const seats = [GamiyaSeat(id: 'a', name: 'a'), GamiyaSeat(id: 'b', name: 'b'), GamiyaSeat(id: 'c', name: 'c'), GamiyaSeat(id: 'd', name: 'd', quarters: 2), GamiyaSeat(id: 'e', name: 'e', quarters: 2)];
      final r = math.Random(9), first = <String, int>{};
      for (var i = 0; i < 4000; i++) {
        for (final s in inTurns(seats, chance: r)) {
          if (s.turn == 0) first[s.id] = (first[s.id] ?? 0) + 1;
        }
      }
      for (final n in first.values) {
        expect(n, inInclusiveRange(880, 1120), reason: '$first');
      }
    });

    test('what each pays and receives adds up', () {
      final g = sample();
      expect((g.months, g.pot), (6, 6000));
      expect(g.seats.fold<num>(0, (n, s) => n + g.due(s)), g.pot);
      expect(g.due(g.seat('mona')!), 500);
      expect(g.month(2), DateTime(2027, 1));
      expect((g.at(now), g.at(DateTime(2026, 10, 30)), g.at(DateTime(2027, 5))), (2, -1, 6));
    });

    test('only turns still to come, with the same share, can be changed', () {
      final g = sample();
      expect([for (final s in g.canSwap(g.seat('me')!, now)) s.id], ['tariq', 'hassan']);
      expect(g.canSwap(g.seat('omar')!, now, any: true), isEmpty, reason: 'this month\'s is under way');
      expect(g.canSwap(g.seat('mona')!, now, any: true), isEmpty);
      final n = GamiyaNotifier()..add(g);
      final undo = n.swap('g', 'me', 'tariq');
      final s = n.state.all.single;
      expect((s.seat('me')!.turn, s.seat('tariq')!.turn), (3, 5));
      expect((s.struck(3).single.name, s.struck(5).single.name), ('طارق', 'مروان'));
      undo();
      expect(n.state.all.single.seats.any((x) => x.moved), isFalse);
      n.swap('g', 'me', 'mona');
      expect(n.state.all.single.seat('me')!.turn, 5, reason: 'a half isn\'t changed for a whole');
    });
  });

  group('what is kept', () {
    test('comes back after a fresh install, and goes with the account', () async {
      final n = GamiyaNotifier()
        ..add(sample())
        ..pay('g', 2, 'omar', true)
        ..postpone('g', 2, 'me', DateTime(2027, 1, 15))
        ..swap('g', 'me', 'tariq');
      final cloud = FakeRemote(), box = Hive.box('user_docs');
      await box.put('me_gamiya', box.get('guest_gamiya'));
      await CloudBackup('me', cloud).sync();
      await Hive.box('settings').clear();
      await box.clear();
      expect(GamiyaNotifier().state.all, isEmpty);
      await CloudBackup('me', cloud).sync();
      await box.put('guest_gamiya', box.get('me_gamiya'));
      final back = GamiyaNotifier();
      expect(back.encode(back.state), n.encode(n.state));
      expect(back.state.all.single.dueOn(2, 'me'), DateTime(2027, 1, 15));
      await box.put('other_gamiya', '{}');
      await wipePhoneData('me');
      expect(box.keys, ['other_gamiya']);
    });

    test('two phones combined keep the newer tick, the turns whole, and a book rubbed out stays out', () {
      final n = GamiyaNotifier()
        ..add(sample())
        ..pay('g', 2, 'omar', true);
      final older = n.encode(n.state);
      n
        ..pay('g', 2, 'omar', false)
        ..swap('g', 'me', 'tariq');
      final g = n.decode(mergeDocs(n.encode(n.state), older)).all.single;
      expect(g.hasPaid(2, 'omar'), isFalse);
      expect([for (var m = 0; m < 6; m++) g.turn(m).fold(0, (x, s) => x + s.quarters)], List.filled(6, 4));
      expect(g.seat('me')!.turn, 3);
      final undo = n.remove('g');
      expect(n.decode(mergeDocs(n.encode(n.state), older)).all, isEmpty);
      expect(jsonEncode(n.encode(n.state)), isNot(contains('مروان')), reason: 'no name stays behind');
      undo();
      expect(n.state.all, hasLength(1));
    });

    test('what is broken is passed over', () {
      final n = GamiyaNotifier();
      expect(n.decode({'all': [1, {'id': 'x'}, {'id': 'y', 'share': 5, 'start': 'z', 'seats': []}], 'gone': 3}).all, isEmpty);
    });
  });

  test('a word comes three days before, to the one whose share it is, once', () {
    final doc = GamiyaDoc(all: [sample()]), heard = <String>{};
    ({Gamiya gamiya, int month, int days})? at(DateTime d, [GamiyaDoc? of]) => gamiyaDue(of ?? doc, d, heard: heard.contains);
    expect(at(DateTime(2027, 1, 1)), isNull);
    expect(at(now)!.days, 3);
    expect(at(DateTime(2027, 1, 5, 23))!.days, 0);
    expect(at(DateTime(2027, 1, 6)), isNull, reason: 'nothing is said of a day gone by');
    heard.add(gamiyaHeardKey(sample(), 2, DateTime(2027, 1, 5)));
    expect(at(now), isNull);
    final n = GamiyaNotifier()
      ..add(sample())
      ..postpone('g', 2, 'me', DateTime(2027, 2, 2));
    expect(at(DateTime(2027, 1, 31), n.state)?.month, 2, reason: 'the day they asked for, even in the next month');
    n.pay('g', 2, 'me', true);
    expect(at(DateTime(2027, 1, 31), n.state), isNull);
  });

  Future<void> wait(WidgetTester t, [int n = 5]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  Future<ProviderContainer> open(WidgetTester t, {DateTime? at, UserRole role = UserRole.adultMale, Size size = const Size(390, 844), double text = 1, String lang = 'ar', Widget? home}) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Hive.box('settings').putAll({'userRole': role.index, 'locale': lang, 'companionName': 'مروان'});
    await t.pumpWidget(ProviderScope(
      overrides: [
        ...clockAt(at ?? now),
        currentDateProvider.overrideWith((ref) => at ?? now),
        nextStepsProvider.overrideWith((ref) => const []),
        familyBackendProvider.overrideWithValue(MemoryFamilyBackend(
          family: const FamilyGroup(id: 'f', name: 'x', code: '', createdBy: 'me'),
          people: const [FamilyMember(userId: 'me', name: 'مروان', avatar: '🧔'), FamilyMember(userId: 'a', name: 'هدى', avatar: '🧕')],
        )),
      ],
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: lang),
        locale: Locale(lang),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: true, textScaler: TextScaler.linear(text)), child: child!),
        home: home ?? const HomeShell(),
      ),
    ));
    await wait(t, 10);
    return ProviderScope.containerOf(t.element(find.byType(home == null ? HomeShell : home.runtimeType)));
  }

  Future<void> close(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  Future<void> tap(WidgetTester t, Finder it) async {
    await Scrollable.ensureVisible(t.element(it.first), alignment: 0.5);
    await wait(t, 1);
    await t.tap(it.first);
    await wait(t, 2);
  }

  Future<void> word(WidgetTester t, String key) => tap(t, find.text(ar.get(key)));
  const page = Scaffold(body: SingleChildScrollView(child: Padding(padding: EdgeInsets.all(12), child: GamiyaPage())));

  group('its pages', () {
    testWidgets('one is started among friends, drawn paper by paper, and its book opens', (t) async {
      final c = await open(t, home: page);
      await word(t, 'gmNew');
      await word(t, 'gmAmong_friends');
      expect(c.read(gamiyaViewProvider).draft!.name, ar.get('gmName_friends'));
      await t.enterText(find.byKey(const ValueKey('share')).first, '');
      await t.enterText(find.descendant(of: find.byKey(const ValueKey('share')), matching: find.byType(TextField)), '٥٠٠');
      await wait(t, 1);
      expect(c.read(gamiyaViewProvider).draft!.share, 500);
      await word(t, 'gmNext');
      for (final name in ['طارق', 'حسن']) {
        await t.enterText(find.byType(TextField), name);
        await word(t, 'gmAddWord');
      }
      // Tariq takes half a share, and the last month isn't whole
      await t.tap(find.bySemanticsLabel('طارق: ${ar.get('gmShare_4')}'));
      await wait(t, 1);
      expect(find.text(ar.get('gmShort_2')), findsOneWidget);
      expect(find.text(ar.get('gmNext')), findsNothing);
      await t.enterText(find.byType(TextField), 'كريم');
      await word(t, 'gmAddWord');
      await t.tap(find.bySemanticsLabel('كريم: ${ar.get('gmShare_4')}'));
      await wait(t, 1);
      expect(find.text('كده 3 شهور، واللي عليه الدور يستلم 1500 ريال.'), findsOneWidget);
      await word(t, 'gmNext');
      await tap(t, find.text('حسن'));
      await word(t, 'gmGoDraw');
      expect(gamiyaTable(c.read(gamiyaViewProvider), c.read(gamiyaProvider)), OnTable.bowl);
      await word(t, 'gmDrawFirst');
      expect(find.text(ar.get('gmPrev')), findsNothing, reason: 'nobody draws again until it suits them');
      await word(t, 'gmDrawNext');
      await word(t, 'gmDrawNext');
      await word(t, 'gmReady');
      final g = c.read(gamiyaProvider).all.single;
      expect((g.among, g.share, g.months, g.seat(g.keeper)!.name), (GamiyaWith.friends, 500, 3, 'حسن'));
      expect({for (final s in g.seats) if (s.quarters == 2) s.turn}, hasLength(1), reason: 'the two halves share a month');
      expect(find.byType(GamiyaLeaf), findsOneWidget);
      await close(t);
    });

    testWidgets('one by the day speaks of days all through', (t) async {
      final c = await open(t, home: page);
      await word(t, 'gmNew');
      await word(t, 'gmEvery_day');
      expect(c.read(gamiyaViewProvider).draft!.share, 10);
      await t.tap(find.byTooltip(ar.get('gmEarlierDay')).evaluate().isEmpty ? find.bySemanticsLabel(ar.get('gmEarlierDay')) : find.byTooltip(ar.get('gmEarlierDay')));
      await wait(t, 1);
      expect(find.text(ar.get('gmPast_day')), findsOneWidget);
      await word(t, 'gmNext');
      for (final name in ['هدى', 'عمر']) {
        await t.enterText(find.byType(TextField), name);
        await word(t, 'gmAddWord');
      }
      expect(find.text('كده 3 أيام، واللي عليه الدور يستلم 30 ريال.'), findsOneWidget);
      await word(t, 'gmNext');
      await word(t, 'gmWay_agree');
      await word(t, 'gmGoArrange');
      expect(find.text('الجمعة'), findsOneWidget);
      await word(t, 'gmReady');
      final g = c.read(gamiyaProvider).all.single;
      expect((g.at(now), g.isHanded(0), g.isHanded(1)), (1, true, false), reason: 'yesterday is settled');
      expect(find.text(ar.get('gmThis_day')), findsOneWidget);
      expect(find.text(ar.get('gmWho_day')), findsOneWidget);
      expect(find.textContaining('شهر'), findsNothing);
      await close(t);
    });

    testWidgets('the turns are set by hand, and months gone by are settled', (t) async {
      final c = await open(t, home: page);
      c.read(gamiyaViewProvider.notifier).state = GamiyaView(page: GamiyaPageOf.order, draft: sample(keeper: 'me').copyWith(order: GamiyaOrder.agree, paid: {}, handed: {}));
      await wait(t, 1);
      await word(t, 'gmGoArrange');
      expect(c.read(gamiyaViewProvider).draft!.seat('me')!.turn, 0);
      await tap(t, find.text('مروان'));
      await tap(t, find.text('حسن'));
      await word(t, 'gmReady');
      final g = c.read(gamiyaProvider).all.single;
      expect((g.seat('me')!.turn, g.seat('hassan')!.turn), (5, 0));
      expect((g.isHanded(0), g.isHanded(1), g.isHanded(2)), (true, true, false));
      expect(g.owing(1), isEmpty);
      expect(g.owing(2), hasLength(7));
      await close(t);
    });

    testWidgets('whoever keeps the book ticks everyone; the others only their own', (t) async {
      final c = await open(t, home: page);
      c.read(gamiyaProvider.notifier).add(sample(keeper: 'me'));
      await wait(t, 1);
      expect(find.text('سلّم 0 من 7. الميعاد 5 يناير.'), findsOneWidget);
      await tap(t, find.bySemanticsLabel('عمر'));
      expect(c.read(gamiyaProvider).all.single.hasPaid(2, 'omar'), isTrue);
      await tap(t, find.text('الدور وصل: عمر'));
      expect(c.read(gamiyaProvider).all.single.isHanded(2), isTrue);
      c.read(gamiyaProvider.notifier).change('g', (g) => g.copyWith(keeper: 'hoda'));
      await wait(t, 1);
      expect(find.textContaining('سلّم '), findsNothing);
      await word(t, 'gmPaid');
      expect(c.read(gamiyaProvider).all.single.hasPaid(2, 'me'), isTrue);
      expect(find.text(ar.get('gmMineDone')), findsOneWidget);
      await close(t);
    });

    testWidgets('a share left from a month gone by still shows', (t) async {
      final c = await open(t, home: page);
      c.read(gamiyaProvider.notifier)
        ..add(sample(keeper: 'me'))
        ..pay('g', 1, 'sara', false);
      await wait(t, 1);
      expect(find.text('لسه من ديسمبر'), findsOneWidget);
      await close(t);
    });

    testWidgets('a turn is changed once both agree, and can be taken back', (t) async {
      final c = await open(t, home: page);
      c.read(gamiyaProvider.notifier).add(sample());
      await wait(t, 1);
      await word(t, 'gmEarlier');
      expect(find.text('عمر: يناير'), findsNothing);
      await tap(t, find.text('طارق: فبراير'));
      expect(find.text('مروان: فبراير\nطارق: أبريل'), findsOneWidget);
      await word(t, 'gmAgreed');
      expect(c.read(gamiyaProvider).all.single.seat('me')!.turn, 3);
      await t.tap(find.text(ar.get('undo')));
      await wait(t, 1);
      expect(c.read(gamiyaProvider).all.single.seat('me')!.turn, 5);
      await close(t);
    });

    testWidgets('rubbing out the book from its page can be taken back', (t) async {
      final c = await open(t, home: page);
      c.read(gamiyaProvider.notifier).add(sample());
      await wait(t, 1);
      await word(t, 'gmRub');
      expect(c.read(gamiyaProvider).all, isEmpty);
      await t.tap(find.text(ar.get('undo')));
      await wait(t, 1);
      expect(c.read(gamiyaProvider).all.single.name, 'جمعية العيلة');
      await close(t);
    });

    testWidgets('the keeper writes that someone needs a few days', (t) async {
      final c = await open(t, home: page);
      c.read(gamiyaProvider.notifier).add(sample(keeper: 'me'));
      await wait(t, 1);
      await word(t, 'gmHardKeeper');
      await tap(t, find.text('حسن'));
      await t.tap(find.byTooltip(ar.get('gmLaterDay')));
      await wait(t, 1);
      await word(t, 'gmWrite');
      expect(c.read(gamiyaProvider).all.single.dueOn(2, 'hassan'), DateTime(2027, 1, 13));
      expect(find.text('13 يناير'), findsOneWidget);
      await close(t);
    });
  });

  group('in the app', () {
    testWidgets('the sitting round the table is above its page, and a word is said on the day\'s page', (t) async {
      final c = await open(t);
      c.read(gamiyaProvider.notifier).add(sample());
      await wait(t, 2);
      await t.tap(find.bySemanticsLabel(RegExp(r'^يومي$')).first);
      await wait(t);
      final said = ar.fmt('gmDue_3', {'g': 'جمعية العيلة'});
      expect(find.bySemanticsLabel(said), findsWidgets);
      expect(find.byType(GamiyaScene), findsNothing);
      await t.dragFrom(const Offset(195, 700), const Offset(0, -300));
      await wait(t, 2);
      await word(t, 'gmHard');
      await wait(t);
      expect(find.byType(GamiyaScene), findsOneWidget);
      expect(find.text(ar.fmt('gmOnlyTo', {'n': 'هدى'})), findsOneWidget);
      await close(t);
    });
  });

  group('fits', () {
    for (final (size, text, lang, role) in [
      (const Size(320, 568), 1.0, 'ar', UserRole.adultFemale),
      (const Size(360, 720), 1.6, 'ar', UserRole.adultMale),
      (const Size(390, 844), 1.0, 'en', UserRole.adultMale),
      (const Size(320, 568), 1.6, 'en', UserRole.adultFemale),
    ]) {
      testWidgets('$size x$text $lang', (t) async {
        final c = await open(t, size: size, text: text, lang: lang, role: role, home: page), v = c.read(gamiyaViewProvider.notifier), book = c.read(gamiyaProvider.notifier);
        final long = sample(keeper: 'me').copyWith(name: 'جمعية العيلة الكبيرة كلها سوا', share: 1000000, deal: 'كلام ' * 30, seats: [for (final s in sample().seats) s.copyWith(name: '${s.name} عبد الرحمن إبراهيم')]);
        Future<void> see(GamiyaView at) async {
          v.state = at;
          await wait(t, 1);
          expect(t.takeException(), isNull, reason: '${at.page}');
        }

        for (final p in [GamiyaPageOf.basics, GamiyaPageOf.people, GamiyaPageOf.order, GamiyaPageOf.draw, GamiyaPageOf.arrange]) {
          await see(GamiyaView(page: p, draft: long, drawn: 2));
        }
        book.add(long);
        for (final p in [GamiyaPageOf.book, GamiyaPageOf.swap, GamiyaPageOf.hard]) {
          await see(GamiyaView(page: p));
        }
        book.change('g', (g) => g.copyWith(keeper: 'hoda'));
        for (final p in [GamiyaPageOf.book, GamiyaPageOf.swap, GamiyaPageOf.hard]) {
          await see(GamiyaView(page: p));
        }
        await close(t);
      });
    }
  });
}
