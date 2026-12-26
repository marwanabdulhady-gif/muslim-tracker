import 'dart:io';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/onboarding_screen.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/providers/ui_chrome_provider.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/habit_meta.dart';
import 'package:muslim_leader/widgets/journal/cover.dart';
import 'package:muslim_leader/widgets/ui/motion.dart';

import 'helpers/test_helper.dart';

/// UX hill-climb round: onboarding back behaviour, choice semantics, and
/// tab-state preservation promises.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    await Supabase.initialize(
        url: 'https://example.supabase.co',
        anonKey: 'fake-anon-key',
        debug: false);
  });

  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  tearDownAll(() async => Hive.close());

  Widget host(Widget child, {String lang = 'en'}) => ProviderScope(
        overrides: [
          userRoleProvider.overrideWith(
              (ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
          localeProvider
              .overrideWith((ref) => LocaleNotifier()..setLocale(lang)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultFemale, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: child,
        ),
      );

  void bigScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('onboarding: system back steps back instead of leaving setup',
      (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(const OnboardingScreen()));
    await tester.pump(const Duration(seconds: 1));

    final en = AppLocalizations(const Locale('en'));
    // Advance to step 2, then simulate the system back button.
    await tester.tap(find.text(en.get('next')));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find.text(en.get('myHabits')), findsWidgets);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    final popped = await navigator.maybePop();
    await tester.pump(const Duration(milliseconds: 700));
    expect(popped, isTrue);
    // Still in onboarding, back on the welcome step — not exited.
    expect(find.byType(OnboardingScreen), findsOneWidget);
    expect(find.text(en.get('whoAreYou')), findsWidgets);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('onboarding choices announce selected state to screen readers',
      (tester) async {
    bigScreen(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(const OnboardingScreen()));
    await tester.pump(const Duration(seconds: 1));

    final en = AppLocalizations(const Locale('en'));
    final woman = tester.getSemantics(find.text(en.get('woman')).first);
    expect(woman.flagsCollection.isSelected, Tristate.isTrue);
    expect(woman.flagsCollection.isButton, isTrue);
    semantics.dispose();
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('habit grid cards announce selected state', (tester) async {
    bigScreen(tester);
    final semantics = tester.ensureSemantics();
    final metas = HabitMeta.forRole(female: true);
    await tester.pumpWidget(host(Scaffold(
      body: SingleChildScrollView(
        child: HabitGrid(
            metas: metas, selected: {metas.first.id}, onToggle: (_) {}),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 500));

    final en = AppLocalizations(const Locale('en'));
    final first =
        tester.getSemantics(find.text(en.get(metas.first.labelKey())).first);
    expect(first.flagsCollection.isSelected, Tristate.isTrue);
    expect(first.flagsCollection.isButton, isTrue);
    semantics.dispose();
  });

  // --- UX hill climb 2026-12-25 evening guards ---
  test('auth fields do not autocorrect or capitalise credentials', () {
    for (final path in ['lib/screens/login_screen.dart', 'lib/screens/signup_screen.dart']) {
      final src = File(path).readAsStringSync();
      expect('autocorrect: false'.allMatches(src).length, greaterThanOrEqualTo(2), reason: path);
      expect(src, contains('enableSuggestions: false'), reason: path);
      expect(src, contains('textCapitalization: TextCapitalization.none'), reason: path);
      expect(src, contains('textInputAction: TextInputAction.next'), reason: path);
      expect(src, contains('textInputAction: TextInputAction.done'), reason: path);
    }
  });

  test('no informational text below 11sp anywhere in lib', () {
    final offenders = <String>[];
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart')) continue;
      for (final m in RegExp(r'fontSize:\s*(\d+(?:\.\d+)?)').allMatches(f.readAsStringSync())) {
        if (double.parse(m.group(1)!) < 11) offenders.add('${f.path}: fontSize ${m.group(1)}');
      }
    }
    expect(offenders, isEmpty);
  });

  test('prayer checkboxes announce which prayer and which part', () {
    final src = File('lib/widgets/dashboard/prayer_widgets.dart').readAsStringSync();
    for (final part in ['sunnahBefore', 'fard', 'sunnahAfter', 'onTime']) {
      expect(src, contains("l10n.get('$part')"), reason: part);
    }
    expect(src, contains('label: label'));
  });

  test('insights empty state offers the door, not just a description', () {
    final src = File('lib/screens/analytics_screen.dart').readAsStringSync();
    expect(src, contains('homeTabProvider'));
    expect(src, contains('onAction:'));
    expect(File('lib/screens/home_shell.dart').readAsStringSync(),
        contains('ref.watch(homeTabProvider)'));
  });

  testWidgets('back from a side tab returns to Today; re-tap scrolls to top',
      (tester) async {
    bigScreen(tester);
    final container = ProviderContainer(overrides: [
      userRoleProvider.overrideWith(
          (ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
      localeProvider.overrideWith((ref) => LocaleNotifier()..setLocale('en')),
      onboardedProvider.overrideWith((ref) => OnboardedNotifier()..complete()),
    ]);
    addTearDown(container.dispose);
    container.read(homeTabProvider.notifier).state = 2;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'en'),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: const HomeShell(),
      ),
    ));
    await tester.pump(const Duration(seconds: 1));

    // Scroll Settings down, re-tap its tab, land back at the top.
    await tester.drag(find.byType(SingleChildScrollView).last, const Offset(0, -600));
    await tester.pump(const Duration(milliseconds: 600));
    final en = AppLocalizations(const Locale('en'));
    await tester.tap(find.text(en.get('settings')).last);
    await tester.pump(const Duration(seconds: 1));
    final pos = tester.state<ScrollableState>(find.byType(Scrollable).last).position;
    expect(pos.pixels, 0);

    // System back from Settings goes to Today, not out of the app.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    await navigator.maybePop();
    await tester.pump(const Duration(milliseconds: 600));
    expect(container.read(homeTabProvider), 0);
    expect(find.byType(HomeShell), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('drawn buttons announce themselves to screen readers',
      (tester) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(host(Scaffold(
      body: Column(children: [
        InkButton(label: 'Sign in', onPressed: () => taps++),
        const InkButton(label: 'Working', loading: true, onPressed: null),
        TapScale(
          semanticLabel: 'Running: 20 min',
          semanticHint: 'Press and hold to delete',
          semanticSelected: true,
          onTap: () => taps++,
          child: const SizedBox(width: 80, height: 48),
        ),
      ]),
    )));
    await tester.pump();

    final signIn = tester.getSemantics(find.bySemanticsLabel('Sign in'));
    expect(signIn.flagsCollection.isButton, isTrue);
    expect(signIn.flagsCollection.isEnabled, Tristate.isTrue);
    final working = tester.getSemantics(find.bySemanticsLabel('Working'));
    expect(working.flagsCollection.isEnabled, Tristate.isFalse);
    final chip = tester.getSemantics(find.bySemanticsLabel('Running: 20 min'));
    expect(chip.flagsCollection.isButton, isTrue);
    expect(chip.flagsCollection.isSelected, Tristate.isTrue);
    handle.dispose();
  });
}
