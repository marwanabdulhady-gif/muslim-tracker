import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/insights.dart' show CoachAction;
import 'package:muslim_leader/logic/next_step.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/room_map.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/dashboard_screen.dart';
import 'package:muslim_leader/screens/garden_screen.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/paper_sounds.dart' show paperRoutes;
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/room/nook_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  test('every section and every suggestion has its corner', () {
    final placed = [for (final n in RoomNook.values) ...n.pages];
    expect(placed.toSet(), hasLength(placed.length));
    expect(RoomNook.of('water'), RoomNook.counter);
    expect(RoomNook.of('something new'), RoomNook.middle);
    expect(pageOfStep(const NextStep('a', '💧', 'nsWater', action: CoachAction(StepAction.addWater, '', ''), weight: 1)), 'water');
    expect(pageOfStep(const NextStep('b', '🕌', 'x', lead: CoachAction(StepAction.together, '', 'prayer'), action: CoachAction('open_section', '', 'prayer'), weight: 1)), 'prayer');
    expect(pageOfStep(const NextStep('c', '✨', 'x', weight: 1)), isNull);
  });

  group('the room', () {
    final now = DateTime.now(), schedule = PrayerSchedule.of(cityById(null), now);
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
    });
    tearDownAll(Hive.close);

    Future<ProviderContainer> open(WidgetTester tester,
        {Size size = const Size(390, 844), double text = 1, String lang = 'en', UserRole role = UserRole.adultMale, bool resting = false, bool still = false, bool dark = false}) async {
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
      await tester.tap(find.bySemanticsLabel(RegExp(label)).first);
      await wait(tester);
    }

    testWidgets('the book opens by itself on the room, and a prayer is one tap away', (tester) async {
      final c = await open(tester);
      expect(c.read(bookOpenProvider), isTrue);
      expect(find.byType(RoomHome), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
      await tester.tap(find.text('I prayed Asr'));
      await wait(tester);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      expect(find.text('I prayed Asr'), findsNothing);
      await close(tester);
    });

    testWidgets('praying together happens in the room, and is recorded when it ends', (tester) async {
      final c = await open(tester);
      final prayer = AppLocalizations(const Locale('en'));
      await to(tester, prayer.get('prayerZone'));
      expect(find.byType(NookCard), findsOneWidget);
      await tester.tap(find.text('Pray with me'));
      await wait(tester);
      expect(find.byType(NookCard), findsNothing);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true));
      await tester.tap(find.text('I prayed'));
      await wait(tester, 14);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isTrue);
      expect(find.byType(NookCard), findsNothing, reason: 'back in the whole room');
      await close(tester);
    });

    testWidgets('memorising is on the bookshelf, whole behind one tap', (tester) async {
      await open(tester);
      final l10n = AppLocalizations(const Locale('en'));
      await to(tester, l10n.get('quranZone'));
      await tester.ensureVisible(find.text(l10n.get('hzTitle')));
      await wait(tester, 1);
      await tester.tap(find.text(l10n.get('hzTitle')));
      await wait(tester);
      expect(tester.widget<NookCard>(find.byType(NookCard)).open.id, 'hifz');
      await tester.tap(find.text(l10n.get('roomMore')));
      await wait(tester);
      expect(find.text(l10n.get('hzStart')), findsOneWidget);
      await close(tester);
    });

    for (final (size, text) in [(const Size(390, 844), 1.0), (const Size(320, 568), 1.6)]) {
      testWidgets('out through the window to the garden, and back to the room, $size', (tester) async {
        await open(tester, size: size, text: text);
        final l10n = AppLocalizations(const Locale('en'));
        await to(tester, l10n.get('gardenOpen'));
        expect(find.byType(GardenScreen), findsOneWidget);
        await tester.tap(find.text(l10n.get('roomBack')));
        await wait(tester);
        expect(find.byType(GardenScreen), findsNothing);
        expect(find.byType(RoomHome), findsOneWidget);
        expect(find.bySemanticsLabel(l10n.get('gardenOpen')), findsOneWidget, reason: 'the tags are back');
        await close(tester);
      });
    }

    testWidgets('children have no way to a garden', (tester) async {
      await open(tester, role: UserRole.child);
      expect(find.bySemanticsLabel(AppLocalizations(const Locale('en')).get('gardenOpen')), findsNothing);
      await close(tester);
    });

    testWidgets('leaving it for later records nothing', (tester) async {
      final c = await open(tester);
      await to(tester, AppLocalizations(const Locale('en')).get('prayerZone'));
      await tester.tap(find.text('Pray with me'));
      await wait(tester);
      await tester.tap(find.text('Not now'));
      await wait(tester);
      expect(c.read(dailyEntryProvider).prayerStatus['asr']?.fard, isNot(true));
      expect(find.byType(NookCard), findsOneWidget);
      await close(tester);
    });

    testWidgets('back goes from the corner to the room, and from the list to the room', (tester) async {
      final c = await open(tester);
      await tester.tap(find.text('A glass of water'));
      await wait(tester);
      expect(c.read(dailyEntryProvider).waterIntake, 1);
      await to(tester, AppLocalizations(const Locale('en')).get('prayerZone'));
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.byType(NookCard), findsNothing);
      await tester.tap(find.text('Your whole day as a list'));
      await wait(tester);
      expect(find.byType(DashboardScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await wait(tester);
      expect(find.byType(RoomHome), findsOneWidget);
      expect(find.byType(DashboardScreen), findsNothing);
      await close(tester);
    });

    testWidgets('days of rest offer no prayer', (tester) async {
      await open(tester, role: UserRole.adultFemale, resting: true);
      expect(find.textContaining('I prayed'), findsNothing);
      await to(tester, AppLocalizations(const Locale('en')).get('prayerZone'));
      expect(find.text('Pray with me'), findsNothing);
      await close(tester);
    });

    testWidgets('children keep their cards', (tester) async {
      await open(tester, role: UserRole.child);
      expect(find.byType(RoomHome), findsNothing);
      expect(find.byType(DashboardScreen), findsOneWidget);
      await close(tester);
    });

    testWidgets('with motion off it is simply there', (tester) async {
      await open(tester, still: true);
      expect(find.text('I prayed Asr'), findsOneWidget);
      await close(tester);
    });

    for (final lang in ['ar', 'en']) {
      testWidgets('it all fits a small phone with large text ($lang)', (tester) async {
        await open(tester, size: const Size(320, 568), text: 1.5, lang: lang);
        expect(tester.takeException(), isNull);
        await wait(tester, 20); // until it has said what it had to say
        await to(tester, AppLocalizations(Locale(lang)).get('prayerZone'));
        expect(tester.takeException(), isNull);
        final card = tester.getRect(find.byType(NookCard));
        expect(card.top, greaterThan(60));
        expect(card.bottom, lessThan(568 - 80));
        await close(tester);
      });
    }
  });
}
