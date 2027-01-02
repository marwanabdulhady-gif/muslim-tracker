import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/data/docs/house.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/data/family/presence.dart';
import 'package:muslim_leader/data/halaqa.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/room_look.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/library_room_provider.dart';
import 'package:muslim_leader/providers/majlis_provider.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/mosque_screen.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/paper_sounds.dart' show paperRoutes;
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/figures.dart' show FigureStyle;
import 'package:muslim_leader/widgets/illustrations/room.dart' show Mosque;
import 'package:muslim_leader/widgets/quran/halaqa_room.dart';
import 'package:muslim_leader/widgets/room/majlis.dart';
import 'package:muslim_leader/widgets/room/room_door.dart';
import 'package:muslim_leader/widgets/room/whole_house.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

class _Here implements FamilyPresence {
  final Set<String> who;
  final asked = <bool>[];
  _Here(this.who);
  @override
  Stream<Set<String>> here(String familyId, {required bool seen}) {
    asked.add(seen);
    return Stream.value(who);
  }
}

Cheer _cheer(String id, String from, String emoji, String says) => Cheer(id: id, fromUser: from, toUser: 'me', emoji: emoji, message: says, seen: false, at: DateTime(2027));

MemoryFamilyBackend _family() => MemoryFamilyBackend(
      family: const FamilyGroup(id: 'f', name: 'Home', code: 'ABCDEF', createdBy: 'me'),
      people: const [FamilyMember(userId: 'me', name: 'Marwan', avatar: '🧔'), FamilyMember(userId: 'd', name: 'Dad', avatar: '👴'), FamilyMember(userId: 'm', name: 'Mum', avatar: '🧕')],
      cheers: [_cheer('1', 'm', teaEmoji, 'Tea is ready'), _cheer('2', 'd', '🤍', 'Pray for me'), _cheer('3', 'gone', teaEmoji, 'From someone who left')],
    )..shared = const SharedKhatma(round: 3, parts: {1: KhatmaPart(juz: 1, taker: 'me', done: true), 2: KhatmaPart(juz: 2, taker: 'me')});

