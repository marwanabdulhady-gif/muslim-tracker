import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/adhan_plan.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/adhan_provider.dart';
import 'package:muslim_leader/services/adhan.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/settings/adhan_settings.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await openTestBoxes();
  });
  setUp(() => Hive.box('settings').clear());

  final cairo = cityById('cairo'), day = DateTime(2026, 6, 21);
  const on = AdhanPrefs(on: true, file: 'a.mp3');
  List<AdhanCall> calls(AdhanPrefs prefs, {DateTime? now, Set<String> logged = const {}, bool resting = false}) =>
      adhanCalls(city: cairo, now: now ?? day, prefs: prefs, loggedToday: logged, resting: resting);

  group('which adhans are planned', () {
    test('none until it is switched on, and none on days of rest', () {
      expect(calls(const AdhanPrefs(file: 'a.mp3')), isEmpty);
      expect(calls(const AdhanPrefs(on: true)), isEmpty, reason: 'no file yet, as on a new phone');
      expect(calls(on, resting: true), isEmpty);
    });

    test('five a day for a month, each at its own minute, in order', () {
      final all = calls(on);
      expect(all, hasLength(150));
      expect(all[1], (prayer: 'dhuhr', at: PrayerSchedule.of(cairo, day).dhuhr));
      expect(all.last, (prayer: 'isha', at: PrayerSchedule.of(cairo, DateTime(2026, 7, 20)).isha));
      for (var i = 1; i < all.length; i++) {
        expect(all[i].at.isAfter(all[i - 1].at), isTrue);
      }
    });

    test('only the chosen prayers', () {
      expect(calls(on.copyWith(prayers: {'fajr', 'maghrib'})).take(4).map((c) => c.prayer), ['fajr', 'maghrib', 'fajr', 'maghrib']);
      expect(calls(on.copyWith(prayers: {})), isEmpty);
    });

    test('a prayer already in the page is not called today, but is tomorrow', () {
      final s = PrayerSchedule.of(cairo, day);
      expect(calls(on, now: s.dhuhr, logged: {'asr'}).take(4).map((c) => c.prayer), ['maghrib', 'isha', 'fajr', 'dhuhr']);
      expect(calls(on, now: s.dhuhr, logged: {'asr'}).where((c) => c.prayer == 'asr'), hasLength(29));
    });
  });

  test('Fajr uses its own file once there is one, and the same file until then', () {
    expect([for (final k in adhanPrayers) on.slotFor(k)], ['', '', '', '', '']);
    expect([for (final k in adhanPrayers) on.copyWith(fajrFile: 'b.mp3').slotFor(k)], ['fajr', '', '', '', '']);
  });

  test('choices are kept and backed up; the picked file stays on this phone', () {
    expect(AdhanPrefsNotifier().state.on, isFalse);
    AdhanPrefsNotifier().set(const AdhanPrefs(
        on: true, prayers: {'fajr'}, volume: AdhanVolume.quiet, evenSilent: true, file: 'a.mp3', fajrFile: 'b.mp3'));
    final s = AdhanPrefsNotifier().state;
    expect((s.on, s.volume, s.evenSilent, s.file, s.fajrFile), (true, AdhanVolume.quiet, true, 'a.mp3', 'b.mp3'));
    expect(s.prayers, {'fajr'});
    for (final k in ['remindAdhan', 'remindAdhanPrayers', 'remindAdhanVolume', 'remindAdhanEvenSilent']) {
      expect(CloudBackup.isBackedUp(k), isTrue, reason: k);
    }
    expect(CloudBackup.isBackedUp('adhanFile') || CloudBackup.isBackedUp('adhanFileFajr'), isFalse);
  });

  group('with the phone', () {
    final asked = <MethodCall>[];
    const channel = MethodChannel('korrasti/adhan');
    var onTime = true;
    Object? Function()? pick;
    late TestDefaultBinaryMessenger messenger;

    setUp(() async {
      asked.clear();
      onTime = true;
      messenger = TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        asked.add(call);
        return switch (call.method) {
          'works' || 'listen' => true,
          'canBeOnTime' => onTime,
          'maker' => 'honor',
          'pick' => pick!(),
          _ => null,
        };
      });
      NotificationService.opened.value = null;
      await Adhan.init();
    });
    tearDown(() async {
      await messenger.handlePlatformMessage('korrasti/adhan', const StandardMethodCodec().encodeMethodCall(const MethodCall('sounding')), (_) {});
      messenger.setMockMethodCallHandler(channel, null);
      Adhan.works.value = false;
    });
    Future<void> fromPhone(String method, [Object? arg]) =>
        messenger.handlePlatformMessage('korrasti/adhan', const StandardMethodCodec().encodeMethodCall(MethodCall(method, arg)), (_) {});

    test('the plan says when, whose voice, and what the note reads', () async {
      final at = DateTime(2026, 6, 21, 15, 36);
      await Adhan.plan(prefs: on.copyWith(fajrFile: 'b.mp3', volume: AdhanVolume.quiet), calls: [(prayer: 'asr', at: at), (prayer: 'fajr', at: at)], lang: 'ar');
      final plan = jsonDecode(asked.last.arguments as String) as Map;
      expect((plan['volume'], plan['evenSilent'], plan['stop']), (0.2, false, 'وقّف'));
      final call = (plan['calls'] as List).first as Map;
      expect((call['at'], call['key'], call['file'], call['title']), (at.millisecondsSinceEpoch, 'asr', '', 'دخل وقت العصر'));
      expect((plan['calls'] as List).last['file'], 'fajr');
    });

    test('says which prayer is being called, stops only then, and a tap opens the app about it', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(adhanSoundingProvider), isNull);
      await Adhan.stop();
      expect(asked.where((a) => a.method == 'stop'), isEmpty);
      await fromPhone('sounding', 'asr');
      expect(c.read(adhanSoundingProvider), 'asr');
      await Adhan.stop();
      expect(asked.last.method, 'stop');
      await fromPhone('sounding');
      expect(c.read(adhanSoundingProvider), isNull);
      await fromPhone('opened', 'asr');
      expect(NotificationService.opened.value, 'adhan:asr');
    });

    Future<void> show(WidgetTester tester, String lang) async {
      tester.view.physicalSize = const Size(360, 1600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: lang),
          locale: Locale(lang),
          supportedLocales: const [Locale('ar'), Locale('en')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const Scaffold(body: SingleChildScrollView(child: AdhanSettings())),
        ),
      ));
      await tester.pumpAndSettle();
    }

    for (final lang in ['ar', 'en']) {
      testWidgets('settings in $lang: asks to be on time, picks a file, prayers and volume', (tester) async {
        final l10n = AppLocalizations(Locale(lang));
        onTime = false;
        await show(tester, lang);
        // Turning it on asks for the file; without one it stays off.
        pick = () => null;
        await tester.tap(find.text(l10n.get('adhan')));
        await tester.pumpAndSettle();
        expect(AdhanPrefsNotifier().state.on, isFalse);
        pick = () => 'mine.mp3';
        await tester.tap(find.text(l10n.get('adhan')));
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        expect(find.text('mine.mp3'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.tap(find.text(l10n.get('adhanOnTimeGo')));
        expect(asked.last.method, 'askOnTime');
        expect(find.text(l10n.get('adhanHonor')), findsOneWidget);

        await tester.tap(find.widgetWithText(FilterChip, l10n.get('dhuhr')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(l10n.get('adhanVolume_loud')));
        await tester.pumpAndSettle();
        final s = AdhanPrefsNotifier().state;
        expect((s.on, s.volume, s.file), (true, AdhanVolume.loud, 'mine.mp3'));
        expect(s.prayers, {'fajr', 'asr', 'maghrib', 'isha'});

        pick = () => throw PlatformException(code: 'unplayable');
        await tester.tap(find.text(l10n.get('adhanOwnFajr')));
        await tester.pumpAndSettle();
        await tester.pump(const Duration(seconds: 6));
        await tester.pumpAndSettle();
        expect(asked.last.method, isNot('listen'));
        expect(AdhanPrefsNotifier().state.fajrFile, isNull);
      });
    }

    testWidgets('a phone that can\'t do it is not offered it', (tester) async {
      Adhan.works.value = false;
      await show(tester, 'ar');
      expect(find.byType(Text), findsNothing);
    });
  });
}
