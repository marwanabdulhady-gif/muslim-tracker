import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/adhkar.dart';
import 'package:muslim_leader/data/cities.dart' show cityById;
import 'package:muslim_leader/data/quran/day_verses.dart';
import 'package:muslim_leader/data/quran/quran_text.dart';
import 'package:muslim_leader/data/revelation.dart';
import 'package:muslim_leader/data/verse_acts.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_score.dart' show isCustomTodoKey;
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/bayti_provider.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/adhkar_screen.dart';
import 'package:muslim_leader/screens/baqarah_screen.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/mushaf_screen.dart';
import 'package:muslim_leader/screens/reset_screen.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/family/bayti_card.dart';
import 'package:muslim_leader/widgets/habits/sleep_sunnah.dart';
import 'package:muslim_leader/widgets/revelation/revelation_line.dart';
import 'package:muslim_leader/widgets/room/day_doors.dart';
import 'package:muslim_leader/widgets/room/verse_act.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  late QuranText quran;
  final day = DateTime(2026, 12, 28); // the day of 17:53
  final ar = AppLocalizations(const Locale('ar'));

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
    quran = await QuranText.load();
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
    await openTestBoxes();
  });
  setUp(() async {
    showsUnreviewed = true;
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
    Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99, 'locale': 'ar', 'lastSeenDay': DateTime.now().toIso8601String().substring(0, 10)});
    RoomHome.opened = false;
  });
  tearDownAll(Hive.close);

  group('the words', () {
    test('a verse is cut from the app\'s own Quran, whole words and no stopping mark at its ends', () {
      for (final (at, w) in allWords) {
        if (!w.isVerse) {
          expect(w.text.trim(), w.text, reason: at);
          if (w.line.isNotEmpty) expect(w.text, contains(w.line), reason: at);
          continue;
        }
        final whole = quran.ayah(w.surah, w.ayah), words = w.words(quran);
        expect(whole, contains(words), reason: '$at ${w.surah}:${w.ayah}');
        expect(words, isNot(contains(RegExp('[ۚۗۖۘۙ]'))), reason: '$at ${w.surah}:${w.ayah} goes over a stop');
        expect(words, contains(w.short(quran)), reason: at);
      }
    });

    test('the parts are the ones meant', () {
      // the letters alone: how the marks over them are ordered can differ
      String bare(Word w) => w.words(quran).replaceAll(RegExp('[\u064B-\u0652\u0670\u0640]'), '');
      String of(String page, [int i = 0]) => bare(pageWords[page]![i].word);
      expect(of('prayer'), startsWith('إن الصلاة كانت'));
      expect(of('money'), endsWith('قواما'));
      expect(of('parents'), startsWith('وقل رب ارحمهما'));
      expect(of('water'), 'وكلوا واشربوا ولا تسرفوا');
      expect(of('knowledge'), 'وقل رب زدني علما');
      expect(of('knowledge', 1), isNot(contains('بسم الله الر')), reason: 'not the basmala before it');
      expect(bare(doorVerses['sad']!), startsWith('ألا بذكر'));
      expect(bare(doorSayings['sad']!), allOf(startsWith('لا '), endsWith('الظالمين')));
    });

    test('each has where it is from, and none is marked reviewed yet', () {
      for (final (at, w) in allWords) {
        if (!identical(w, seekWord) && !w.isVerse) expect(w.source, matches(RegExp(r'\d')), reason: at);
        expect(w.reviewed, isFalse, reason: 'flip it only after a qualified review: $at');
        expect(w.meaning, isNotEmpty, reason: at);
      }
    });

    test('a public build shows none that is not reviewed', () {
      showsUnreviewed = false;
      expect(pageWords.keys.where(RevelationLine.has), isEmpty);
      expect(WakeNote.due(DateTime(2026, 12, 28, 7), day, PrayerSchedule.of(cityById(null), day)), isFalse);
    });

    test('every verse of the day has its two things to do', () {
      for (final v in dayVerses) {
        expect(verseActs['${v.surah}:${v.ayah}'], hasLength(2), reason: '${v.surah}:${v.ayah}');
      }
    });

    test('open tanween is given the letters the font has', () {
      expect(openTanween('سِنَة\u065E'), 'سِنَة\u08F1');
      expect(openTanween('abc'), 'abc');
    });
  });

  Future<void> wait(WidgetTester t, [int n = 5]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 500));
    }
  }

  Future<ProviderContainer> open(WidgetTester t, {DateTime? at, Widget? home, UserRole role = UserRole.adultMale, Size size = const Size(390, 844), double text = 1, String lang = 'ar', bool still = true}) async {
    final now = at ?? DateTime(2026, 12, 28, 15, 40);
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Hive.box('settings').putAll({'userRole': role.index, 'locale': lang});
    await t.pumpWidget(ProviderScope(
      overrides: [...clockAt(now), currentDateProvider.overrideWith((ref) => now), nextStepsProvider.overrideWith((ref) => const [])],
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: lang),
        locale: Locale(lang),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (c, child) => MediaQuery(data: MediaQuery.of(c).copyWith(disableAnimations: still, textScaler: TextScaler.linear(text)), child: child!),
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

  Future<void> page(WidgetTester t, ProviderContainer c, String id) async {
    c.read(roomPageProvider.notifier).state = id;
    await wait(t);
  }

  Future<void> tap(WidgetTester t, Finder it) async {
    await t.ensureVisible(it);
    await wait(t, 1);
    await t.tap(it);
    await wait(t, 2);
  }

  Map<String, bool> mine(ProviderContainer c) => {for (final e in c.read(dailyEntryProvider).roleSpecificTasks.entries) if (isCustomTodoKey(e.key)) e.key: e.value};

  Widget inPage(Widget child) => Scaffold(body: SingleChildScrollView(child: Padding(padding: const EdgeInsets.all(12), child: child)));

  group('the line of revelation', () {
    for (final still in [true, false]) {
      testWidgets('closed, then open with a step for the day (${still ? 'still' : 'moving'})', (t) async {
        final c = await open(t, still: still);
        await page(t, c, 'prayer');
        expect(find.byType(RevelationLine), findsOneWidget);
        expect(find.text(ar.get('gentleStep')), findsNothing);
        await t.tap(find.byType(RevelationLine));
        await wait(t, 3);
        final step = pageWords['prayer']!.first.step.of('ar');
        expect(find.text(step), findsOneWidget);
        await tap(t, find.text('+ ${ar.get('gentleAdd')}'));
        expect(c.read(dailyEntryProvider).roleSpecificTasks[step], isFalse);
        expect(find.text('✓ ${ar.get('gentleAdded')}'), findsOneWidget);
        await tap(t, find.text(ar.get('gentleMore')));
        expect(find.text(pageWords['prayer']![1].step.of('ar')), findsOneWidget);
        await close(t);
      });
    }

    testWidgets('not on the prayers in days of rest, nor in a public build', (t) async {
      Hive.box('settings').put('rukhsahActive', true);
      final c = await open(t, role: UserRole.adultFemale);
      await page(t, c, 'prayer');
      expect(find.byType(RevelationLine), findsNothing);
      await close(t);
      showsUnreviewed = false;
      Hive.box('settings').delete('rukhsahActive');
      RoomHome.opened = false;
      final c2 = await open(t);
      await page(t, c2, 'tasks');
      expect(find.byType(RevelationLine), findsNothing);
      await close(t);
    });
  });

  group('the doors', () {
    final next = find.byWidgetPredicate((w) => w is Text && {for (final k in const ['rsRead', 'calmSaid', 'rsWill', 'rsMoved', 'rsLeft', 'calmEnough']) ar.get(k)}.contains(w.data));
    Future<int> steps(WidgetTester t) async {
      var n = 0;
      while (next.evaluate().isNotEmpty && n < 9) {
        await t.tap(next.last);
        await wait(t, 2);
        n++;
      }
      return n;
    }

    testWidgets('a verse, what to say, and then the three steps there were', (t) async {
      await open(t, home: const ResetScreen(ResetDoor.worry));
      expect(find.textContaining(doorVerses['worry']!.words(quran)), findsOneWidget);
      expect(await steps(t), 5);
      expect(find.text(ar.get('calmBetter')), findsOneWidget);
      await close(t);
    });

    testWidgets('without reviewed words, only the three', (t) async {
      showsUnreviewed = false;
      await open(t, home: const ResetScreen(ResetDoor.slip));
      expect(find.text(ar.get('rsLeave')), findsOneWidget);
      expect(await steps(t), 3);
      await close(t);
    });

    testWidgets('seeking refuge from whispers comes once', (t) async {
      await open(t, home: const ResetScreen(ResetDoor.whispers));
      await tap(t, find.text(ar.get('rsWhichWhispers')));
      expect(await steps(t), 4);
      await close(t);
    });
  });

  group('the verse and what to do with it', () {
    testWidgets('one is chosen, changed, written by hand, and asked about at night', (t) async {
      final c = await open(t, home: inPage(const Column(children: [VerseActPart(DayVerse(17, 53, 0))])));
      final first = verseActs['17:53']!.first.of('ar');
      await tap(t, find.text(first));
      expect(mine(c), {first: false});
      await tap(t, find.text(ar.get('actChange')));
      expect(mine(c), isEmpty, reason: 'changing it leaves nothing behind');
      await t.enterText(find.byType(TextField), 'أكلّم أخويا');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await wait(t, 2);
      expect(mine(c), {'أكلّم أخويا': false});
      await close(t);

      final night = await open(t, at: DateTime(2026, 12, 28, 21), home: inPage(const NightClose()));
      expect(find.textContaining('أكلّم أخويا'), findsOneWidget);
      await tap(t, find.text(ar.get('actLater')));
      expect(find.text(ar.get('actLaterSaid')), findsOneWidget);
      expect(mine(night), {'أكلّم أخويا': false}, reason: 'it goes on to tomorrow with the other to-dos');
      await close(t);
    });
  });

  group('sleep', () {
    testWidgets('two ticks kept for the day, and the adhkar open from there', (t) async {
      await open(t, at: DateTime(2026, 12, 28, 21), home: inPage(const SleepSunnah(color: Colors.indigo)));
      await t.tap(find.textContaining(ar.get('slWudu')));
      await wait(t, 2);
      expect((Hive.box('settings').get('sleepSteps') as Map)['done'], ['wudu']);
      await tap(t, find.text(ar.get('slOpen')));
      expect(find.byType(AdhkarScreen), findsOneWidget);
      expect(find.textContaining(ar.fmt('slOf', {'n': 1, 'm': adhkarFor(AdhkarTime.sleep).length})), findsOneWidget);
      await close(t);
    });

    test('the waking words come from Fajr to Dhuhr, once', () {
      final s = PrayerSchedule.of(cityById(null), day);
      expect(WakeNote.due(s.fajr.subtract(const Duration(minutes: 1)), day, s), isFalse);
      expect(WakeNote.due(s.fajr.add(const Duration(minutes: 1)), day, s), isTrue);
      expect(WakeNote.due(s.dhuhr.add(const Duration(minutes: 1)), day, s), isFalse);
      Hive.box('settings').put('wakeSaid', '2026-12-28');
      expect(WakeNote.due(s.fajr.add(const Duration(minutes: 1)), day, s), isFalse);
    });
  });

  group('the home corner', () {
    testWidgets('is offered to a man once, and opens only by him', (t) async {
      final c = await open(t);
      await page(t, c, 'family');
      expect(find.text(ar.get('btAsk')), findsOneWidget);
      await tap(t, find.text(ar.get('usNo')));
      expect(find.text(ar.get('btAsk')), findsNothing);
      c.read(baytiProvider.notifier).open();
      await page(t, c, 'bayti');
      expect(find.byType(BaytiCard), findsOneWidget);
      await close(t);
    });

    testWidgets('a woman keeps her own corner, and is not offered his', (t) async {
      final c = await open(t, role: UserRole.adultFemale);
      await page(t, c, 'family');
      expect(find.text(ar.get('btAsk')), findsNothing);
      await close(t);
    });

    testWidgets('Al-Baqarah has its own place, apart from the reader\'s', (t) async {
      Hive.box('settings').put('mushafPage', 300);
      final c = await open(t, home: const BaqarahScreen());
      c.read(baytiProvider.notifier).stopAt(142);
      await wait(t, 1);
      await tap(t, find.text(ar.get('bqOpen')));
      final mushaf = t.widget<MushafScreen>(find.byType(MushafScreen));
      expect((mushaf.surah, mushaf.ayah), (2, 142));
      mushaf.onPage!(quran.pageOf(2, 142) + 1);
      expect(c.read(baytiProvider).ayah, quran.pages[quran.pageOf(2, 142)].first.from);
      mushaf.onPage!(quran.pageOf(2, 286) + 1);
      expect(c.read(baytiProvider).finished, isTrue);
      expect(MushafScreen.lastPage, 300);
      await close(t);
    });

    test('stays on this phone', () {
      for (final k in ['verseAct', 'sleepSteps', 'wakeSaid']) {
        expect(CloudBackup.isBackedUp(k), isFalse, reason: k);
      }
      // «بيتي» goes up with the account's backup, only the account's own (cloud_backup_test)
      expect(CloudBackup.isBackedUp(BaytiNotifier.keyFor('x')), isFalse);
    });
  });

  group('fits', () {
    for (final (size, text, lang, role) in [
      (const Size(320, 568), 1.0, 'ar', UserRole.adultFemale),
      (const Size(360, 720), 1.6, 'ar', UserRole.adultMale),
      (const Size(390, 844), 1.0, 'en', UserRole.adultMale),
    ]) {
      testWidgets('$size x$text $lang', (t) async {
        Hive.box('settings').put('habits', ['quran', 'tasks', 'parents', 'knowledge', 'fitness', 'selfCare', 'water', 'money', 'habit:sleep']);
        final c = await open(t, size: size, text: text, lang: lang, role: role);
        for (final id in [...pageWords.keys.where((k) => k != 'bayti'), 'habit:sleep']) {
          await page(t, c, id);
          final line = find.byType(RevelationLine);
          if (line.evaluate().isNotEmpty) await t.tap(line, warnIfMissed: false);
          await wait(t, 2);
          expect(t.takeException(), isNull, reason: id);
        }
        await close(t);
        for (final w in [const ResetScreen(ResetDoor.worry), const AdhkarScreen(AdhkarTime.sleep), const BaqarahScreen()]) {
          await open(t, size: size, text: text, lang: lang, role: role, home: w);
          await close(t);
        }
        Hive.box('settings').put(BaytiNotifier.keyFor('guest'), {'on': true});
        await open(t, size: size, text: text, lang: lang, home: inPage(const BaytiCard()));
        await close(t);
      });
    }
  });
}
