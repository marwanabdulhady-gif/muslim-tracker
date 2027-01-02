import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/house_jar.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/data/kid_lines.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/room_own.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/athar_provider.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/house_jar_screen.dart';
import 'package:muslim_leader/screens/kid_room.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/account_deletion.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/family/house_jar.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart';
import 'package:muslim_leader/widgets/kid/kid_scene.dart';
import 'package:muslim_leader/widgets/room/athar_line.dart';
import 'package:muslim_leader/widgets/room/page_marks.dart' show Handwritten;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_backup_test.dart' show FakeRemote;
import 'helpers/test_helper.dart';

void main() {
  final day = DateTime(2027, 1, 2), today = dayKey(day), ar = AppLocalizations(const Locale('ar'));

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

  group('the day\'s trace', () {
    test('several can be left in a day, and are kept on the phone', () {
      final n = AtharNotifier('u')
        ..toggle(today, Athar.show)
        ..toggle(today, Athar.dhikr)
        ..toggle(today, Athar.show);
      expect(n.state, {today: {Athar.dhikr}});
      expect(AtharNotifier('u').state, n.state);
      expect(AtharNotifier('other').state, isEmpty, reason: 'each account has its own');
      n.toggle(today, Athar.dhikr);
      expect(AtharNotifier('u').state, isEmpty, reason: 'a day with nothing leaves nothing behind');
    });

    test('what is broken or from later is passed over', () {
      Hive.box('settings').put(AtharNotifier.keyFor('u'), {today: ['show', 'gone', 3], 'x': 'y'});
      expect(AtharNotifier('u').state, {today: {Athar.show}});
    });
  });

  group('the jar', () {
    HouseJarNotifier jar() => HouseJarNotifier(chance: math.Random(3));
    List<String> texts(HouseJar j) => [for (final i in j.ideas) i.text]..sort();

    test('a paper is drawn, another comes instead, and none is lost', () {
      final n = jar();
      for (final t in const ['a', 'b', 'c']) {
        n.write(' $t ', by: ' x ');
        n.state = HouseJar(ideas: [...n.state.ideas.take(n.state.ideas.length - 1), JarIdea(id: t, text: n.state.ideas.last.text, by: n.state.ideas.last.by)]);
      }
      expect(n.state.ideas.first.by, 'x');
      var was = '';
      for (var i = 0; i < 20; i++) {
        n.draw('2027-01');
        final out = n.state.out('2027-01')!.idea.text;
        expect(out, isNot(was));
        expect([...texts(n.state), out]..sort(), ['a', 'b', 'c']);
        was = out;
      }
      n.putBack();
      expect(texts(n.state), ['a', 'b', 'c']);
      expect(n.state.paper, isNull);
    });

    test('a paper that was kept waits into the next month; one that was done makes room', () {
      final n = jar()..write('a');
      n
        ..draw('2027-01')
        ..keep('2027-01')
        ..write('b')
        ..draw('2027-01');
      expect(n.state.out('2027-02')!.idea.text, 'a', reason: 'nobody draws over a paper that was kept');
      n.done(true, '2027-02');
      expect(n.state.out('2027-02')!.done, isTrue);
      expect(n.state.past('2027-02'), isEmpty);
      n.putBack();
      expect(n.state.paper, isNotNull, reason: 'what was done is not put back');
      expect(n.state.out('2027-03'), isNull);
      expect(n.state.past('2027-03').single.idea.text, 'a');
      n.draw('2027-03');
      expect(n.state.out('2027-03')!.idea.text, 'b');
      expect(n.state.past('2027-03').single.month, '2027-02');
      final back = n.forget(n.state.past('2027-03').single);
      expect(n.state.past('2027-03'), isEmpty);
      back();
      expect(HouseJarNotifier().state.past('2027-03').single.idea.text, 'a', reason: 'and it is all kept');
    });

    test('an empty jar gives nothing, and broken data is an empty jar', () {
      expect((jar()..draw('2027-01')).state.paper, isNull);
      Hive.box('user_docs').put('guest_houseJar', jsonEncode({'updatedAt': '2027-01-01', 'data': {'ideas': [1, {'id': 'x'}], 'paper': {'idea': {'id': 'x', 'text': 'x'}, 'month': 'gone'}, 'memories': null}}));
      expect((jar().state.ideas.length, jar().state.paper), (0, null));
    });

    test('the papers are counted as they are said', () {
      expect([for (final n in const [0, 1, 2, 3, 10, 11]) jarCount(ar, n)], [ar.get('jarCount0'), ar.get('jarCount1'), ar.get('jarCount2'), 'جواه 3 ورقات مطبّقة.', 'جواه 10 ورقات مطبّقة.', 'جواه 11 ورقة مطبّقة.']);
    });
  });

  test('the trace stays on this phone; both go with the account that is deleted, and only its own', () async {
    final settings = Hive.box('settings'), docs = Hive.box('user_docs');
    expect(CloudBackup.isBackedUp(AtharNotifier.keyFor('me')), isFalse);
    await settings.putAll({AtharNotifier.keyFor('me'): {}, AtharNotifier.keyFor('other'): {}});
    await docs.putAll({'me_houseJar': '{}', 'other_houseJar': '{}'});
    await wipePhoneData('me');
    expect(settings.keys.toSet(), {'locale', AtharNotifier.keyFor('other')});
    expect(docs.keys, ['other_houseJar']);
  });

  group('the jar is saved with the account', () {
    Future<void> docs(String key, Object? v) => Hive.box('user_docs').put(key, v);
    Map<String, dynamic> kept() => jsonDecode(Hive.box('user_docs').get('guest_houseJar') as String) as Map<String, dynamic>;

    test('and comes back after a fresh install', () async {
      final n = HouseJarNotifier(chance: math.Random(1))
        ..write('a', by: 'x')
        ..draw('2026-12')
        ..keep('2026-12')
        ..done(true, '2026-12')
        ..write('b')
        ..draw('2027-01')
        ..keep('2027-01')
        ..write('c', by: 'y');
      final cloud = FakeRemote();
      await docs('me_houseJar', jsonEncode(kept()));
      await CloudBackup('me', cloud).sync();
      expect(cloud.docRows.keys, contains('houseJar'));

      await Hive.box('settings').clear();
      await Hive.box('user_docs').clear();
      expect(HouseJarNotifier().state.ideas, isEmpty, reason: 'a new phone');
      await CloudBackup('me', cloud).sync();
      await docs('guest_houseJar', Hive.box('user_docs').get('me_houseJar'));
      final back = HouseJarNotifier();
      expect(back.encode(back.state), n.encode(n.state));
      expect((back.state.ideas.single.by, back.state.paper!.idea.text, back.state.memories.single.idea.text), ('y', 'b', 'a'));
    });

    test('two phones combined: a paper is never twice', () {
      final n = HouseJarNotifier()..write('a');
      final older = n.encode(n.state);
      n.draw('2027-01');
      final out = n.encode(n.state);
      final j = n.decode(mergeDocs(out, older));
      expect((j.ideas.length, j.paper!.idea.text), (0, 'a'));
      n
        ..keep('2027-01')
        ..done(true, '2027-01')
        ..write('b')
        ..draw('2027-02');
      final later = n.decode(mergeDocs(n.encode(n.state), older));
      expect((later.ideas.length, later.paper!.idea.text, later.memories.single.idea.text), (0, 'b', 'a'));
    });
  });

  Future<void> wait(WidgetTester t, [int n = 5]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  Future<ProviderContainer> open(WidgetTester t, {DateTime? at, DateTime? shows, UserRole role = UserRole.adultMale, Size size = const Size(390, 844), double text = 1, String lang = 'ar', Widget? home}) async {
    final now = at ?? DateTime(2027, 1, 2, 15, 50);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Hive.box('settings').putAll({'userRole': role.index, 'locale': lang, 'companionName': 'مروان'});
    // the jar of ideas by itself: no to the seasons of this year
    Hive.box('user_docs').put('guest_seasonJar', jsonEncode({'updatedAt': '2027-01-01', 'data': {'skip': {'ramadan-1448': true}}}));
    await t.pumpWidget(ProviderScope(
      overrides: [
        ...clockAt(now),
        currentDateProvider.overrideWith((ref) => shows ?? now),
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

  Future<void> tap(WidgetTester t, String word) async {
    final it = find.text(word);
    await Scrollable.ensureVisible(t.element(it.first), alignment: 0.5);
    await wait(t, 1);
    await t.tap(it.first);
    await wait(t, 2);
  }

  Widget inPage(Widget child) => Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(12), child: child)));
  Finder head(String words) => find.descendant(of: find.byType(AtharLine), matching: find.text(words));

  group('on the day\'s page', () {
    testWidgets('one line; a tap opens the four, and the one chosen is written', (t) async {
      final c = await open(t);
      await t.tap(find.bySemanticsLabel(RegExp(r'^يومي$')).first);
      await wait(t);
      expect(head(ar.get('atharToday')), findsOneWidget);
      expect(head(ar.get('athar_show')), findsNothing);
      await t.dragFrom(const Offset(195, 700), const Offset(0, -300)); // the notebook comes up first
      await wait(t, 2);
      await tap(t, ar.get('atharToday'));
      await tap(t, ar.get('athar_show'));
      expect(c.read(atharProvider), {today: {Athar.show}});
      expect(head(ar.get('athar_show')), findsOneWidget, reason: 'it closes on what was left');
      expect(t.widget<Handwritten>(find.descendant(of: find.byType(AtharLine), matching: find.byType(Handwritten))).text, ar.get('atharThanks'));
      await t.tap(head(ar.get('athar_show')));
      await wait(t, 2);
      await t.tap(head(ar.get('athar_dhikr')));
      await wait(t, 2);
      expect(head('${ar.get('athar_show')}، ${ar.get('athar_dhikr')}'), findsOneWidget);
      await close(t);
    });

    testWidgets('what the habits and the people\'s page know is there, and is taken back there', (t) async {
      final c = await open(t, home: inPage(const AtharLine()));
      c.read(dailyEntryProvider.notifier).updateRoleTask('habit:charity', true);
      c.read(relativesProvider.notifier).mark(today, 'aunt', TieWay.values.first);
      await wait(t, 1);
      expect(c.read(atharKnownProvider), {Athar.money, Athar.ask});
      final both = '${ar.get('athar_money')}، ${ar.get('athar_ask')}';
      expect(head(both), findsOneWidget);
      await tap(t, both);
      await tap(t, ar.get('athar_money'));
      expect(find.text(ar.get('atharFrom_money')), findsOneWidget);
      expect(c.read(atharProvider), isEmpty);
      expect(c.read(dailyEntryProvider).roleSpecificTasks['habit:charity'], isTrue, reason: 'nothing here touches what is backed up');
      await close(t);
    });

    testWidgets('a day gone by has its own', (t) async {
      final c = await open(t, shows: DateTime(2027, 1, 1), home: inPage(const AtharLine()));
      await tap(t, ar.get('atharTitle'));
      await tap(t, ar.get('athar_ask'));
      expect(c.read(atharProvider), {'2027-01-01': {Athar.ask}});
      await close(t);
    });
  });

  group('the jar\'s page', () {
    testWidgets('an idea is written, drawn, kept and done', (t) async {
      final c = await open(t, home: inPage(const HouseJarPage()));
      expect(find.text(ar.get('jarDraw')), findsNothing, reason: 'nothing to draw yet');
      await tap(t, ar.get('jarWrite'));
      await tap(t, ar.get('jarFold'));
      expect(find.text(ar.get('jarSheet')), findsOneWidget, reason: 'an empty paper isn\'t folded');
      await t.enterText(find.byType(TextField).first, 'نزور تيتة');
      await t.enterText(find.byType(TextField).last, 'ليلى');
      await wait(t, 1);
      await tap(t, ar.get('jarFold'));
      expect((c.read(houseJarProvider).ideas.single.text, c.read(houseJarProvider).ideas.single.by), ('نزور تيتة', 'ليلى'));
      expect(find.text(ar.get('jarCount1')), findsOneWidget);
      await wait(t, 24);
      await tap(t, ar.get('jarDraw'));
      expect(find.text('طلعت ورقة ليلى'), findsOneWidget);
      expect(find.text(ar.get('jarAnother')), findsNothing, reason: 'it was the only one');
      await tap(t, 'دي بتاعة يناير');
      expect(find.text('خير يناير'), findsOneWidget);
      await tap(t, ar.get('jarDone'));
      expect(c.read(houseJarProvider).paper!.done, isTrue);
      expect(find.text(ar.get('jarThanks')), findsOneWidget);
      await close(t);
    });

    testWidgets('next month the jar is back, with what was done under it', (t) async {
      HouseJarNotifier()
        ..write('نزور تيتة')
        ..draw('2026-12')
        ..keep('2026-12')
        ..done(true, '2026-12');
      final c = await open(t, home: inPage(const HouseJarPage()));
      expect(find.text(ar.get('jarTitle')), findsOneWidget);
      expect(find.text('ديسمبر: نزور تيتة'), findsOneWidget);
      await t.tap(find.bySemanticsLabel('${ar.get('talkRub')}: نزور تيتة'));
      await wait(t, 2);
      expect(c.read(houseJarProvider).past('2027-01'), isEmpty);
      await close(t);
    });
  });

  group('in the rooms', () {
    testWidgets('a touch on the jar opens its page, on the shelf and on the counter', (t) async {
      for (final at in [DateTime(2027, 1, 2, 15, 50), DateTime(2027, 2, 20, 15, 50)]) {
        RoomHome.opened = false;
        final c = await open(t, at: at);
        final own = c.read(roomOwnProvider), around = c.read(ambienceProvider);
        expect(shelfIsUp(around, own), at.month == 1, reason: 'in Ramadan something else hangs there');
        final scene = find.byWidgetPredicate((w) => w is SizedBox && w.width == roomSize.width && w.height == roomSize.height).first;
        final box = t.renderObject<RenderBox>(scene);
        t.widget<GestureDetector>(find.descendant(of: scene, matching: find.byType(GestureDetector)).first).onTapUp!(TapUpDetails(kind: PointerDeviceKind.touch, localPosition: roomJar(around, own) - const Offset(0, 8)));
        expect(box.size, roomSize);
        await wait(t);
        expect(find.byType(HouseJarPage), findsOneWidget, reason: '$at');
        await close(t);
      }
    });

    testWidgets('the child\'s room has it, and its page opens from there', (t) async {
      final c = await open(t, role: UserRole.child);
      c.read(houseJarProvider.notifier).write('a');
      await wait(t, 2);
      t.state<KidRoomScreenState>(find.byType(KidRoomScreen)).touch((place: KidPlace.jar, at: 0));
      await wait(t);
      await t.tap(find.text(kidJarOpen.ar));
      await wait(t);
      expect(find.byType(HouseJarScreen), findsOneWidget);
      expect(find.text(ar.get('jarCount1')), findsOneWidget);
      await close(t);
    });
  });

  group('fits', () {
    for (final (size, text, lang, role) in [
      (const Size(320, 568), 1.0, 'ar', UserRole.adultFemale),
      (const Size(360, 720), 1.6, 'ar', UserRole.adultMale),
      (const Size(390, 844), 1.0, 'en', UserRole.adultMale),
      (const Size(320, 568), 1.6, 'en', UserRole.child),
    ]) {
      testWidgets('$size x$text $lang', (t) async {
        final l10n = AppLocalizations(Locale(lang));
        await open(t, size: size, text: text, lang: lang, role: role, home: inPage(const AtharLine()));
        await tap(t, l10n.get('atharToday'));
        expect(t.takeException(), isNull);
        await close(t);
        final c = await open(t, size: size, text: text, lang: lang, role: role, home: const HouseJarScreen()), jar = c.read(houseJarProvider.notifier);
        await t.tap(find.byWidgetPredicate((w) => w is Text && w.data == l10n.get('jarWrite', her: role == UserRole.adultFemale)).first, warnIfMissed: false);
        await wait(t, 2);
        expect(t.takeException(), isNull);
        jar
          ..write('${'كلمة طويلة ' * 10}آخرها', by: 'اسم طويل جدا جدا يا جماعة')
          ..draw('2027-01')
          ..write('b');
        await wait(t, 2);
        expect(t.takeException(), isNull);
        jar
          ..keep('2027-01')
          ..done(true, '2026-12')
          ..draw('2027-01');
        await wait(t, 2);
        await close(t);
      });
    }
  });
}
