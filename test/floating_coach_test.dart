import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/moments.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/data/encouragements.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/companion.dart' show TalkLevel;
import 'package:muslim_leader/logic/day_story.dart';
import 'package:muslim_leader/logic/floating_asks.dart';
import 'package:muslim_leader/logic/floating_talk.dart';
import 'package:muslim_leader/logic/make_up.dart';
import 'package:muslim_leader/logic/prayer_rest.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/rest_plant.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/companion_provider.dart';
import 'package:muslim_leader/providers/garden_provider.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/screens/reset_screen.dart' show ResetDoor;
import 'package:muslim_leader/services/floating_coach.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/companion/floating_acts.dart';
import 'package:muslim_leader/widgets/companion/floating_arc.dart';
import 'package:muslim_leader/widgets/companion/floating_life.dart';
import 'package:muslim_leader/widgets/companion/floating_pictures.dart';
import 'package:muslim_leader/widgets/companion/floating_questions.dart';
import 'package:muslim_leader/widgets/companion/floating_settings.dart';
import 'package:muslim_leader/widgets/companion/floating_things.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide UserResponse;

import 'helpers/test_helper.dart';

/// When a planned question comes up next.
int _nextOf(Map ask, int now) => (ask['times'] as List).cast<int>().firstWhere((t) => t > now, orElse: () => 1 << 60);

