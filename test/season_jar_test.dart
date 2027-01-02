import 'dart:convert';
import 'dart:io';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/season_jar.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/data/kid_lines.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/logic/room_own.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/house_jar_screen.dart';
import 'package:muslim_leader/screens/kid_room.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/account_deletion.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/family/gamiya_scene.dart';
import 'package:muslim_leader/widgets/family/season_page.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart';
import 'package:muslim_leader/widgets/kid/kid_scene.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_backup_test.dart' show FakeRemote;
import 'helpers/test_helper.dart';

void main() {
  final day = DateTime(2027, 1, 2), ar = AppLocalizations(const Locale('ar'));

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

  SeasonJar jar(Season s, {int marks = 0, JarPace pace = JarPace.daily, DateTime? from, String opened = '', String given = '', String full = ''}) {
    final d = from ?? day;
    return SeasonJar(id: 'j', season: s, pace: pace, started: d, marks: {for (var i = 0; i < marks; i++) dayKey(DateTime(d.year, d.month, d.day + i)): true}, opened: opened, given: given, full: full);
  }

  group('the seasons', () {
    test('come from the app\'s Hijri calendar, and move with the moon\'s correction', () {
      expect(seasonDay(Season.ramadan, day), DateTime(2027, 2, 8));
      expect(seasonDay(Season.fitr, day), DateTime(2027, 3, 9));
      expect(seasonDay(Season.adha, day), DateTime(2027, 5, 16));
      expect(seasonDay(Season.ramadan, day, 1), DateTime(2027, 2, 7));
      expect(seasonDay(Season.ramadan, DateTime(2027, 2, 8)), DateTime(2028, 1, 28), reason: 'begun in Ramadan, it is for the next one');
      expect(seasonDay(Season.school, day), isNull);
      expect(seasonKey(Season.ramadan, DateTime(2027, 2, 8)), 'ramadan-1448');
    });

    test('are offered when near, one at a time, and a no is for this year only', () {
      final n = SeasonJarNotifier();
      expect(n.state.offer(DateTime(2026, 11, 1)), isNull, reason: 'too early');
      expect(n.state.offer(day)!.season, Season.ramadan);
      expect(n.state.offer(DateTime(2027, 2, 7)), isNull, reason: 'too late to save');
      expect(n.state.offer(DateTime(2027, 2, 20)), isNull, reason: 'nothing in Ramadan itself');
      expect(n.state.offer(DateTime(2027, 3, 15))!.season, Season.adha);
      n.skip('ramadan-1448');
      expect(n.state.offer(day), isNull);
      expect(n.state.offer(DateTime(2027, 12, 20))!.season, Season.ramadan);
    });
  });

  group('a jar', () {
    test('fills, waits on the night itself, opens and is given', () {
      final j = jar(Season.ramadan, marks: 5);
      expect(j.stage(DateTime(2027, 2, 7)), JarStage.filling);
      expect(j.stage(DateTime(2027, 2, 8)), JarStage.night);
      expect(j.stage(DateTime(2027, 3, 20)), JarStage.night, reason: 'it waits for them, however late');
      expect(jar(Season.ramadan, opened: '2027-02-07').stage(DateTime(2027, 2, 8)), JarStage.open);
      expect(jar(Season.ramadan, opened: '2027-02-07', given: '2027-02-10').stage(DateTime(2027, 2, 10)), JarStage.given);
      expect(jar(Season.adha, full: '2027-05-01').stage(DateTime(2027, 5, 2)), JarStage.full);
    });

    test('time away takes nothing from it', () {
      final j = jar(Season.adha, marks: 6), later = DateTime(2027, 4, 1);
      expect(j.missed(DateTime(2027, 1, 9)), isFalse);
      expect(j.missed(later), isTrue);
      expect((j.count, j.stage(later)), (6, JarStage.filling));
      expect(jar(Season.ramadan).missed(later), isFalse, reason: 'never begun is not missed');
    });

    test('the sheep only grows, and is whole when they say so', () {
      var was = -1.0;
      for (var i = 0; i < 160; i++) {
        final g = jar(Season.adha, marks: i).grown();
        expect(g, inInclusiveRange(was, 1));
        was = g;
      }
      expect(was, 1);
      expect(jar(Season.adha, marks: 1, full: '2027-02-01').grown(), 1);
    });

    test('one stands on the shelf: a new one sends the last to rest', () {
      final n = SeasonJarNotifier()
        ..start(Season.ramadan, JarPace.friday, day)
        ..put('x', day, true);
      final first = n.state.jars.single.id;
      n
        ..put(first, day, true)
        ..open(first, DateTime(2027, 2, 7))
        ..choose(first, ' فطار صايمين ')
        ..give(first, DateTime(2027, 2, 8));
      expect(n.state.shown(DateTime(2027, 2, 20))!.id, first);
      expect(n.state.shown(DateTime(2027, 4, 20)), isNull, reason: 'it rests by itself after a month');
      expect(n.state.before(Season.ramadan)!.to, 'فطار صايمين');
      n.start(Season.own, JarPace.whenever, DateTime(2027, 2, 21), name: 'عمرة');
      expect(n.state.shown(DateTime(2027, 2, 21))!.name, 'عمرة');
      expect(SeasonJarNotifier().state.jars.length, 2, reason: 'and it is all kept');
    });

    test('taken off the shelf, it can come back with what was in it', () {
      final n = SeasonJarNotifier()..start(Season.ramadan, JarPace.daily, day);
      final id = n.state.jars.single.id;
      n.put(id, day, true);
      final back = n.remove(id);
      expect(SeasonJarNotifier().state.jars, isEmpty);
      back();
      expect(SeasonJarNotifier().state.jars.single.count, 1);
    });

    test('a broken copy is skipped and never stops the app', () {
      Hive.box('user_docs').put('guest_seasonJar', jsonEncode({'updatedAt': '2027-01-01', 'data': {'jars': [1, {'id': 'x'}, {'id': 'y', 'season': 'ramadan', 'started': '2027-01-02', 'marks': {'2027-01-02': true, 'z': 3}, 'opened': 'never', 'pace': '?'}], 'skip': null, 'gone': 4}}));
      final j = SeasonJarNotifier().state.jars.single;
      expect((j.id, j.count, j.opened, j.pace), ('y', 1, '', JarPace.whenever));
    });
  });

  group('with the account', () {
    Map<String, dynamic> kept() => jsonDecode(Hive.box('user_docs').get('guest_seasonJar') as String) as Map<String, dynamic>;
    Future<void> docs(String k, Object? v) => Hive.box('user_docs').put(k, v);

    test('it comes back whole on a new phone', () async {
      final n = SeasonJarNotifier()
        ..start(Season.own, JarPace.friday, day, name: 'عمرة')
        ..skip('adha-1448');
      n.put(n.state.jars.single.id, day, true);
      final cloud = FakeRemote();
      await docs('me_seasonJar', jsonEncode(kept()));
      await CloudBackup('me', cloud).sync();
      expect(cloud.docRows.keys, contains('seasonJar'));
      await Hive.box('settings').clear();
      await Hive.box('user_docs').clear();
      await CloudBackup('me', cloud).sync();
      await docs('guest_seasonJar', Hive.box('user_docs').get('me_seasonJar'));
      final back = SeasonJarNotifier().state;
      expect((back.jars.single.name, back.jars.single.count), ('عمرة', 1));
      expect(back.skip, {'adha-1448': true});
    });

    test('two phones\' marks are put together, and one rubbed out stays out', () {
      final a = jar(Season.ramadan, marks: 2).toJson(), b = {...a, 'marks': {'2027-01-02': false, '2027-01-05': true}};
      final both = mergeDocs({'jars': [b]}, {'jars': [a]});
      expect(SeasonJar.read((both['jars'] as List).single)!.marks, {'2027-01-02': false, '2027-01-03': true, '2027-01-05': true});
    });

    test('it goes when the account is deleted, and others\' stay', () async {
      await Hive.box('user_docs').putAll({'me_seasonJar': '{}', 'other_seasonJar': '{}'});
      await wipePhoneData('me');
      expect(Hive.box('user_docs').keys, ['other_seasonJar']);
    });
  });

  Future<ProviderContainer> open(WidgetTester t, {DateTime? at, UserRole role = UserRole.adultMale, String lang = 'ar', Size size = const Size(390, 844), double text = 1, Widget? home}) async {
    final now = at ?? DateTime(2027, 1, 2, 15, 50);
    Hive.box('settings').putAll({'userRole': role.index, 'locale': lang, 'companionName': lang == 'ar' ? 'مروان' : 'Marwan'});
    t.platformDispatcher
      ..textScaleFactorTestValue = text
      ..accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [...clockAt(now), currentDateProvider.overrideWith((ref) => now), nextStepsProvider.overrideWith((ref) => const []), familyBackendProvider.overrideWithValue(MemoryFamilyBackend())],
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: lang),
        locale: Locale(lang),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: home ?? const HomeShell(),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
  }

  Future<void> wait(WidgetTester t, [int n = 5]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> tap(WidgetTester t, String key) async {
    final f = find.text(ar.get(key));
    await t.ensureVisible(f.first);
    await t.tap(f.first);
    await wait(t, 2);
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }

  void keep(SeasonJar j) => Hive.box('user_docs').put('guest_seasonJar', jsonEncode({'updatedAt': '2027-01-01T00:00:00', 'data': {'jars': [j.toJson()]}}));

  group('its page', () {
    testWidgets('from the offer to the first lantern, and rubbing it out', (t) async {
      final c = await open(t, home: const HouseJarScreen());
      expect(find.text(ar.get('sjOffer_ramadan')), findsOneWidget);
      await tap(t, 'sjStart');
      await tap(t, 'sjPace_daily');
      await tap(t, 'sjShelf');
      expect(c.read(seasonJarProvider).jars.single.pace, JarPace.daily);
      expect(find.text(ar.fmt('sjComes', {'n': 5})), findsOneWidget);
      expect(find.text(ar.get('sjEnough')), findsNothing, reason: 'Ramadan has its night');
      await tap(t, 'sjPut');
      expect(c.read(roomSeasonProvider), (season: Season.ramadan, bits: 1));
      expect(find.text(ar.get('sjIn_ramadan')), findsOneWidget);
      await tap(t, 'sjRub');
      expect(c.read(seasonJarProvider).jars.single.count, 0);
      await close(t);
    });

    testWidgets('a no leaves the ideas as they were, with a quiet way to a season', (t) async {
      final c = await open(t, home: const HouseJarScreen());
      await tap(t, 'sjNotNow');
      expect(find.text(ar.get('jarTitle')), findsOneWidget);
      await tap(t, 'sjMore');
      for (final s in Season.values) {
        expect(find.text(s == Season.ramadan ? ar.get('sjRamadan') : ar.get('sjJar_${s.name}')), findsOneWidget);
      }
      await tap(t, 'sjJar_own');
      await tap(t, 'sjShelf');
      expect(c.read(seasonJarProvider).jars, isEmpty, reason: 'it needs a name first');
      await t.enterText(find.byType(TextField), 'عمرة سوا');
      await wait(t, 2);
      await tap(t, 'sjShelf');
      expect(find.text('عمرة سوا'), findsWidgets);
      await close(t);
    });

    testWidgets('the ideas stay a touch away, and the jar is back tomorrow', (t) async {
      keep(jar(Season.ramadan, marks: 1));
      final c = await open(t, home: const HouseJarScreen());
      await tap(t, 'sjIdeas');
      expect(find.text(ar.get('jarWrite')), findsOneWidget);
      await tap(t, 'sjJar_ramadan');
      expect(find.text(ar.get('sjIn_ramadan')), findsOneWidget);
      c.read(jarViewProvider.notifier).state = const JarView(page: JarPageOf.ideas, day: '2027-01-01');
      await wait(t, 2);
      expect(find.text(ar.get('jarWrite')), findsNothing);
      await close(t);
    });

    testWidgets('after a while away it says welcome, and nothing of what was missed', (t) async {
      keep(jar(Season.ramadan, marks: 4));
      await open(t, at: DateTime(2027, 1, 24, 15), home: const HouseJarScreen());
      expect(find.text(ar.get('sjHello_ramadan')), findsOneWidget);
      expect(find.byWidgetPredicate((w) => w is Text && RegExp(r'[0-9٠-٩]').hasMatch(w.data ?? '')), findsNothing);
      await close(t);
    });

    testWidgets('the sheep: enough, still putting in, and opened', (t) async {
      keep(jar(Season.adha, marks: 3));
      final c = await open(t, at: DateTime(2027, 1, 6, 15), home: const HouseJarScreen());
      await tap(t, 'sjEnough');
      expect(find.text(ar.get('sjFull_adha')), findsOneWidget);
      await tap(t, 'sjStill');
      expect(c.read(shownJarProvider)!.stage, JarStage.filling);
      await tap(t, 'sjEnough');
      await tap(t, 'sjUsed');
      expect(c.read(shownJarProvider)!.stage, JarStage.given);
      expect(c.read(roomSeasonProvider), isNull, reason: 'the shelf has its cups back');
      await close(t);
    });

    testWidgets('a child is not asked to begin one', (t) async {
      await open(t, role: UserRole.child, home: const HouseJarScreen());
      expect(find.text(ar.get('sjOffer_ramadan')), findsNothing);
      expect(find.text(ar.get('jarWrite')), findsOneWidget);
      await close(t);
    });
  });

  group('the night of Ramadan', () {
    testWidgets('starts at sunset', (t) async {
      keep(jar(Season.ramadan, marks: 9));
      var c = await open(t, at: DateTime(2027, 2, 7, 15));
      expect(c.read(shownJarProvider)!.stage, JarStage.filling);
      await close(t);
      RoomHome.opened = false;
      c = await open(t, at: DateTime(2027, 2, 7, 19));
      expect((c.read(shownJarProvider)!.stage, c.read(ramadanNightProvider)), (JarStage.night, true));
      await close(t);
    });

    testWidgets('they open it, choose together and tick it', (t) async {
      keep(jar(Season.ramadan, marks: 9));
      final c = await open(t, at: DateTime(2027, 2, 7, 19), home: const HouseJarScreen());
      expect(c.read(jarOnTableProvider), (season: Season.ramadan, bits: 9, open: false));
      await tap(t, 'sjOpen');
      expect(c.read(jarOnTableProvider)!.open, isTrue);
      expect(find.text(ar.get('sjGiven')), findsNothing, reason: 'nobody is chosen yet');
      await tap(t, 'sjTo_known');
      await tap(t, 'sjTo_other');
      await t.enterText(find.byType(TextField), 'جيراننا');
      await wait(t, 2);
      await tap(t, 'sjGiven');
      expect((c.read(shownJarProvider)!.stage, c.read(shownJarProvider)!.jar.to), (JarStage.given, 'جيراننا'));
      expect(find.text('جيراننا'), findsOneWidget);
      await tap(t, 'sjGiven');
      expect(c.read(shownJarProvider)!.stage, JarStage.open, reason: 'a tick can be taken back');
      await close(t);
    });

    testWidgets('not seen yet: it waits, and asks for nothing the same night', (t) async {
      keep(jar(Season.ramadan, marks: 9));
      final c = await open(t, at: DateTime(2027, 2, 7, 19), home: const HouseJarScreen());
      await tap(t, 'sjTomorrow');
      expect(find.text(ar.get('jarTitle')), findsOneWidget);
      expect(c.read(jarOnTableProvider), isNull);
      expect(c.read(shownJarProvider)!.stage, JarStage.night);
      await close(t);
    });
  });

  group('in the rooms', () {
    testWidgets('a touch on it opens its page, and on the night the family sits round it', (t) async {
      for (final (at, table) in [(DateTime(2027, 1, 12, 15), false), (DateTime(2027, 2, 7, 19), true)]) {
        RoomHome.opened = false;
        keep(jar(Season.ramadan, marks: 9));
        final c = await open(t, at: at), own = c.read(roomOwnProvider), around = c.read(ambienceProvider);
        expect(own.season, (season: Season.ramadan, bits: 9));
        final scene = find.byWidgetPredicate((w) => w is SizedBox && w.width == roomSize.width && w.height == roomSize.height).first;
        t.widget<GestureDetector>(find.descendant(of: scene, matching: find.byType(GestureDetector)).first).onTapUp!(TapUpDetails(kind: PointerDeviceKind.touch, localPosition: roomSeasonJar(around, own) - const Offset(0, 12)));
        await wait(t);
        expect(find.text(ar.get(table ? 'sjNight' : 'sjPut')), findsOneWidget, reason: '$at');
        expect(find.byType(GamiyaScene), table ? findsOneWidget : findsNothing);
        await close(t);
      }
    });

    testWidgets('the child puts a lantern in, once a day', (t) async {
      keep(jar(Season.ramadan, marks: 2));
      final c = await open(t, at: DateTime(2027, 1, 12, 15), role: UserRole.child);
      void touch() => t.state<KidRoomScreenState>(find.byType(KidRoomScreen)).touch((place: KidPlace.seasonJar, at: 0));
      touch();
      await wait(t);
      await t.tap(find.text(kidSeasonLit.ar));
      await wait(t);
      expect(c.read(seasonJarProvider).jars.single.count, 3);
      touch();
      await wait(t);
      expect(find.text(kidSeasonLit.ar), findsNothing);
      expect(c.read(seasonJarProvider).jars.single.count, 3);
      await close(t);
    });
  });

  group('a word on the day\'s page', () {
    Future<ProviderContainer> dayPage(WidgetTester t, DateTime at) async {
      final c = await open(t, at: at);
      await t.tap(find.bySemanticsLabel(RegExp(r'^يومي$')).first, warnIfMissed: false);
      await wait(t);
      await t.dragFrom(const Offset(195, 700), const Offset(0, -300));
      await wait(t, 2);
      return c;
    }

    testWidgets('on Fridays, for those who chose them, until it is answered', (t) async {
      final said = ar.fmt('sjFriday', {'j': ar.get('sjJar_ramadan')});
      keep(jar(Season.ramadan, marks: 1, pace: JarPace.friday));
      final c = await dayPage(t, DateTime(2027, 1, 8, 15));
      expect(find.bySemanticsLabel(said), findsWidgets);
      await t.ensureVisible(find.text(ar.get('sjPut')).first);
      await t.tap(find.text(ar.get('sjPut')).first);
      await wait(t);
      expect(c.read(seasonJarProvider).jars.single.count, 2);
      expect(find.bySemanticsLabel(said), findsNothing);
      await close(t);
      for (final (at, pace) in [(DateTime(2027, 1, 9, 15), JarPace.friday), (DateTime(2027, 1, 8, 15), JarPace.daily)]) {
        RoomHome.opened = false;
        keep(jar(Season.ramadan, marks: 1, pace: pace));
        await dayPage(t, at);
        expect(find.bySemanticsLabel(said), findsNothing, reason: '$at $pace');
        await close(t);
      }
    });

    testWidgets('on the night itself, and later means later', (t) async {
      keep(jar(Season.ramadan, marks: 1));
      await dayPage(t, DateTime(2027, 2, 7, 19));
      expect(find.bySemanticsLabel(ar.get('sjNightSay')), findsWidgets);
      await t.ensureVisible(find.text(ar.get('sjLater')).first);
      await t.tap(find.text(ar.get('sjLater')).first);
      await wait(t);
      expect(find.bySemanticsLabel(ar.get('sjNightSay')), findsNothing);
      await close(t);
    });
  });

  group('fits', () {
    for (final (size, text, lang, role) in [
      (const Size(320, 568), 1.0, 'ar', UserRole.adultFemale),
      (const Size(360, 720), 1.6, 'ar', UserRole.adultMale),
      (const Size(390, 844), 1.0, 'en', UserRole.adultMale),
      (const Size(320, 568), 1.6, 'en', UserRole.adultMale),
    ]) {
      testWidgets('$size x$text $lang', (t) async {
        final c = await open(t, size: size, text: text, lang: lang, role: role, at: DateTime(2027, 1, 20, 15), home: const HouseJarScreen()), n = c.read(seasonJarProvider.notifier);
        void view(JarView v) => c.read(jarViewProvider.notifier).state = v;
        for (final v in [const JarView(page: JarPageOf.pick), for (final s in Season.values) JarView(page: JarPageOf.start, season: s), const JarView()]) {
          view(v);
          await wait(t, 2);
          expect(t.takeException(), isNull, reason: '${v.page} ${v.season}');
        }
        for (final s in Season.values) {
          n.start(s, JarPace.daily, DateTime(2027, 1, 2), name: 'اسم طويل شوية يا جماعة');
          final id = n.state.jars.last.id;
          for (final step in [() {}, () => n.put(id, DateTime(2027, 1, 20), true), () => n.full(id, DateTime(2027, 1, 20)), () => n.open(id, DateTime(2027, 1, 20)), () => n.choose(id, 'كلام طويل ' * 4), () => n.give(id, DateTime(2027, 1, 20))]) {
            step();
            await wait(t, 2);
            expect(t.takeException(), isNull, reason: '$s ${c.read(shownJarProvider)!.stage}');
          }
        }
        await close(t);
      });
    }
  });
}
