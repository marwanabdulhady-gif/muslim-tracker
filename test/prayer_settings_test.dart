import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/prayer_settings.dart';
import 'package:muslim_leader/logic/qibla.dart';
import 'package:muslim_leader/logic/voluntary_fast.dart';
import 'package:muslim_leader/logic/zakat.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/settings/prayer_rules_picker.dart';
import 'package:muslim_leader/widgets/settings/worship_tools.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await openTestBoxes();
  });
  setUp(() => Hive.box('settings').clear());

  final cairo = cityById('cairo'), day = DateTime(2026, 6, 21);

  test('told as each prayer comes in: only those ahead, and not one already in the journal', () {
    final s = PrayerSchedule.of(cairo, day);
    List<String> at(DateTime now, [Set<String> logged = const {}]) => [for (final (k, _) in prayersComingIn(s, now, logged)) k];
    expect(at(day), ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']);
    expect(at(s.dhuhr), ['asr', 'maghrib', 'isha']);
    expect(at(s.dhuhr, {'dhuhr', 'asr'}), ['maghrib', 'isha']);
    expect(at(s.isha), isEmpty);
    expect(prayersComingIn(s, s.asr, const {}).first.$2, s.maghrib);
  });

  test('the prayer time notice is off until asked for, then stays on, on a new phone too', () {
    expect(RemindersNotifier().state.any, isFalse);
    RemindersNotifier().set(const ReminderPrefs(prayerTime: true));
    final later = RemindersNotifier().state;
    expect((later.prayerTime, later.prayers, later.any), (true, false, true));
    expect(CloudBackup.isBackedUp('remindPrayerTime'), isTrue);
  });

  group('prayer times', () {
    test('nothing moves until a choice is made', () {
      final now = PrayerSchedule.of(cairo, day), before = PrayerSchedule.of(cairo, day, rules: const PrayerRules());
      expect((now.fajr, now.asr, now.isha), (before.fajr, before.asr, before.isha));
      Hive.box('settings').put(PrayerRules.schoolKey, 'from a later version');
      expect(PrayerRules.saved(), const PrayerRules());
    });

    test('the Hanafi choice moves Asr later, and nothing else', () {
      final a = PrayerSchedule.of(cairo, day), b = PrayerSchedule.of(cairo, day, rules: const PrayerRules(school: AsrSchool.hanafi));
      expect(b.asr.difference(a.asr).inMinutes, inInclusiveRange(20, 90));
      expect((b.fajr, b.dhuhr, b.maghrib, b.isha), (a.fajr, a.dhuhr, a.maghrib, a.isha));
    });

    test('a choice reaches the open day and is there next time, on a new phone too', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final before = c.read(scheduleProvider);
      c.read(prayerRulesProvider.notifier)
        ..setSchool(AsrSchool.hanafi)
        ..setMethod(TimesMethod.northAmerica);
      expect(c.read(scheduleProvider).asr.isAfter(before.asr), isTrue);
      expect(c.read(scheduleProvider).fajr, isNot(before.fajr));
      expect(PrayerRules.saved(), const PrayerRules(school: AsrSchool.hanafi, method: TimesMethod.northAmerica));
      expect([PrayerRules.schoolKey, PrayerRules.methodKey].every(CloudBackup.isBackedUp), isTrue);
    });
  });

  group('voluntary fasts', () {
    test('never on a day when fasting is forbidden, nor in Ramadan', () {
      // 1448: Eid al-Adha is 16 May 2027, so the 13th, a "white day" in other
      // months, is the last of the days of tashriq.
      for (final d in [16, 17, 18, 19]) {
        expect(voluntaryFastOn(DateTime(2027, 5, d)), isNull, reason: '$d May');
      }
      expect(nextVoluntaryFast(DateTime(2027, 5, 16)), (day: DateTime(2027, 5, 20), white: true));
      for (var i = 0; i < 1500; i++) {
        final from = DateTime(2026, 12, 26 + i);
        for (final offset in [-1, 0, 1]) {
          expect(closedToVoluntaryFast(nextVoluntaryFast(from, offsetDays: offset).day, offsetDays: offset), isFalse);
        }
      }
    });

    test('Mondays, Thursdays and white days otherwise', () {
      expect(nextVoluntaryFast(DateTime(2027, 5, 25)), (day: DateTime(2027, 5, 27), white: false));
    });
  });

  group('zakat', () {
    test('reads Arabic digits, and never takes a typo for zero', () {
      expect(typedAmount('٥٠٬٠٠٠٫٥'), 50000.5);
      expect(typedAmount('50,000'), 50000);
      expect(typedAmount(''), 0);
      expect(typedAmount('5o0'), isNull);
    });

    test('2.5% once what is left after debts reaches the nisab', () {
      ZakatResult? z(double owned, {double debts = 0, double gram = 300}) =>
          zakatOn(owned: owned, debts: debts, gramPrice: gram, gold: true);
      expect(z(25500), (nisab: 25500.0, due: 637.5));
      expect(z(25500, debts: 1)!.due, 0);
      expect(z(100000, gram: 0), isNull);
    });
  });

  test('the qibla from known cities', () {
    expect(Qibla.bearingDegrees(30.0444, 31.2357), closeTo(136.1, 0.5));
    expect(Qibla.bearingDegrees(21.5433, 39.1728), closeTo(101.1, 0.5));
    expect(Qibla.cardinalKey(136), 'qiblaSE');
  });

  test('every word is there in both languages', () {
    for (final lang in ['ar', 'en']) {
      final l10n = AppLocalizations(Locale(lang));
      for (final k in [for (final m in TimesMethod.values) 'tm_${m.name}', for (var b = 0; b < 360; b += 45) Qibla.cardinalKey(b.toDouble())]) {
        expect(l10n.get(k), isNot(k));
      }
    }
  });

  for (final (role, open) in [(UserRole.adultMale, 'احسبها'), (UserRole.adultFemale, 'احسبيها')]) {
    testWidgets('the cards fit a small phone and speak to an ${role.name}', (tester) async {
      tester.view
        ..physicalSize = const Size(320, 1400)
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: clockAt(DateTime(2027, 5, 16, 12)),
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [AppLocalizations.delegate, GlobalMaterialLocalizations.delegate, GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate],
          theme: AppThemes.getTheme(role, lang: 'ar'),
          home: const Scaffold(body: SingleChildScrollView(child: Column(children: [PrayerRulesPicker(), WorshipToolsCard()]))),
        ),
      ));
      await tester.pump(); // the words load a frame later
      ProviderScope.containerOf(tester.element(find.byType(PrayerRulesPicker))).read(userRoleProvider.notifier).setRole(role);
      await tester.pump(const Duration(seconds: 1));

      Future<void> settle() async {
        await tester.pump();
        await tester.pump(const Duration(seconds: 1));
      }

      await tester.tap(find.text('طريقة مدينتي'));
      await settle();
      await tester.tap(find.text('أم القرى'));
      await settle();
      expect(find.textContaining('أقرب مسجد'), findsOneWidget); // Makkah, the city to begin with
      ProviderScope.containerOf(tester.element(find.byType(PrayerRulesPicker))).read(cityProvider.notifier).set(cityById('jeddah'));
      await settle();
      expect(find.textContaining('101°'), findsOneWidget);
      expect(PrayerRules.saved().method, TimesMethod.ummAlQura);

      await tester.tap(find.text(open));
      await settle();
      await tester.enterText(find.byType(TextField).first, '٥٠٠٠٠');
      await tester.enterText(find.byType(TextField).last, '٣٠٠');
      await tester.pump();
      expect(find.textContaining('1,250'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 1));
    });
  }
}