void main() {
  final en = AppLocalizations(const Locale('en')), ar = AppLocalizations(const Locale('ar'));
  DailyEntry empty() => DailyEntry.createDefault('2026-12-23');

  test('no drink is offered in the fasting hours of Ramadan', () {
    // 1 Ramadan 1448 is about 8 February 2027.
    final city = cities.first;
    expect(fastingHours(city, DateTime(2026, 12, 26)), isEmpty);
    final hours = fastingHours(city, DateTime(2027, 2, 14));
    expect(hours.length, inInclusiveRange(20, 25));
    final s = PrayerSchedule.of(city, DateTime(2027, 2, 14));
    expect(hours.first, [s.fajr.millisecondsSinceEpoch, s.maghrib.millisecondsSinceEpoch]);
  });

  test('the coming prayers are in order, with their names', () {
    final now = DateTime(2026, 12, 26, 12);
    final all = comingPrayers(cities.first, now, ar);
    expect(all, hasLength(70));
    final times = [for (final p in all) p[0] as int];
    expect(times, [...times]..sort());
    expect(all.first.skip(1), ['fajr', ar.get('fajr')]);
  });

  test('the string of lanterns has the four doors, in the app’s own words', () {
    expect(floatingDoors.keys, ResetDoor.values.take(4).map((d) => d.name));
    for (final l10n in [en, ar]) {
      for (final her in [false, true]) {
        for (final door in floatingDoors.keys) {
          expect(l10n.get('rsDoor_$door', her: her), isNot(contains('rsDoor_')));
        }
        expect(floatingArcWords(l10n, her: her).keys, [for (final door in floatingDoors.keys) 'door_$door', 'arc_quiet', 'good_night']);
      }
    }
    expect(ar.get('floatGoodNight'), 'تصبح على خير');
    expect(ar.get('floatGoodNight', her: true), 'تصبحي على خير');
  });

  testWidgets('a lantern lit and a lantern dark are two pictures, as big as the phone expects', (tester) async {
    await tester.runAsync(() async {
      final lit = await drawFloatingLantern(floatingDoors['worry']!, lit: true, ratio: 2);
      final dark = await drawFloatingLantern(floatingDoors['worry']!, lit: false, ratio: 2);
      expect(lit, isNot(dark));
      expect((await decodeImageFromList(lit)).width, 120);
    });
  });

  test('its words when held down fit him and her', () {
    for (final key in quietWords.values) {
      for (final l in [en, ar]) {
        expect(quietWord(l, key, her: true), isNot(key));
        expect(quietWord(l, key, her: false), isNot(key));
      }
    }
    expect(quietWord(ar, 'quietEnd', her: true), isNot(quietWord(ar, 'quietEnd', her: false)));
  });

  group('the story of the day', () {
    test('an empty day has nothing to tell', () {
      expect(dayStory(empty(), ar, role: UserRole.adultMale), isEmpty);
    });

    test('tells what was done, and only that', () {
      final d = empty()
        ..prayerStatus['fajr'] = PrayerDetails(fard: true)
        ..prayerStatus['dhuhr'] = PrayerDetails(fard: true)
        ..quranPages = 3
        ..azkar['morning'] = true
        ..mainTask = 'خلص العرض'
        ..mainTaskCompleted = true
        ..waterIntake = 4
        ..roleSpecificTasks['غسلت العربية'] = true
        ..roleSpecificTasks['مكالمة البنك'] = false;
      final said = [for (final l in dayStory(d, ar, role: UserRole.adultMale)) l.text];
      expect(said, ['الصلاة: الفجر، الظهر', 'صفحات قرآن: 3', ar.get('morningAzkar'), 'خلص العرض', 'غسلت العربية', 'كوبايات مية: 4']);
    });

    test('a task that is not finished, notes and other people’s chores stay out', () {
      final d = empty()
        ..mainTask = 'Finish slides'
        ..reflection = 'a hard day'
        ..roleSpecificTasks['cooking'] = true;
      expect(dayStory(d, en, role: UserRole.adultMale), isEmpty);
      expect(dayStory(d, en, role: UserRole.adultFemale).single.text, 'Cooking');
    });

    test('moments of the day come in, empty ones do not', () {
      final at = DateTime(2026, 12, 23, 14);
      final said = dayStory(
        empty(),
        en,
        role: UserRole.adultMale,
        moments: [Moment(id: 'a', at: at, text: 'Coffee with Ali'), Moment(id: 'b', at: at, kind: 'photo', photo: 'x.jpg')],
        tell: (m) => m.text,
      );
      expect([for (final l in said) l.text], ['Coffee with Ali']);
    });
  });

  group('what the coach asks about', () {
    final city = cities.first;
    PrayerSchedule on(DateTime day) => PrayerSchedule.of(city, day);
    final morning = DateTime(2026, 12, 23, 0, 30);
    List<FloatingAsk> plan({DateTime? now, DailyEntry? today, DailyEntry? yesterday, Set<String>? habits, TalkLevel level = TalkLevel.normal, int days = 1, bool late = false}) =>
        planAsks(scheduleOf: on, now: now ?? morning, level: level, today: today, yesterday: yesterday, habits: habits, days: days, late: late);

    test('every prayer is asked about inside its time, more than once', () {
      final s = on(morning);
      for (final level in TalkLevel.values) {
        for (final a in plan(level: level).where((a) => a.about == 'prayer' && a.day.day == 23)) {
          final (from, to) = s.windowOf(a.key)!;
          expect(a.times.length, greaterThanOrEqualTo(2), reason: a.key);
          expect(a.times.first.isAfter(from) && a.times.last.isBefore(to), isTrue, reason: a.key);
          expect(a.until.isAfter(to), isFalse, reason: a.key);
        }
      }
      int rounds(TalkLevel l) => plan(level: l).fold(0, (n, a) => n + a.times.length);
      expect(rounds(TalkLevel.little), lessThan(rounds(TalkLevel.normal)));
      expect(rounds(TalkLevel.normal), lessThan(rounds(TalkLevel.lots)));
    });

    test('what is written already, or not followed, isn’t asked about', () {
      final d = empty()
        ..prayerStatus['asr'] = PrayerDetails(fard: true)
        ..azkar['evening'] = true
        ..quranRead = true;
      final keys = {for (final a in plan(today: d, yesterday: d)) if (a.day.day == 23) a.key};
      expect(keys, {'fajr', 'dhuhr', 'maghrib', 'isha', 'azkar_morning'});
      expect({for (final a in plan(habits: const {'prayer'})) a.about}, {'prayer'});
      expect(plan(habits: const {'water'}), isEmpty);
    });

    test('a prayer that went by is asked about once more, and only where that is wanted', () {
      expect(plan().where((a) => a.about == 'late').map((a) => a.key), isNot(contains('late_dhuhr')));
      final asks = plan(late: true), s = on(morning);
      final late = asks.firstWhere((a) => a.key == 'late_dhuhr' && a.day.day == 23);
      expect((late.times.length, late.after), (1, '2026-12-23 dhuhr'));
      expect(late.times.single, s.windowOf('dhuhr')!.$2.add(const Duration(minutes: 30)));
      expect(late.until, s.isha);
      expect(asks.any((a) => a.key == 'late_isha'), isFalse);
      final d = empty()..prayerStatus['dhuhr'] = PrayerDetails(fard: true);
      expect(plan(late: true, today: d).any((a) => a.key == 'late_dhuhr' && a.day.day == 23), isFalse);
      // It may be answered as soon as its time begins.
      expect(asks.firstWhere((a) => a.key == 'asr' && a.day.day == 23).from, s.asr);
    });

    test('last night’s Isha stays open after midnight, on its own day', () {
      final now = on(DateTime(2026, 12, 22)).isha.add(const Duration(hours: 3, minutes: 50));
      final a = plan(now: now).firstWhere((a) => a.key == 'isha');
      expect(a.id, '2026-12-22 isha');
    });

    test('each question has something to encourage with, and Fajr’s hadith isn’t for Dhuhr', () {
      for (final a in plan().where((a) => a.about != 'late')) {
        expect(a.encouragement, isNotEmpty, reason: a.key);
      }
      expect(plan().firstWhere((a) => a.key == 'dhuhr').encouragement.map((e) => e.id), isNot(contains('bardayn')));
      expect(encouragements.every((e) => e.sourceAr.isNotEmpty && e.sourceEn.isNotEmpty), isTrue);
    });
  });

  test('every question has its lines from tender to firm, for him and for her', () {
    for (final key in askKeys) {
      final count = key.startsWith('azkar') || key == 'quran' ? Tone.values.length : 2 * (Tone.values.length + 1);
      for (final (lang, her) in [('ar', false), ('ar', true), ('en', false)]) {
        for (final name in ['', 'سارة']) {
          final lines = askLines(key, what: 'العصر', name: name, lang: lang, her: her);
          expect(lines.toSet(), hasLength(count), reason: key);
          expect(lines.join(), isNot(contains('{')));
        }
      }
      final him = askLines(key, what: '', name: '', lang: 'ar', her: false), her = askLines(key, what: '', name: '', lang: 'ar', her: true);
      for (var i = 0; i < count; i++) {
        expect(her[i], isNot(him[i]), reason: '$key $i');
      }
    }
    expect((laterReplies.length, doneReplies.length), (Tone.values.length, Tone.values.length));
  });

  test('its lines for each moment fit him and her, and leave the minutes to the phone', () {
    for (final MapEntry(:key, value: say) in momentLines.entries) {
      for (final (lang, her) in [('ar', false), ('ar', true), ('en', false)]) {
        for (final name in ['', 'سارة']) {
          final line = say.named(name).of(lang, her: her);
          expect(line, isNot(contains('{n}')), reason: key);
          expect(line.replaceAll(RegExp(r'\{[pqtcgm]\}'), ''), isNot(contains('{')), reason: key);
        }
      }
    }
    expect(momentLines['say_urgent_firm']!.of('ar', her: true), isNot(contains('وحش')));
  });

  test('the plant of rest only grows, and begins again when it is full', () {
    expect([for (final n in [0, 1, 11, 12, 13, 25]) (RestPlant(n).now, RestPlant(n).grown)], [(0, 0), (1, 0), (11, 0), (0, 1), (1, 1), (1, 2)]);
    for (var i = 1; i <= RestPlant.full; i++) {
      expect(RestPlant.growthOf(i), greaterThan(RestPlant.growthOf(i - 1)));
    }
  });

  test('what it says by itself is short, never blames, and fits him and her', () {
    for (final her in [false, true]) {
      final words = lifeWords(ar, her: her);
      expect(words.keys.toSet(), lifeWords(en, her: her).keys.toSet());
      for (final MapEntry(:key, :value) in words.entries) {
        expect(value, isNot(anyOf(contains('{'), contains('life_'))), reason: key);
        expect(value.length, lessThan(36), reason: key);
        expect(value, isNot(anyOf(contains('كتير'), contains('ضيّع'), contains(' ليه'))), reason: key);
      }
    }
    expect(lifeWords(ar, her: true)['life_search'], isNot(lifeWords(ar, her: false)['life_search']));
  });

  test('a rest covers its days and not the day it ends', () {
    final rest = PrayerRest(DateTime(2026, 12, 23), DateTime(2026, 12, 26));
    expect([for (var d = 22; d <= 26; d++) rest.covers(DateTime(2026, 12, d, 13))], [false, true, true, true, false]);
  });

  test('warnings are quoted, and only for prayers', () {
    final asks = planAsks(scheduleOf: (d) => PrayerSchedule.of(cities.first, d), now: DateTime(2026, 12, 23), level: TalkLevel.normal, days: 1);
    for (final a in asks) {
      expect(a.warnings.isNotEmpty, a.about == 'prayer', reason: a.key);
      expect(a.encouragement.any((e) => e.about == 'warning'), isFalse);
    }
  });

  group('the switch in settings', () {
    late Map<String, Object?> phone;
    late List<String> calls;
    late Map<Object?, Object?> saved;
    var written = <Object?>[], plans = <Object?>[], art = <Map<Object?, Object?>>[];

    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      HttpOverrides.global = TestHttpOverrides();
      await initializeDateFormatting();
      // Supabase listens for links; nothing answers here.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('com.llfbandit.app_links/events'), (_) async => null);
      SharedPreferences.setMockInitialValues({});
      await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
      await openTestBoxes();
    });
    tearDownAll(Hive.close);
    setUp(() async {
      await Hive.box('settings').clear();
      await Hive.box<DailyEntry>('daily_entries').clear();
      phone = {'allowed': false, 'isOn': false};
      calls = [];
      saved = {};
      written = [];
      plans = [];
      art = [];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('muslim_leader/floating'), (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'turnOn':
            return phone['isOn'] = phone['allowed'];
          case 'turnOff' || 'clear':
            phone['isOn'] = false;
          case 'save':
            saved = call.arguments as Map;
          case 'written':
            written = call.arguments as List;
          case 'saveArt':
            art.add(call.arguments as Map);
          case 'plan':
            plans.add(call.arguments);
        }
        return phone[call.method];
      });
    });

    late WidgetRef ref;
    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(ProviderScope(
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate, DefaultMaterialLocalizations.delegate, DefaultWidgetsLocalizations.delegate],
          home: Scaffold(body: Consumer(builder: (_, r, __) {
            ref = r;
            return const FloatingCoachRow();
          })),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      Supabase.instance.client.auth.stopAutoRefresh(); // started by coming back to the app
      await tester.pump(const Duration(seconds: 12));
    }

    /// Lets the pictures be drawn: real time, and the fonts never come here.
    Future<void> drawn(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump(const Duration(seconds: 1));
      }
    }

    testWidgets('asks for the permission first, and turns on when it comes back allowed', (tester) async {
      await open(tester);
      await tester.tap(find.text(en.get('floatOn')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(calls, isNot(contains('askPermission')));
      await tester.tap(find.text(en.get('floatAskGo')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(calls, contains('askPermission'));
      expect(calls, isNot(contains('turnOn')));

      phone['allowed'] = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await drawn(tester, () => calls.contains('turnOn'));
      expect(calls.indexOf('save'), lessThan(calls.indexOf('turnOn')));
      expect(calls, contains('turnOn'));
      for (final name in ['orb', 'day', 'new_day', 'open', 'hide']) {
        expect((saved[name] as Uint8List).sublist(1, 4), 'PNG'.codeUnits, reason: name);
      }
      expect((saved['words'] as Map)['orbLabel'], en.get('floatOrb'));
      expect((saved['words'] as Map)['quiet_hour'], en.get('quietHour'));
      expect(jsonDecode((saved['words'] as Map)['prayers'] as String), hasLength(70));

      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(en.get('floatOn')));
      await tester.pump(const Duration(seconds: 1));
      expect(calls.last, 'turnOff');
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('answers given outside the app are written on their own days', (tester) async {
      await open(tester);
      phone['isOn'] = true;
      final now = DateTime.now();
      String id(DateTime d, String key) => '${dayKey(d)} $key';
      final yesterday = DateTime(now.year, now.month, now.day - 1);
      final late = PrayerSchedule.of(ref.read(cityProvider), yesterday).isha.add(const Duration(minutes: 20));
      phone['answers'] = [
        {'id': id(now, 'quran'), 'at': now.millisecondsSinceEpoch},
        {'id': id(now, 'azkar_morning'), 'at': now.millisecondsSinceEpoch},
        {'id': id(yesterday, 'isha'), 'at': late.millisecondsSinceEpoch},
        {'id': id(now, 'water.1'), 'at': now.millisecondsSinceEpoch},
        {'id': id(now, 'water.2'), 'at': now.millisecondsSinceEpoch},
        {'id': id(yesterday, 'water.3'), 'at': late.millisecondsSinceEpoch},
        {'id': id(yesterday, 'late_dhuhr'), 'at': late.millisecondsSinceEpoch},
        {'id': id(yesterday, 'margin_asr'), 'at': late.millisecondsSinceEpoch},
      ];
      final toMakeUp = ref.read(makeUpProvider).leftOf('asr');
      final writing = writeFloatingAnswers(ref);
      await tester.runAsync(() => writing);
      final today = ref.read(dailyEntryProvider);
      expect((today.quranRead, today.azkar['morning']), (true, true));
      final isha = ref.read(dailyEntryProvider.notifier).pageOf(yesterday)!.prayerStatus['isha']!;
      expect((isha.fard, isha.onTime), (true, true));
      expect((today.waterIntake, ref.read(dailyEntryProvider.notifier).pageOf(yesterday)!.waterIntake), (2, 1));
      expect(ref.read(dailyEntryProvider.notifier).pageOf(yesterday)!.prayerStatus['dhuhr']!.fard, isTrue);
      expect(ref.read(dailyEntryProvider.notifier).pageOf(yesterday)!.prayerStatus['asr']?.fard, isNot(true));
      expect(ref.read(makeUpProvider).leftOf('asr'), toMakeUp + 1);
      expect(written, hasLength(7)); // the margin was told on its own, before
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('a leaf from outside the app grows the plant of rest, once', (tester) async {
      await open(tester);
      phone['isOn'] = true;
      final now = DateTime.now();
      phone['answers'] = [
        {'id': '${dayKey(now)} leaf.1', 'at': now.millisecondsSinceEpoch},
        {'id': '${dayKey(now)} leaf.2', 'at': now.millisecondsSinceEpoch},
      ];
      final before = ref.read(dailyEntryProvider).toJson();
      await tester.runAsync(() => writeFloatingAnswers(ref));
      expect(ref.read(restPlantProvider).leaves, 2);
      expect(Hive.box('settings').get(RestPlant.key), 2);
      expect(calls.where((c) => c == 'written'), hasLength(2));
      expect(ref.read(dailyEntryProvider).toJson(), before, reason: 'the day and its worship are not touched');
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('how lively it is, and after how long it speaks, are the user’s to choose', (tester) async {
      phone['isOn'] = true;
      await open(tester);
      await drawn(tester, () => find.text(en.get('life_lively')).evaluate().isNotEmpty);
      for (final (label, lives, after) in [('life_calm', Liveliness.calm, 40), ('life_still', Liveliness.still, 40), ('life_lively', Liveliness.lively, 40)]) {
        await tester.ensureVisible(find.text(en.get(label)));
        await tester.tap(find.text(en.get(label)));
        await tester.pump(const Duration(milliseconds: 300));
        expect((FloatingLifePrefs.load().lives, FloatingLifePrefs.load().after), (lives, after));
        expect(find.text(en.get('lifeAfter')), lives == Liveliness.still ? findsNothing : findsOneWidget);
      }
      await tester.ensureVisible(find.text('60'));
      await tester.tap(find.text('60'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(FloatingLifePrefs.load().after, 60);
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('asking stops when it is switched off', (tester) async {
      await open(tester);
      phone['isOn'] = true;
      ref.read(companionPrefsProvider.notifier).set(const CompanionPrefs(asks: false));
      expect(await tester.runAsync(() => updateFloatingAsks(ref)), isFalse);
      expect(plans.single, isNull);
      // The coach itself still moves.
      await drawn(tester, () => FloatingAct.values.every((act) => art.any((a) => a['name'] == 'act_${act.name}')));
      final names = {for (final a in art) a['name']};
      expect(names, containsAll([for (final act in FloatingAct.values) 'act_${act.name}']));
      expect(names.any((n) => '$n'.startsWith('ask_')), isFalse);
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('the questions are set before any picture, and drawing goes on where it stopped', (tester) async {
      await open(tester);
      phone['isOn'] = true;
      phone['art'] = ['not_yet'];
      expect(await tester.runAsync(() => updateFloatingAsks(ref)), isTrue);
      expect(calls, contains('plan'));
      expect(calls, isNot(contains('saveArt')));
      await drawn(tester, () => art.length > 2);
      expect(art.first['name'], 'act_wave');
      expect((art.first['picture'] as Uint8List).sublist(1, 4), 'PNG'.codeUnits);

      // Asked for again meanwhile: not drawn twice. Switched off: it stops.
      await tester.runAsync(() => updateFloatingAsks(ref));
      expect(calls.where((c) => c == 'art'), hasLength(1));
      await tester.runAsync(FloatingCoach.turnOff);
      final names = [for (final a in art) a['name']];
      expect(names.toSet(), hasLength(names.length));
      expect(names, isNot(contains('not_yet')));
      final since = DateTime.now();
      await drawn(tester, () => DateTime.now().difference(since).inSeconds >= 1);
      expect(art.length, lessThanOrEqualTo(names.length + 1));
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('the next question’s pictures come right after the coach itself', (tester) async {
      await open(tester);
      phone['isOn'] = true;
      final have = [for (final a in FloatingAct.values) 'act_${a.name}', 'peek', for (final d in floatingDoors.keys) ...['lantern_$d', 'lantern_${d}_dark'], ...floatingArcWords(en, her: false).keys, ...lifePictures(en, her: false).keys, 'asleep', 'act_cover', 'act_asleep', 'heart', for (var i = 0; i <= RestPlant.full; i++) 'pot_$i', for (final s in floatingSigns) 'sign_$s', 'sheet', 'bed', 'quick_calm', 'quick_tasbih', 'leave_me', 'next', 'better', 'go_tasbih', 'go_move', 'go_night', 'more', 'now_water', 'now_azkar', 'now_talk', 'undo', 'undo_cup', ...quietWords.keys, for (final q in ['water', 'azkar', 'talk']) 'quick_$q'];
      phone['art'] = have;
      await tester.runAsync(() => updateFloatingAsks(ref));
      final now = DateTime.now().millisecondsSinceEpoch;
      final asks = (jsonDecode((plans.single as Map)['asks'] as String) as List).cast<Map>();
      final soonest = asks.map((a) => _nextOf(a, now)).reduce((a, b) => a < b ? a : b);
      // two asks can fall due at the same moment: either may be drawn first
      final next = {for (final a in asks) if (_nextOf(a, now) == soonest) 'ask_${a['key']}_0'};
      await drawn(tester, () => art.isNotEmpty);
      expect(next, contains(art.first['name']));
      await tester.runAsync(FloatingCoach.turnOff);
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('coming back without it explains what to do', (tester) async {
      await open(tester);
      await tester.tap(find.text(en.get('floatOn')));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(find.text(en.get('floatAskGo')));
      await tester.pump(const Duration(milliseconds: 500));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(en.get('floatBlocked')), findsOneWidget);
      await tester.tap(find.text(en.get('floatAppInfo')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(calls.last, 'appInfo');
      expect(calls, isNot(contains('turnOn')));
      await tester.tap(find.text(en.get('floatRetry')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(calls.last, 'askPermission');

      // The phone closed the app meanwhile: the steps are still there.
      await tester.pumpWidget(const SizedBox());
      await open(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining(en.get('floatStep3')), findsOneWidget);
      phone['allowed'] = true;
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await drawn(tester, () => calls.contains('turnOn'));
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining(en.get('floatStep3')), findsNothing);
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('draws nothing while off, and goes away in the children’s journal', (tester) async {
      await open(tester);
      await updateFloatingCoach(ref);
      expect(calls, isNot(contains('save')));

      phone = {'allowed': true, 'isOn': true};
      ref.read(userRoleProvider.notifier).setRole(UserRole.child);
      await updateFloatingCoach(ref);
      expect(calls.last, 'clear');
      await close(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    test('other platforms never ask the phone', () async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      expect(await FloatingCoach.isOn(), isFalse);
      debugDefaultTargetPlatformOverride = null;
      expect(calls, isEmpty);
    });
  });
}
