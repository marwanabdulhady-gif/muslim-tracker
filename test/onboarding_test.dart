import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/logic/day_light.dart';
import 'package:muslim_leader/logic/dialect_profile.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/room_look.dart';
import 'package:muslim_leader/logic/seasonal_resolver.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/companion_provider.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/screens/onboarding_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide UserResponse;

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    try {
      await Supabase.initialize(url: 'http://localhost', anonKey: 'x');
    } catch (_) {}
  });
  setUp(() => Hive.box('settings').clear());

  final s = PrayerSchedule.of(cityById(null), DateTime.now()), noon = s.dhuhr.add(const Duration(hours: 1));
  late AppLocalizations l10n;

  Future<ProviderContainer> open(WidgetTester tester, {String lang = 'en', Size size = const Size(400, 860), double text = 1, bool still = false, List<Override> more = const []}) async {
    Hive.box('settings').put('locale', lang);
    l10n = AppLocalizations(Locale(lang));
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      overrides: [...clockAt(noon), ...more],
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: lang),
        locale: Locale(lang),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text), disableAnimations: still), child: child!),
        home: const OnboardingScreen(),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));
    return ProviderScope.containerOf(tester.element(find.byType(OnboardingScreen)));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
  }

  Future<void> tap(WidgetTester tester, String words) async {
    final it = find.text(words).first;
    if (find.ancestor(of: it, matching: find.byType(SingleChildScrollView)).evaluate().isNotEmpty) await tester.ensureVisible(it);
    await tester.pump();
    await tester.tap(it);
    await settle(tester);
  }

  Future<void> knock(WidgetTester tester) async {
    await tester.tapAt(tester.getCenter(find.byWidgetPredicate((w) => w is Semantics && w.properties.button == true && w.properties.label == l10n.get('entryKnock'))));
    await settle(tester);
  }

  Future<void> close(WidgetTester tester) async {
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 12));
  }

  Finder says(String words) => find.bySemanticsLabel(RegExp(RegExp.escape(words)));

  testWidgets('from the door to the window seat, one thing at a time, and everything is kept', (tester) async {
    final c = await open(tester);
    await knock(tester);
    await tap(tester, 'Woman');
    await tester.enterText(find.byType(TextField), '  Sara ');
    await tester.pump();
    await tap(tester, "That's my name");
    expect(says('Nice to meet you, Sara'), findsOneWidget);
    await tap(tester, 'Money');
    await tap(tester, 'Home and family');
    await tap(tester, "That's it");
    expect(c.read(roomLookProvider), RoomLook.korrasti);
    await tap(tester, 'Cairo');
    expect(c.read(cityProvider).id, 'cairo');
    expect(c.read(ambienceProvider).look, RoomLook.egypt); // the window looks out on it
    expect(find.text('Fajr'), findsOneWidget);
    await tap(tester, 'OK');
    await tap(tester, 'Moroccan');
    expect(c.read(coachLookProvider).person, 2);
    await tap(tester, 'OK');
    expect(says('tea'), findsOneWidget); // no dialect: only for Arabic
    await tap(tester, 'Not now');
    expect(c.read(onboardedProvider), isTrue);
    expect(c.read(userRoleProvider), UserRole.adultFemale);
    expect(c.read(asksNameProvider), isFalse);
    expect(c.read(companionPrefsProvider).name, 'Sara');
    expect(c.read(habitsProvider), {Habit.prayer, Habit.quran, Habit.money, Habit.parents, Habit.household});
    expect(c.read(remindersProvider).companion, isFalse);
    await close(tester);
  });

  testWidgets('in Arabic the coach asks how to speak, and says a line in it', (tester) async {
    final c = await open(tester, lang: 'ar');
    await knock(tester);
    await tap(tester, 'راجل');
    await tap(tester, 'بعدين'); // the name
    await tap(tester, 'كده تمام');
    await tap(tester, 'بعدين'); // the city
    await tap(tester, 'زي ما إنت حلو');
    expect(says('وأكلّمك إزاي؟'), findsOneWidget);
    await tap(tester, 'لهجة تانية');
    await tap(tester, DialectProfile.of(Dialect.moroccan).label('ar'));
    expect(c.read(coachDialectProvider), Dialect.moroccan);
    expect(says(DialectProfile.of(Dialect.moroccan).moodAsk('ar', short: true, her: false)), findsOneWidget);
    await tap(tester, 'تمام');
    await tap(tester, l10n.get('talk_lots'));
    await tap(tester, 'افتح الكُرّاسة');
    expect(c.read(onboardedProvider), isTrue);
    expect(c.read(remindersProvider).talk.perDay, 7);
    // what was left for later wasn't decided for them
    expect(c.read(asksNameProvider), isTrue);
    expect(Hive.box('settings').get('cityId'), isNull);
    expect(Hive.box('settings').get('coachLook'), isNull);
    await close(tester);
  });

  testWidgets('straight in, with only who it is', (tester) async {
    final c = await open(tester);
    await tap(tester, 'Go straight in');
    expect(c.read(onboardedProvider), isFalse);
    await tap(tester, 'Woman');
    expect(c.read(onboardedProvider), isTrue);
    expect(c.read(userRoleProvider), UserRole.adultFemale);
    expect(c.read(habitsProvider), {Habit.prayer, Habit.quran});
    expect(c.read(remindersProvider).companion, isFalse);
    await close(tester);
  });

  testWidgets('a child only says who it is and where', (tester) async {
    final c = await open(tester);
    await knock(tester);
    await tap(tester, 'Child');
    expect(find.byType(TextField), findsNothing);
    await tap(tester, 'Riyadh');
    await tap(tester, 'Open my journal');
    expect(c.read(onboardedProvider), isTrue);
    expect(c.read(userRoleProvider), UserRole.child);
    await close(tester);
  });

  testWidgets('back goes one step at a time, to the door, and what was written is still there', (tester) async {
    final c = await open(tester);
    await knock(tester);
    await tap(tester, 'Man');
    await tester.enterText(find.byType(TextField), 'Omar');
    await tester.pump();
    await tap(tester, "That's my name");
    await tester.binding.handlePopRoute();
    await settle(tester);
    expect(find.text('Omar'), findsOneWidget);
    await tap(tester, 'Back');
    await tap(tester, 'Woman'); // another pair, after all
    expect(c.read(userRoleProvider), UserRole.adultFemale);
    expect(find.byType(TextField), findsOneWidget);
    await close(tester);
  });

  testWidgets('no one is offered tea in Ramadan', (tester) async {
    await open(tester, still: true, more: [ambienceProvider.overrideWithValue(Ambience(light: DayLight.at(s, noon), season: SeasonalEvent.ramadan))]);
    await knock(tester);
    await tap(tester, 'Man');
    await tap(tester, 'Later');
    await tap(tester, 'Later');
    await tap(tester, 'Later');
    await tap(tester, 'You look good as you are');
    expect(says('Each glass is a short message'), findsOneWidget);
    expect(says('have tea'), findsNothing);
    await close(tester);
  });

  for (final (name, size, text, still) in const [
    ('a small phone', Size(320, 568), 1.0, false),
    ('large writing, with nothing moving', Size(360, 740), 2.0, true),
    ('a phone on its side', Size(844, 390), 1.0, true),
    ('a tablet', Size(820, 1180), 1.0, true),
  ]) {
    testWidgets('it fits $name', (tester) async {
      final c = await open(tester, lang: 'ar', size: size, text: text, still: still);
      await knock(tester);
      await tap(tester, 'ست');
      await tester.enterText(find.byType(TextField), 'عبدالرحمن عبداللطيف');
      tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.4);
      await settle(tester);
      expect(tester.takeException(), isNull);
      tester.view.viewInsets = FakeViewPadding.zero;
      await settle(tester);
      await tap(tester, 'ده اسمي');
      await tap(tester, 'الفلوس');
      await tap(tester, 'كده تمام');
      await tap(tester, 'القاهرة');
      await tap(tester, 'تمام');
      await tap(tester, 'مغربية');
      expect(c.read(coachLookProvider).person, 2);
      await tap(tester, 'تمام');
      await tap(tester, 'بعدين');
      await tap(tester, 'مش دلوقتي');
      expect(c.read(onboardedProvider), isTrue);
      expect(c.read(habitsProvider), contains(Habit.money));
      await close(tester);
    });
  }
}