void main() {
  final l10n = AppLocalizations(const Locale('en'));
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
    await openTestBoxes();
  });
  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
    Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99, 'roomLook': 'reef', 'mushafPage': 5});
    RoomHome.opened = false;
  });
  tearDownAll(Hive.close);

  test('the house is a document of its own, and a library never gets smaller', () {
    final h = HouseNotifier();
    expect(h.state.seen, isFalse, reason: 'nobody sees you until you say so');
    h.grow(2);
    h.grow(0);
    h.sitIn('ahmad');
    h.sawKhatmas(4);
    h.beSeen(true);
    final again = HouseNotifier().state;
    expect((again.grown, again.mosque, again.khatmas, again.seen), (2, 'ahmad', 4, true));
    expect(Hive.box('user_docs').keys.where((k) => '$k'.endsWith('house')), hasLength(1));
    expect(h.decode({'grown': 99, 'later': 'x'}).grown, 2, reason: 'what a newer app wrote is read without falling over');
  });

  test('the sitting room is made of the family as it is', () async {
    final c = ProviderContainer(overrides: [familyBackendProvider.overrideWithValue(_family()), familyPresenceProvider.overrideWithValue(_Here({'d', 'stranger'}))]);
    addTearDown(c.dispose);
    c.listen(majlisProvider, (_, __) {});
    for (var i = 0; i < 5; i++) {
      await Future<void>.delayed(Duration.zero);
    }
    final m = c.read(majlisProvider);
    expect([for (final s in m.seats) s?.name], ['Dad', null, null, null], reason: 'only those of the family, and only who is here');
    expect((m.teaFrom, m.letterFrom), ('Mum', 'Dad'));
    expect(m.khatmas, 2);
    expect(m.fresh, isFalse, reason: 'old flowers are not news');
    c.read(houseProvider.notifier).sawKhatmas(1);
    expect(c.read(majlisProvider).fresh, isTrue);
  });

  test('no family, no presence asked for', () async {
    final here = _Here({'d'});
    final c = ProviderContainer(overrides: [familyBackendProvider.overrideWithValue(MemoryFamilyBackend()), familyPresenceProvider.overrideWithValue(here)]);
    addTearDown(c.dispose);
    c.listen(majlisProvider, (_, __) {});
    await Future<void>.delayed(Duration.zero);
    expect(c.read(majlisProvider).family, isFalse);
    expect(here.asked, isEmpty);
    expect(majlisLive, isFalse, reason: 'until the server has its rules');
  });

  group('walking through it', () {
    final asr = PrayerSchedule.of(cityById(null), DateTime.now()).asr.add(const Duration(minutes: 10));

    Future<ProviderContainer> open(WidgetTester tester, {MemoryFamilyBackend? family, UserRole role = UserRole.adultMale, Size size = const Size(390, 844), double text = 1, String lang = 'en'}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Hive.box('settings').put('userRole', role.index);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...clockAt(asr),
          nextStepsProvider.overrideWith((ref) => const []),
          familyBackendProvider.overrideWithValue(family ?? MemoryFamilyBackend()),
          halaqaBackendProvider.overrideWithValue(MemoryHalaqa({5: 7, 9: 2})),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          navigatorObservers: [paperRoutes],
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
          home: const HomeShell(),
        ),
      ));
      for (var i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      return ProviderScope.containerOf(tester.element(find.byType(HomeShell)));
    }

    Future<void> wait(WidgetTester tester, [int halves = 5]) async {
      for (var i = 0; i < halves; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    /// Out of the room, and the house opened, unless it's only seen from [outside].
    Future<void> far(WidgetTester tester, {String lang = 'en', bool outside = false}) async {
      await tester.tap(find.byType(SmallHouse));
      await wait(tester);
      final door = find.bySemanticsLabel(RegExp('^${AppLocalizations(Locale(lang)).get('houseOpen')}'));
      if (outside || door.evaluate().isEmpty) return;
      await tester.tap(door.last);
      await wait(tester);
    }

    Future<void> to(WidgetTester tester, String key, {String lang = 'en'}) async {
      if (const {'roomLibrary', 'roomMajlis', 'roomMosque'}.contains(key)) {
        await far(tester, lang: lang);
        expect(find.byType(WholeHouse), findsOneWidget);
        await tester.tap(find.bySemanticsLabel(RegExp('^${AppLocalizations(Locale(lang)).get(key)}')).last);
        await wait(tester);
        expect(find.byType(WholeHouse), findsNothing, reason: key);
        return;
      }
      await tester.tap(find.bySemanticsLabel(AppLocalizations(Locale(lang)).get(key)).last);
      await wait(tester);
    }

    Future<void> word(WidgetTester tester, String says) async {
      await tester.tap(find.text(says).last, warnIfMissed: false);
      await wait(tester);
    }

    Future<void> back(WidgetTester tester) async {
      await tester.tap(find.byType(RoomDoor).last);
      await wait(tester);
    }

    Future<void> close(WidgetTester tester) async {
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    }

    testWidgets('a door to each room, and the door back', (tester) async {
      final c = await open(tester);
      expect(c.read(roomLookChoiceProvider), RoomLook.reef);
      expect(find.byType(RoomDoor), findsNothing);
      expect(find.bySemanticsLabel(l10n.get('roomHouseFirst')), findsOneWidget, reason: 'the first time its name says what it does');
      await to(tester, 'roomLibrary');
      expect(c.read(hallOpenProvider), 'library');
      await back(tester);
      expect(c.read(hallOpenProvider), 'room');
      await to(tester, 'roomMajlis');
      expect(find.byType(MajlisRoom), findsOneWidget);
      expect(find.text(l10n.get('majStart')), findsWidgets, reason: 'with no family yet, the way to one');
      await back(tester);
      await to(tester, 'roomMosque');
      expect(find.byType(MosqueScreen), findsOneWidget);
      expect(find.text(l10n.get('mosqueAlone')), findsOneWidget);
      await back(tester);
      expect(find.byType(MosqueScreen), findsNothing);
      await close(tester);
    });

    testWidgets('from outside, the whole house: what is touched is walked into', (tester) async {
      final c = await open(tester, family: _family());
      await far(tester);
      expect(c.read(hallOpenProvider), 'house');
      expect(c.read(houseProvider).walked, isTrue);
      expect(find.text(l10n.fmt('majTea', {'name': 'Mum'})), findsOneWidget, reason: 'what waits is said under the room');
      // the phone's own back goes into your room
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.byType(WholeHouse), findsNothing);
      expect(c.read(hallOpenProvider), 'room');
      expect(find.bySemanticsLabel(l10n.get('roomHouse')), findsOneWidget);
      // a room is a place to touch, and not only its name
      await far(tester);
      await tester.tapAt(const Offset(315, 440));
      await wait(tester);
      expect(find.byType(MajlisRoom), findsOneWidget);
      expect(c.read(hallOpenProvider), 'majlis');
      await back(tester);
      // and the notebook still opens from there
      await far(tester);
      await tester.tap(find.bySemanticsLabel(l10n.get('deskDay')).last);
      await wait(tester);
      expect(find.byType(WholeHouse), findsNothing);
      await close(tester);
    });

    testWidgets('it is one house: a touch opens it where it stands, and another shuts it', (tester) async {
      Hive.box('settings').put('roomLook', 'hijaz');
      final c = await open(tester, family: _family());
      await far(tester, outside: true);
      expect(find.text(l10n.get('houseOpen')), findsOneWidget);
      expect(find.text(l10n.get('roomLibrary')), findsNothing, reason: 'the rooms are behind its walls');
      expect(find.text(l10n.fmt('majTea', {'name': 'Mum'})), findsOneWidget, reason: 'what waits is said from outside too');
      expect(c.read(roomLookProvider), RoomLook.hijaz, reason: 'the room inside is as it was');
      // the house itself is touched
      await tester.tapAt(const Offset(160, 300));
      await wait(tester);
      expect(find.text(l10n.get('roomLibrary')), findsOneWidget);
      expect(find.text(l10n.get('houseOpen')), findsNothing);
      // the one board shuts it again, and opens it
      await word(tester, l10n.get('houseShut'));
      expect(find.text(l10n.get('roomLibrary')), findsNothing);
      await word(tester, l10n.get('houseOpen'));
      expect(find.text(l10n.get('roomLibrary')), findsOneWidget);
      expect(c.read(hallOpenProvider), 'house');
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(c.read(hallOpenProvider), 'room');
      await close(tester);
    });

    testWidgets('a finger moves the eye: it glides, rests inside the room, and comes back', (tester) async {
      Offset at(String k) => tester.getCenter(find.text(l10n.get(k)).first);
      final c = await open(tester);
      final was = at('deskWindow');
      await tester.flingFrom(const Offset(200, 560), const Offset(90, 0), 700);
      await tester.pump();
      final let = at('deskWindow').dx;
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pump(const Duration(milliseconds: 60));
      expect(at('deskWindow').dx, greaterThan(let), reason: 'it goes on a little by itself');
      await wait(tester);
      final rest = at('deskWindow');
      await wait(tester, 2);
      expect((at('deskWindow') - rest).distance, lessThan(4), reason: 'and then it is still, but for a breath');
      expect(rest.dx - was.dx, greaterThan(40));
      // two touches where there is nothing
      await tester.tapAt(const Offset(40, 90));
      await tester.pump(const Duration(milliseconds: 60));
      await tester.tapAt(const Offset(40, 90));
      await wait(tester);
      expect((at('deskWindow') - was).distance, lessThan(8));
      // by an open page it goes back to what the page is about
      await to(tester, 'deskDay');
      await to(tester, 'deskNook_rug');
      expect(c.read(hallOpenProvider), isEmpty);
      await close(tester);
    });

    testWidgets('two fingers: nearer, and away out of the room', (tester) async {
      Future<void> pinch(double from, double to) async {
        const mid = Offset(190, 420);
        final a = await tester.startGesture(mid - Offset(from, 0), pointer: 7), b = await tester.startGesture(mid + Offset(from, 0), pointer: 8);
        for (var i = 1; i <= 8; i++) {
          final r = from + (to - from) * i / 8;
          await a.moveTo(mid - Offset(r, 0));
          await b.moveTo(mid + Offset(r, 0));
          await tester.pump(const Duration(milliseconds: 16));
        }
        await a.up();
        await b.up();
        await wait(tester);
      }

      final c = await open(tester);
      final wide = tester.getSize(find.byType(FittedBox).first);
      await pinch(40, 150);
      expect(c.read(hallOpenProvider), isNot('house'));
      expect(find.byType(WholeHouse), findsNothing);
      // from close by, two touches on a thing don't open it: they step back
      final near = tester.getCenter(find.text(l10n.get('deskWindow')).first);
      await tester.tapAt(const Offset(200, 480));
      await tester.pump(const Duration(milliseconds: 90));
      await tester.tapAt(const Offset(200, 480));
      await wait(tester);
      expect(tester.getCenter(find.text(l10n.get('deskWindow')).first), isNot(near));
      expect(c.read(hallOpenProvider), isNot('house'));
      expect(find.text(l10n.get('deskWindow')), findsOneWidget, reason: 'still in the room, with no page open');
      await pinch(150, 50);
      expect(find.byType(WholeHouse), findsOneWidget, reason: 'pinched away from, the eye steps back to the house: $wide');
      expect(find.text(l10n.get('roomLibrary')), findsOneWidget, reason: 'open in front, as it was just inside it');
      await pinch(150, 50);
      expect(find.text(l10n.get('houseOpen')), findsOneWidget, reason: 'and once more, it shuts');
      await close(tester);
    });

    testWidgets('with animations off nothing moves by itself', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue = const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await open(tester);
      Offset at() => tester.getCenter(find.text(l10n.get('deskWindow')).first);
      final was = at();
      await wait(tester, 6);
      expect(at(), was);
      await tester.flingFrom(const Offset(200, 560), const Offset(60, 0), 700);
      await tester.pump();
      final let = at();
      await wait(tester, 2);
      expect(at(), let, reason: 'it stays where the finger left it');
      await far(tester);
      expect(find.text(l10n.get('roomLibrary')), findsOneWidget);
      await close(tester);
    });

    testWidgets('a child keeps the room as it was', (tester) async {
      await open(tester, role: UserRole.child, family: _family());
      expect(find.byType(SmallHouse), findsNothing);
      await close(tester);
    });

    testWidgets('the library grows with what is in it, and stays grown', (tester) async {
      void shelves(int n) => Hive.box('user_docs').put(
          'guest_library',
          jsonEncode({
            'data': {
              'items': [
                for (var i = 0; i < n; i++) {'id': 'b$i', 'type': 'book', 'title': 'Book $i', 'author': '', 'total': 100, 'color': 1, 'createdAt': '2026-12-01T00:00:00.000', 'log': <String, int>{}}
              ]
            },
            'updatedAt': '2026-12-01T00:00:00.000'
          }));
      shelves(14);
      final c = await open(tester);
      await to(tester, 'roomLibrary');
      expect(c.read(houseProvider).grown, 2);
      // a cover on the shelf is touched: its own card comes up
      await tester.tapAt(const Offset(200, 235));
      await wait(tester);
      expect(c.read(libraryPickProvider), startsWith('b'));
      expect(c.read(hallOpenProvider), isEmpty);
      await close(tester);
      shelves(1);
      RoomHome.opened = false;
      final d = await open(tester);
      expect(d.read(libraryPlacesProvider).grown, 2);
      await close(tester);
    });

    testWidgets('tea left for you is taken, and a glass goes back', (tester) async {
      final family = _family();
      await open(tester, family: family);
      await to(tester, 'roomMajlis');
      final tea = l10n.fmt('majTea', {'name': 'Mum'});
      await word(tester, tea);
      expect(find.text('Tea is ready'), findsOneWidget);
      await word(tester, l10n.fmt('majTeaBack', {'name': 'Mum'}));
      expect(family.cheers.first.seen, isTrue);
      expect((family.cheers.last.toUser, family.cheers.last.emoji), ('m', teaEmoji));
      expect(find.text(tea), findsNothing);
      expect(find.text(l10n.fmt('majLetter', {'name': 'Dad'})), findsWidgets, reason: 'the letter still waits');
      await word(tester, l10n.fmt('majLetter', {'name': 'Dad'}));
      await to(tester, 'close');
      await back(tester);
      await to(tester, 'roomMajlis');
      expect(find.text('Pray for me'), findsNothing, reason: 'what was open is not open on coming back');
      await close(tester);
    });

    for (final (role, mine, other) in [(UserRole.adultMale, FigureStyle.man, FigureStyle.woman), (UserRole.adultFemale, FigureStyle.woman, FigureStyle.man)]) {
      testWidgets('in the mosque ${role.name} sits with their own, and with no names', (tester) async {
        final c = await open(tester, role: role, family: _family());
        await to(tester, 'roomMosque');
        await word(tester, l10n.get('mosqueWorld'));
        await wait(tester, 8);
        final people = tester.widget<HalaqaRoomScene>(find.byType(HalaqaRoomScene).last).people;
        expect(people, hasLength(8));
        expect(people.map((p) => p.style).toSet(), {mine});
        expect(people.every((p) => p.label == null), isTrue);
        expect(people.any((p) => p.style == other), isFalse);
        // the next mosque is remembered
        await to(tester, 'mosqueAfter');
        expect(c.read(houseProvider).mosque, Mosque.values[1].name);
        await back(tester);
        await close(tester);
      });
    }

    for (final (lang, size, text) in [('ar', const Size(320, 568), 1.3), ('en', const Size(360, 640), 1.3), ('ar', const Size(820, 1180), 1.0)]) {
      testWidgets('nothing runs over its edge: $lang ${size.width.toInt()} ×$text', (tester) async {
        await open(tester, lang: lang, size: size, text: text, family: _family());
        for (final k in ['roomLibrary', 'roomMajlis', 'roomMosque']) {
          await to(tester, k, lang: lang);
          expect(tester.takeException(), isNull);
          await back(tester);
        }
        await close(tester);
      });
    }
  });
}
