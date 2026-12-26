import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/heart.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/heavy_days.dart';
import 'package:muslim_leader/logic/held_back.dart';
import 'package:muslim_leader/logic/light_day.dart';
import 'package:muslim_leader/logic/night_catch_up.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/rest_days.dart';
import 'package:muslim_leader/logic/swap.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/screens/calm_screen.dart';
import 'package:muslim_leader/screens/night_screen.dart';
import 'package:muslim_leader/screens/swap_screen.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ai/next_step_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  final today = DateTime.now();
  // the machine runs on UTC, so eight is before Dhuhr in the default city
  DateTime at(int hour, [int back = 0]) => DateTime(today.year, today.month, today.day - back, hour);

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x', debug: false);
    PaperSounds.muted = true;
  });
  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  DailyEntry page(int back, {bool quran = false, bool witr = false, int prayers = 0, UserRole role = UserRole.adultMale}) {
    final d = DailyEntry.createDefault('${dayKey(at(0, back))}_${role.name}_guest')..quranRead = quran;
    if (witr) d.prayerStatus['witr'] = PrayerDetails(fard: true);
    for (final k in ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'].take(prayers)) {
      d.prayerStatus[k] = PrayerDetails(fard: true);
    }
    return d;
  }

  void save(Iterable<DailyEntry> pages) => Hive.box<DailyEntry>('daily_entries').putAll({for (final d in pages) d.id: d});

  ProviderContainer container(DateTime now, {UserRole role = UserRole.adultMale, bool rest = false}) {
    Hive.box('settings').putAll({'userRole': role.index, 'locale': 'ar', 'rukhsahActive': rest});
    final c = ProviderContainer(overrides: clockAt(now));
    addTearDown(c.dispose);
    return c;
  }

  List<String> steps(ProviderContainer c) => [for (final s in c.read(nextStepsProvider)) s.id];

  group('last night', () {
    List<NightThing> left(Map<int, DailyEntry> pages, {bool quran = true}) =>
        leftLastNight(at(9), (d) => pages[DateTime.utc(today.year, today.month, today.day).difference(DateTime.utc(d.year, d.month, d.day)).inDays], quran: quran);

    test('is offered only to who usually has it, and did not write it', () {
      expect(left({}), isEmpty);
      expect(left({2: page(2, quran: true)}), isEmpty, reason: 'once is not a habit');
      final usual = {for (var i = 2; i < 6; i++) i: page(i, quran: true, witr: i < 4)};
      expect(left(usual), NightThing.values);
      expect(left(usual, quran: false), [NightThing.prayer]);
      expect(left({...usual, 1: page(1, quran: true)}), [NightThing.prayer]);
      expect(left({...usual, 0: page(0, witr: true)}), [NightThing.quran], reason: 'written after midnight');
    });

    test('has its hours: Quran until Dhuhr, prayer once the sun is up and not right before Dhuhr', () {
      final s = PrayerSchedule.of(container(at(9)).read(cityProvider), today);
      bool open(NightThing x, DateTime t) => isOpenNow(x, s, t);
      final dawn = s.fajr.add(const Duration(minutes: 5)), late = s.dhuhr.subtract(const Duration(minutes: 5));
      expect([open(NightThing.quran, dawn), open(NightThing.quran, late), open(NightThing.quran, s.dhuhr)], [true, true, false]);
      expect([open(NightThing.prayer, dawn), open(NightThing.prayer, s.sunrise), open(NightThing.prayer, at(9)), open(NightThing.prayer, late)], [false, false, true, false]);
    });

    test('the coach offers it in the morning only, not on rest days nor to children', () {
      for (final role in UserRole.values) {
        save([for (var i = 2; i < 6; i++) page(i, quran: true, witr: true, role: role)]);
      }
      expect(steps(container(at(8))), contains('night'));
      expect(steps(container(at(20))), isNot(contains('night')));
      expect(steps(container(at(8), role: UserRole.adultFemale)), contains('night'));
      expect(steps(container(at(8), role: UserRole.adultFemale, rest: true)), isNot(contains('night')));
      expect(steps(container(at(8), role: UserRole.child)), isNot(contains('night')));
      // last night was one of her days of rest: nothing of it was left
      Hive.box('settings').put(RestDays.key, const RestDays().begin(at(12, 3)).end(at(7)).encode());
      expect(steps(container(at(8), role: UserRole.adultFemale)), isNot(contains('night')));
      final c = container(at(8));
      c.read(nightDoneProvider.notifier)
        ..set(NightThing.quran, true)
        ..set(NightThing.prayer, true);
      expect(steps(c), isNot(contains('night')));
      expect(NightDoneNotifier('guest', dayKey(at(0, -1))).state, isEmpty, reason: 'a new morning');
    });
  });

  group('heavy days', () {
    bool heavy({Map<int, int> percents = const {}, HeartDoc heart = const HeartDoc(), List<HeldEntry> held = const []}) => heavyLately(
          at(10),
          pageOf: (d) {
            for (final i in percents.keys) {
              if (dayKey(at(0, i)) == dayKey(d)) return page(i, prayers: 1)..waterIntake = percents[i]!;
            }
            return null;
          },
          percentOf: (p) => p.waterIntake,
          heart: heart,
          held: held,
        );

    test('three in a row, by the mood, the reasons, or half of the usual', () {
      expect(heavy(), isFalse);
      final low = HeartDoc(moods: {for (var i = 1; i <= 3; i++) dayKey(at(0, i)): {'night': '😔'}});
      expect(heavy(heart: low), isTrue);
      expect(heavy(heart: HeartDoc(moods: {...low.moods}..remove(dayKey(at(0, 2))))), isFalse, reason: 'one day apart breaks it');
      expect(heavy(held: [for (var i = 1; i <= 3; i++) (at: at(12, i), why: HeldBack.tired)]), isTrue);
      expect(heavy(held: [for (var i = 1; i <= 3; i++) (at: at(12, i), why: HeldBack.phone)]), isFalse);
      final usual = {for (var i = 4; i < 12; i++) i: 60};
      expect(heavy(percents: {...usual, 1: 20, 2: 30, 3: 10}), isTrue);
      expect(heavy(percents: {...usual, 1: 20, 2: 45, 3: 10}), isFalse);
      expect(heavy(percents: {...usual, 1: 20, 3: 10}), isFalse, reason: 'a closed journal says nothing');
      expect(heavy(percents: {1: 5, 2: 5, 3: 5}), isFalse, reason: 'nothing to compare with yet');
    });

    test('lead to an offer, never to a light day, and a no holds for a week', () {
      final c = container(at(8));
      final log = c.read(heldBackProvider.notifier);
      for (var i = 1; i <= 3; i++) {
        log.add(HeldBack.sad, at(12, i));
      }
      expect(steps(c).first, 'light_offer');
      expect(c.read(lightLeftProvider), 0);
      final step = c.read(nextStepsProvider).first;
      c.read(stepSnoozeProvider.notifier).snooze(step, at(10));
      expect(steps(c), isNot(contains('light_offer')));
      expect(c.read(stepSnoozeProvider)['light_offer'], at(0, -7));
      final after = container(at(8));
      Hive.box('settings').delete('stepSnooze');
      after.read(lightDaysProvider.notifier).start(at(10, 2));
      expect(steps(after), isNot(contains('light_offer')), reason: 'they just had one');
    });
  });

  group('the swap', () {
    const swap = Swap(from: SwapFrom.phone, to: SwapTo.twoRakahs, at: SwapAt.isha, place: SwapPlace.home);

    test('is kept on this phone, for this account, and undone cleanly', () {
      final n = SwapNotifier('a')..set(swap);
      n.mark(today, true);
      n.mark(today, true);
      expect(SwapNotifier('a').state!.done, {dayKey(today)});
      expect(SwapNotifier('b').state, isNull);
      n.mark(today, false);
      expect(SwapNotifier('a').state!.done, isEmpty);
      n.set(null);
      expect(SwapNotifier('a').state, isNull);
      expect(Swap.read({'to': 'quran'}), isNull);
      expect([SwapNotifier.keyFor('a'), NightDoneNotifier.keyFor('a')].any(CloudBackup.isBackedUp), isFalse);
    });

    test('never puts a voluntary prayer after Fajr or Asr', () {
      expect([for (final x in SwapAt.values) if (!x.fits(SwapTo.twoRakahs)) x], [SwapAt.fajr, SwapAt.asr]);
      expect(SwapAt.values.every((x) => x.fits(SwapTo.quran)), isTrue);
    });

    test('comes up at its time, and says only the good half', () {
      Hive.box('settings').put(SwapNotifier.keyFor('guest'), swap.toJson());
      final isha = PrayerSchedule.of(container(at(9)).read(cityProvider), today).isha;
      expect(steps(container(at(9))), isNot(contains('swap')));
      final c = container(isha.add(const Duration(minutes: 30)));
      final step = c.read(nextStepsProvider).firstWhere((s) => s.id == 'swap');
      expect('${step.args}', isNot(contains('الموبايل')));
      expect(steps(container(isha.add(const Duration(minutes: 30)), role: UserRole.adultFemale, rest: true)), isNot(contains('swap')));
      c.read(swapProvider.notifier).mark(today, true);
      expect(steps(c), isNot(contains('swap')));
    });
  });

  Future<ProviderContainer> open(WidgetTester t, Widget home, {DateTime? now, UserRole role = UserRole.adultMale, Size size = const Size(400, 2600)}) async {
    Hive.box('settings').putAll({'userRole': role.index, 'locale': 'ar'});
    t.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: clockAt(now ?? at(8)),
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('ar')],
        home: home,
      ),
    ));
    await t.pump(const Duration(seconds: 1));
    return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
  }

  Future<void> tap(WidgetTester t, String text) async {
    await t.ensureVisible(find.text(text).last);
    await t.tap(find.text(text).last);
    await t.pump();
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester t) async {
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  testWidgets('from the note to the page, and both made up', (t) async {
    save([for (var i = 2; i < 6; i++) page(i, quran: true, witr: true)]);
    final c = await open(t, const Scaffold(body: SingleChildScrollView(child: NextStepCard())));
    c.read(pinnedStepProvider.notifier).state = 'night';
    await t.pump(const Duration(seconds: 1));
    await tap(t, 'أعوّضه');
    expect(find.byType(NightScreen), findsOneWidget);
    expect(find.text('رواه مسلم 747'), findsOneWidget);
    await tap(t, 'قريته');
    await tap(t, 'صلّيته');
    expect(find.text('ربنا يتقبّل'), findsOneWidget);
    expect(find.text('وردك من القرآن'), findsOneWidget, reason: 'the cards stay to be unticked');
    expect(c.read(dailyEntryProvider).quranRead, isFalse, reason: 'today has its own');
    await close(t);
  });

  testWidgets('calm: the words, sitting, breathing by itself, and once more', (t) async {
    for (final size in const [Size(400, 900), Size(320, 560)]) {
      await open(t, const CalmScreen(), role: size.width > 350 ? UserRole.adultMale : UserRole.adultFemale, size: size);
      expect(find.text('أعوذ بالله من الشيطان الرجيم'), findsOneWidget);
      await tap(t, 'قلتها');
      expect(find.text(size.width > 350 ? 'واقف؟ اقعد' : 'واقفة؟ اقعدي'), findsOneWidget);
      await tap(t, 'قعدت');
      expect(find.byType(BreathRing), findsOneWidget);
      for (var i = 0; i < 55; i++) {
        await t.pump(const Duration(seconds: 1));
      }
      expect(find.byType(BreathRing), findsNothing);
      await tap(t, 'لسه، نعيد تاني');
      expect(find.text('أعوذ بالله من الشيطان الرجيم'), findsOneWidget);
      await close(t);
    }
  });

  testWidgets('an agreement from beginning to end, and back', (t) async {
    for (final width in const [400.0, 320.0]) {
      await Hive.box('settings').clear();
      final c = await open(t, const SwapScreen(), size: Size(width, 3200));
      expect(find.text('اتفقنا'), findsNothing);
      await tap(t, 'حاجة تانية');
      await t.enterText(find.byKey(const ValueKey('swapOwn')), 'القهوة بالليل');
      await t.pump();
      await tap(t, 'أستغفر شوية');
      await tap(t, 'بعد العصر');
      await tap(t, 'أصلّي ركعتين');
      expect(find.text('بعد العصر'), findsNothing);
      await tap(t, 'بعد العشا');
      await tap(t, 'في البيت');
      await tap(t, 'اتفقنا');
      expect(find.text('القهوة بالليل'), findsOneWidget);
      await tap(t, 'عملتها النهارده');
      expect(find.text('عملتها 1 مرة لحد دلوقتي'), findsOneWidget);
      await tap(t, 'أغيّر الاتفاق');
      await tap(t, 'بعد المغرب');
      await tap(t, 'اتفقنا');
      expect(c.read(swapProvider)!.done, hasLength(1), reason: 'another hour goes on from there');
      await tap(t, 'أنهي الاتفاق');
      expect(c.read(swapProvider), isNull);
      await tap(t, 'تراجع');
      expect(c.read(swapProvider)!.at, SwapAt.maghrib);
      await close(t);
    }
  });
}
