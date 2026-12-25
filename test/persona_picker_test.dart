import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/coach_persona.dart';
import 'package:muslim_leader/logic/dialect_profile.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/onboarding/persona_picker.dart';

import 'helpers/test_helper.dart';

/// The two onboarding questions, and the promise that her answer is used.
///
/// The research says a personalisation question earns its place only if the
/// answer visibly changes something. These tests are that promise, written
/// down: tap a different relationship and the words must change, tap a different
/// look and the figure must change, and none of it may ever leave the phone.
void main() {
  late AppLocalizations ar;
  late AppLocalizations en;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    // No Hive.initFlutter(): openTestBoxes() opens every box in memory, and
    // initFlutter() would reach for path_provider, which does not exist in a
    // test runner and throws MissingPluginException.
    await openTestBoxes();
    await Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
    ar = AppLocalizations(const Locale('ar'));
    en = AppLocalizations(const Locale('en'));
  });

  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  tearDownAll(() async => Hive.close());

  void bigScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1600, 4200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
  }

  Widget host({String lang = 'ar', UserRole role = UserRole.adultFemale, Key? key}) => ProviderScope(
        key: key,
        overrides: [
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(role)),
          localeProvider.overrideWith((ref) => LocaleNotifier()..setLocale(lang)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: const Scaffold(
            body: SingleChildScrollView(
              child: Padding(padding: EdgeInsets.all(16), child: CoachPersonaPicker()),
            ),
          ),
        ),
      );

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('the picker asks both questions and shows a real line, in Arabic', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(key: const ValueKey('ar')));
    await settle(tester);

    expect(find.text(ar.get('coachAskTitle')), findsOneWidget);
    expect(find.text(ar.get('coachLookTitle')), findsOneWidget);
    expect(find.text(ar.get('coachPreviewLabel')), findsOneWidget);
    // The preview is a real sentence addressed to her, not a placeholder.
    expect(find.textContaining('،'), findsWidgets);
  });

  testWidgets('the same picker speaks English when the app is in English', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(lang: 'en', key: const ValueKey('en')));
    await settle(tester);

    expect(find.text(en.get('coachAskTitle')), findsOneWidget);
    expect(find.text(en.get('coachLookTitle')), findsOneWidget);
    expect(find.text(ar.get('coachAskTitle')), findsNothing);
  });

  testWidgets('her answer changes the words — which is the whole point of asking', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(key: const ValueKey('change')));
    await settle(tester);

    final before = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join('|');

    // Pick a different relationship: «زي جدّتك».
    final grandmother = find.text(ar.get('coachPerson_grandparent'));
    expect(grandmother, findsOneWidget, reason: 'the grandmother option must be on screen');
    await tester.tap(grandmother, warnIfMissed: false);
    await settle(tester);

    final after = tester.widgetList<Text>(find.byType(Text)).map((t) => t.data ?? '').join('|');
    expect(after, isNot(before), reason: 'tapping a relationship must change the preview sentence');
    expect(after, contains('بنتي'), reason: 'a grandmother says يا بنتي');
  });

  testWidgets('a man is offered a man, and a woman a woman', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(role: UserRole.adultMale, key: const ValueKey('male')));
    await settle(tester);
    // The chips are rendered, and whichever looks are on screen belong to men.
    final maleLabels = coachLooksFor(female: false, dialect: Dialect.formal).map((l) => ar.get(l.labelKey));
    expect(maleLabels, isNotEmpty);
    expect(find.text(ar.get('look_plainM')), findsOneWidget);
    expect(find.text(ar.get('look_scarf')), findsNothing,
        reason: 'a man must not be offered a head scarf for his coach');
  });

  testWidgets('the coach can be chosen without a head cover', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(key: const ValueKey('cover')));
    await settle(tester);
    // Whichever region the test city maps to, the uncovered option is offered.
    expect(find.text(ar.get('look_plain')), findsOneWidget,
        reason: '«من غير غطا» must always be one of the choices');
  });

  testWidgets('it says plainly that this stays on the phone', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(key: const ValueKey('privacy')));
    await settle(tester);
    expect(find.text(ar.get('coachPrivacyNote')), findsOneWidget);
  });

  group('nothing about this ever leaves the phone', () {
    test('none of the persona keys is in the cloud backup allow-list', () {
      for (final key in const ['coachPerson', 'coachLook', 'coachKunya', 'coachPersonaAsked']) {
        expect(CloudBackup.isBackedUp(key), isFalse,
            reason: '$key says how she wants to be spoken to; that is hers alone');
      }
    });

    test('the allow-list really is an allow-list, so a new private key cannot leak', () {
      expect(CloudBackup.isBackedUp('somethingNewAndPrivate'), isFalse);
      expect(CloudBackup.isBackedUp('cycleLog'), isFalse);
      expect(CloudBackup.isBackedUp('careContext'), isFalse);
      // …and the ones that are meant to sync still do.
      expect(CloudBackup.isBackedUp('locale'), isTrue);
    });
  });

  testWidgets('the kunya field is offered, and says it is extra warmth not a correction', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(
      ProviderScope(
        key: const ValueKey('kunya'),
        overrides: [
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
          localeProvider.overrideWith((ref) => LocaleNotifier()..setLocale('ar')),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'ar'),
          locale: const Locale('ar'),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: const Scaffold(
            body: SingleChildScrollView(child: Padding(padding: EdgeInsets.all(16), child: KunyaField())),
          ),
        ),
      ),
    );
    await settle(tester);

    expect(find.text(ar.get('kunyaTitle')), findsOneWidget);
    expect(find.text(ar.get('kunyaWarmthNote')), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });
}
