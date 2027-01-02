import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_talk.dart';
import 'package:muslim_leader/logic/insights.dart' show CoachAction;
import 'package:muslim_leader/logic/next_step.dart';
import 'package:muslim_leader/logic/period_summary.dart' show Period;
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/room_map.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/day_talk_provider.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/screens/garden_screen.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/kid_room.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/services/paper_sounds.dart' show paperRoutes;
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/periods/period_views.dart';
import 'package:muslim_leader/widgets/room/day_page.dart';
import 'package:muslim_leader/widgets/room/nook_card.dart';
import 'package:muslim_leader/widgets/room/notebook.dart';
import 'package:muslim_leader/providers/library_room_provider.dart' show hallOpenProvider;
import 'package:muslim_leader/widgets/garden/farm_card.dart';
import 'package:muslim_leader/widgets/room/whole_house.dart';
import 'package:muslim_leader/widgets/room/window_seat.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  test('every section and every suggestion has its corner', () {
    final placed = [for (final n in RoomNook.values) ...n.pages];
    expect(placed.toSet(), hasLength(placed.length));
    expect(RoomNook.of('water'), RoomNook.mat);
    expect(RoomNook.of('something new'), RoomNook.desk, reason: 'their own habits go on the desk');
    expect(pageOfStep(const NextStep('a', '💧', 'nsWater', action: CoachAction(StepAction.addWater, '', ''), weight: 1)), 'water');
    expect(pageOfStep(const NextStep('b', '🕌', 'x', lead: CoachAction(StepAction.together, '', 'prayer'), action: CoachAction('open_section', '', 'prayer'), weight: 1)), 'prayer');
    expect(pageOfStep(const NextStep('c', '✨', 'x', weight: 1)), isNull);
  });

  group('the room', () {
    final now = DateTime.now(), schedule = PrayerSchedule.of(cityById(null), now);
    final l10n = AppLocalizations(const Locale('en'));
    final asr = schedule.asr.add(const Duration(minutes: 10));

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
      Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99});
      RoomHome.opened = false;
    });
    tearDownAll(Hive.close);

    Future<ProviderContainer> open(WidgetTester tester,
        {Size size = const Size(390, 844), double text = 1, String lang = 'en', UserRole role = UserRole.adultMale, bool resting = false, bool still = false, bool dark = false, bool room = false}) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      Hive.box('settings').putAll({'rukhsahActive': resting, 'userRole': role.index});
      await tester.pumpWidget(ProviderScope(
        overrides: [...clockAt(asr), nextStepsProvider.overrideWith((ref) => const [])],
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          navigatorObservers: [paperRoutes],
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text), disableAnimations: still), child: child!),
          home: const HomeShell(),
        ),
      ));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
      // The app opens on the room; most of these start from the day's page.
      final day = find.bySemanticsLabel(RegExp('^${AppLocalizations(Locale(lang)).get('deskDay')}\$'));
      if (!room && find.byType(RoomHome).evaluate().isNotEmpty && find.byType(NookCard).evaluate().isEmpty && find.byType(WindowSeat).evaluate().isEmpty && day.evaluate().isNotEmpty) {
        await tester.tap(day.first, warnIfMissed: false);
        for (var i = 0; i < 6; i++) {
          await tester.pump(const Duration(milliseconds: 500));
        }
      }
      return ProviderScope.containerOf(tester.element(find.byType(HomeShell)));
    }

    Future<void> wait(WidgetTester tester, [int halves = 5]) async {
      for (var i = 0; i < halves; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    Future<void> close(WidgetTester tester) async {
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    }

    Future<void> to(WidgetTester tester, String label) async {
      final it = find.bySemanticsLabel(RegExp(label)).first;
      await tester.ensureVisible(it);
      await tester.pump();
      await tester.tap(it);
      await wait(tester);
    }

    testWidgets('the app opens on the whole room', (tester) async {
      final c = await open(tester, room: true);
      expect(c.read(bookOpenProvider), isTrue);
      expect(find.byType(WindowSeat), findsNothing);
      expect(find.byType(NookCard), findsNothing);
      expect(find.bySemanticsLabel('The room'), findsNothing, reason: 'the door is for the way back');
      // the door over the tabs takes the day's page back to the room
      await to(tester, '^My day\$');
      expect(find.byType(WindowSeat), findsOneWidget);
      await to(tester, '^The room\$');
      expect(find.byType(WindowSeat), findsNothing);
      await close(tester);
    });

    testWidgets('the book opens by itself on the day, and a prayer is one tap away', (tester) async {
      final c = await open(tester);
      expect(c.read(bookOpenProvider), isTrue);
      expect(find.byType(WindowSeat), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
      await to(tester, r'^Asr$');
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      await to(tester, r'^Asr$');
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true), reason: 'a second tap puts it out');
      await to(tester, r' 1$');
      expect(c.read(dailyEntryProvider).waterIntake, 1);
      await close(tester);
    });

    testWidgets('water is heard as the coach drinks it, and a prayer never', (tester) async {
      final heard = <String>[];
      const channel = MethodChannel('korrasti/sounds');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        heard.add(call.arguments as String);
        return null;
      });
      await open(tester);
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      Future<List<String>> after(String label) async {
        heard.clear();
        await to(tester, label);
        await wait(tester, 10);
        return [...heard];
      }

      final water = await after(r' 1$'), prayer = await after(r'^Asr$');
      debugDefaultTargetPlatformOverride = null;
      expect(water.where((s) => s == 'drink'), hasLength(1));
      expect(prayer, isEmpty);
      await close(tester);
    });

    Future<void> write(WidgetTester tester, String words) async {
      await tester.enterText(find.byType(TextField), words);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await wait(tester, 14);
    }

    testWidgets('what is written on the page is recorded, and rubbing it out takes it back', (tester) async {
      final c = await open(tester);
      await write(tester, 'I prayed asr and drank 2 cups of water');
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      expect(c.read(dailyEntryProvider).waterIntake, 2);
      expect(find.bySemanticsLabel('I prayed asr and drank 2 cups of water'), findsOneWidget);
      await tester.ensureVisible(find.bySemanticsLabel(l10n.get('talkRub')));
      await wait(tester, 1);
      await to(tester, l10n.get('talkRub'));
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true));
      expect(c.read(dailyEntryProvider).waterIntake, 0);
      expect(c.read(talkTodayProvider), isEmpty);
      await close(tester);
    });

    testWidgets('what is unclear is asked about before it is recorded', (tester) async {
      final c = await open(tester);
      await write(tester, 'read some quran');
      expect(c.read(dailyEntryProvider).quranPages, 0);
      final ask = c.read(talkTodayProvider).single.asks.single, word = find.text(pickText(ask, ask.picks[1], l10n));
      await tester.ensureVisible(word);
      await wait(tester, 1);
      await tester.tap(word);
      await wait(tester);
      expect(c.read(dailyEntryProvider).quranPages, ask.picks[1]);
      expect(c.read(talkTodayProvider).single.asks, isEmpty);
      await close(tester);
    });

    testWidgets('praying together happens in the room, and is recorded when it ends', (tester) async {
      final c = await open(tester);
      await to(tester, '^My worship\$');
      expect(find.byType(NookCard), findsOneWidget);
      await tester.tap(find.text('Pray with me'));
      await wait(tester);
      expect(find.byType(NookCard), findsNothing);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true));
      await tester.tap(find.text('I prayed'));
      await wait(tester, 14);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      expect(find.byType(NookCard), findsOneWidget);
      await close(tester);
    });

    testWidgets('memorising is a part of the Quran page, whole behind one tap', (tester) async {
      await open(tester);
      final l10n = AppLocalizations(const Locale('en'));
      await to(tester, '^My worship\$');
      await to(tester, '^${RegExp.escape(l10n.get('quranZone'))}\$');
      await to(tester, '^${RegExp.escape(l10n.get('partHifz'))}\$');
      expect(tester.widget<NookCard>(find.byType(NookCard)).open.id, 'quran');
      expect(find.text(l10n.get('hzStart')), findsOneWidget, reason: 'the side tab opens it whole');
      await close(tester);
    });

    for (final (size, text) in [(const Size(390, 844), 1.0), (const Size(320, 568), 1.6)]) {
      testWidgets('one touch on the window: the farm round the house, and back to the room, $size', (tester) async {
        final c = await open(tester, size: size, text: text, room: true);
        final l10n = AppLocalizations(const Locale('en'));
        expect(find.byType(WholeHouse), findsNothing);
        await tester.tap(find.text(l10n.get('deskWindow')).last, warnIfMissed: false);
        await wait(tester);
        expect(find.byType(WholeHouse), findsOneWidget);
        expect(c.read(hallOpenProvider), 'house');
        expect(find.text(l10n.get('stepBegin')), findsOneWidget, reason: 'the one thing to do first');
        // the farm's own page is over it, and comes back to it
        await tester.tap(find.byType(FarmCard));
        await wait(tester);
        expect(find.byType(GardenScreen), findsOneWidget);
        await tester.binding.handlePopRoute();
        await wait(tester);
        expect(find.byType(GardenScreen), findsNothing);
        await tester.binding.handlePopRoute();
        await wait(tester);
        expect(find.byType(WholeHouse), findsNothing);
        expect(c.read(hallOpenProvider), 'room');
        await close(tester);
      });
    }

    testWidgets('the seat by the window keeps its tab, and its glass leads to the same farm', (tester) async {
      await open(tester);
      final l10n = AppLocalizations(const Locale('en'));
      expect(find.byType(WindowSeat), findsOneWidget);
      await to(tester, l10n.get('gardenOpen'));
      expect(find.byType(WholeHouse), findsOneWidget);
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.text(l10n.get('deskWindow')), findsWidgets, reason: 'in the room, and not beside the window');
      await to(tester, '^${l10n.get('deskDay')}');
      expect(find.byType(WindowSeat), findsOneWidget);
      await close(tester);
    });

    testWidgets('children have no way to a garden', (tester) async {
      await open(tester, role: UserRole.child);
      expect(find.bySemanticsLabel(AppLocalizations(const Locale('en')).get('gardenOpen')), findsNothing);
      await close(tester);
    });

    testWidgets('leaving it for later records nothing', (tester) async {
      final c = await open(tester);
      await to(tester, '^My worship\$');
      await tester.tap(find.text('Pray with me'));
      await wait(tester);
      await tester.tap(find.text('Not now'));
      await wait(tester);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true));
      expect(find.byType(NookCard), findsOneWidget);
      await close(tester);
    });

    testWidgets('back goes from a corner or the day to the room, and from the list to the notebook', (tester) async {
      await open(tester);
      await to(tester, '^My worship\$');
      expect(find.byType(WindowSeat), findsNothing);
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.byType(NookCard), findsNothing);
      expect(find.byType(WindowSeat), findsNothing, reason: 'the room is home');
      await to(tester, '^My day\$');
      expect(find.byType(WindowSeat), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp(r'^Cards$')), findsNothing, reason: 'the looks wait behind one sign');
      await to(tester, '^More\$'); // the page's look, printing and settings wait behind one word
      await to(tester, '^How the page looks\$');
      await wait(tester);
      await to(tester, '^Cards\$');
      await wait(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.byType(RoomHome), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
      await close(tester);
    });

    testWidgets('with the notebook down the room is all around, and its things lead to their pages', (tester) async {
      await open(tester);
      await tester.flingFrom(tester.getTopLeft(find.byType(OpenNotebook)) + const Offset(150, 22), const Offset(0, 400), 1500);
      await wait(tester);
      expect(find.byType(WindowSeat), findsNothing);
      await tester.tap(find.bySemanticsLabel('My worship').last);
      await wait(tester);
      expect(find.byType(NookCard), findsOneWidget);
      await close(tester);
    });

    testWidgets('the week, the month, statistics and settings are in the notebook', (tester) async {
      final c = await open(tester);
      await tester.tap(find.text('My week'));
      await wait(tester);
      expect(find.byType(WeekView), findsOneWidget);
      await tester.tap(find.text('My month'));
      await wait(tester);
      expect(find.byType(MonthView), findsOneWidget);
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(c.read(periodProvider), Period.day);
      expect(find.byType(MonthView), findsNothing);
      await to(tester, '^My stats\$');
      expect(find.text('Settings'), findsWidgets);
      await to(tester, '^Today\$');
      expect(find.byType(WindowSeat), findsOneWidget);
      await close(tester);
    });

    testWidgets('days of rest offer no prayer', (tester) async {
      await open(tester, role: UserRole.adultFemale, resting: true);
      expect(find.bySemanticsLabel(RegExp(r'^Asr$')), findsNothing);
      await to(tester, l10n.get('rukhsahTitle'));
      expect(find.text('Pray with me'), findsNothing);
      await close(tester);
    });

    testWidgets('a tapped adhan opens the prayer page, from a closed book, the list or another corner', (tester) async {
      addTearDown(() => NotificationService.opened.value = null);
      NotificationService.opened.value = 'adhan:asr';
      final c = await open(tester);
      expect(find.byType(NookCard), findsOneWidget);
      expect(find.text('Pray with me'), findsOneWidget);
      expect((c.read(bookOpenProvider), c.read(roomPageProvider)), (true, null));

      c.read(dayListProvider.notifier).state = true;
      await wait(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      NotificationService.opened.value = 'adhan:asr';
      await wait(tester);
      expect(find.byType(DashboardScreen), findsNothing);
      expect(find.byType(NookCard), findsOneWidget);
      await close(tester);
    });

    testWidgets('the coach over other apps opens the corner it was about', (tester) async {
      addTearDown(() => NotificationService.opened.value = null);
      NotificationService.opened.value = 'corner:water';
      final c = await open(tester);
      expect(find.byType(NookCard), findsOneWidget);
      expect((c.read(bookOpenProvider), c.read(dayListProvider)), (true, false));
      await close(tester);
    });

    testWidgets('on days of rest a tapped adhan opens the day only', (tester) async {
      addTearDown(() => NotificationService.opened.value = null);
      final c = await open(tester, role: UserRole.adultFemale, resting: true);
      NotificationService.opened.value = 'adhan:asr';
      await wait(tester);
      expect(find.byType(NookCard), findsNothing);
      expect(c.read(roomPageProvider), isNull);
      await close(tester);
    });

    testWidgets('children have a room of their own', (tester) async {
      await open(tester, role: UserRole.child);
      expect(find.byType(RoomHome), findsNothing);
      expect(find.byType(KidRoomScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('with motion off it is simply there', (tester) async {
      await open(tester, still: true, dark: true);
      expect(find.bySemanticsLabel(RegExp(r'^Asr$')), findsOneWidget);
      await to(tester, '^My worship\$');
      expect(find.byType(NookCard), findsOneWidget);
      await close(tester);
    });

    for (final lang in ['ar', 'en']) {
      testWidgets('it all fits a small phone with large text ($lang)', (tester) async {
        final words = AppLocalizations(Locale(lang));
        await open(tester, size: const Size(320, 568), text: 1.5, lang: lang);
        expect(tester.takeException(), isNull);
        final page = tester.getRect(find.byType(DayPage));
        expect(page.top, greaterThan(60));
        expect(page.bottom, lessThanOrEqualTo(568));
        for (final word in ['deskNook_rug', 'deskNook_seat']) {
          await to(tester, '^${words.get(word)}\$');
          expect(tester.takeException(), isNull);
        }
        await to(tester, '^${words.get('deskDay')}\$');
        await tester.tap(find.text(words.get('deskWeek')));
        await wait(tester);
        expect(tester.takeException(), isNull);
        await close(tester);
      });
    }
  });
}
