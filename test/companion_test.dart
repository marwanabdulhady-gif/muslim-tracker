import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/adhkar.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/heart.dart';
import 'package:muslim_leader/data/docs/moments.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/companion.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/companion_provider.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/screens/adhkar_screen.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/morning_screen.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/services/photos/photo_store.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/companion/companion_card.dart';
import 'package:muslim_leader/widgets/companion/photos.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide UserResponse;

import 'helpers/test_helper.dart';

/// Keeps photos in memory.
class _Photos implements PhotoStore {
  final kept = <String, Uint8List>{};
  @override
  Future<void> keep(String uid, String name, XFile from) async => kept['$uid/$name'] = await from.readAsBytes();
  @override
  Future<Uint8List?> read(String uid, String name) async => kept['$uid/$name'];
  @override
  Future<void> delete(String uid, String name) async => kept.remove('$uid/$name');
  @override
  Future<void> wipe(String uid) async => kept.clear();
}

final _dot = base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==');

void main() {
  final now = DateTime.now();
  final s = PrayerSchedule.of(cityById(null), now);
  const minute = Duration(minutes: 1);
  final morning = s.fajr.add(const Duration(hours: 1));

  group('when the coach comes by', () {
    test('one visit for each part of the day, none before Fajr', () {
      expect(visitAt(s, s.fajr.subtract(minute)), isNull);
      expect(visitAt(s, s.fajr), Visit.morning);
      expect(visitAt(s, s.dhuhr), Visit.noon);
      expect(visitAt(s, s.asr), Visit.evening);
      expect(visitAt(s, s.isha), Visit.night);
    });

    test('good morning comes at the chosen hour, but after Fajr and before Dhuhr', () {
      DateTime wake(int at) => planVisits(s, at).first.$2;
      final fits = s.fajr.add(const Duration(hours: 2)).difference(s.day).inMinutes;
      expect(wake(fits), s.day.add(Duration(minutes: fits)));
      expect(wake(0), s.fajr.add(const Duration(minutes: 45)));
      expect(wake(23 * 60).isBefore(s.dhuhr), isTrue);
      final plan = planVisits(s, 7 * 60);
      for (final (visit, at) in plan) {
        expect(visitAt(s, at), visit, reason: '$visit is asked in its own time');
      }
    });

    test('every line is written in both languages, with and without a name', () {
      final lines = [
        for (final v in Visit.values) ...[opening(v), opening(v, name: 'سلمى', task: 'x'), invitation(v).$1, invitation(v).$2],
        for (final a in [...activities, ...taskAnswers]) ...[a.name, ...a.replies],
        for (var i = 1; i <= 4; i++) ...[replyToMood(i, morning: true), replyToMood(i, morning: false)],
        ...noteReplies,
      ];
      for (final l in lines) {
        expect(l.ar, matches(RegExp('[\u0621-\u064A]')));
        expect(l.en, isNot(matches(RegExp('^[\u0621-\u064A]'))));
      }
      expect(opening(Visit.morning).ar, 'صباح الخير');
      expect(opening(Visit.morning, name: ' سلمى ').ar, 'صباح الخير يا سلمى');
    });
  });

  test('adhkar: both sets hold together', () {
    for (final m in [true, false]) {
      final list = adhkarFor(morning: m);
      expect(list.length, greaterThan(8));
      expect({for (final d in list) d.id}.length, list.length);
      expect(list.first.id, 'kursi');
      expect(list.every((d) => d.times > 0 && d.sourceAr.isNotEmpty && d.sourceEn.isNotEmpty), isTrue);
    }
    String letters(Iterable<Dhikr> l) => l.map((d) => d.text).join().replaceAll(RegExp('[^\u0621-\u064A ]'), '');
    expect(letters(adhkarFor(morning: false)), isNot(contains('أصبحنا وأصبح')));
    expect(letters(adhkarFor(morning: true)), isNot(contains('أمسينا وأمسى')));
  });

  group('in the app', () {
    late _Photos photos;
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
      Hive.box('settings').put('onboarded', true);
      NotificationService.opened.value = null;
      photos = _Photos();
    });
    tearDownAll(Hive.close);

    Future<ProviderContainer> open(WidgetTester tester, Widget home, DateTime at, {String lang = 'en'}) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 2.7;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          nowProvider.overrideWith((ref) => Stream.value(at)),
          nextStepsProvider.overrideWith((ref) => const []),
          photoStoreProvider.overrideWithValue(photos),
          photosSupportedProvider.overrideWithValue(true),
          takePhotoProvider.overrideWithValue(({required camera}) async => XFile.fromData(_dot, name: 'x.png')),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [AppLocalizations.delegate, DefaultMaterialLocalizations.delegate, DefaultWidgetsLocalizations.delegate],
          supportedLocales: const [Locale('en'), Locale('ar')],
          navigatorObservers: [paperRoutes],
          home: home,
        ),
      ));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      return ProviderScope.containerOf(tester.element(find.byType(Scaffold).first));
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 500));
      }
    }

    Future<void> close(WidgetTester tester) async {
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    }

    testWidgets('good morning comes up once, keeps the sleep and the task, and opens the day', (tester) async {
      final c = await open(tester, const HomeShell(), morning);
      await settle(tester);
      expect(find.byType(MorningScreen), findsOneWidget);
      await tester.tap(find.byType(AnswerChip).first);
      await tester.pump();
      expect(c.read(heartProvider).moodsOn(dayKey(now))['morning'], adultMoods.first.emoji);
      await tester.enterText(find.byType(TextField), 'Finish slides');
      expect(c.read(dailyEntryProvider).mainTask, 'Finish slides');
      final openDay = find.text('Open my day');
      await tester.scrollUntilVisible(openDay, 200, scrollable: find.byType(Scrollable).last);
      await tester.pump();
      await tester.tap(openDay);
      await settle(tester);
      expect(find.byType(MorningScreen), findsNothing);
      expect(c.read(visitProvider), isNull);
      expect(tester.takeException(), isNull);
      await close(tester);

      await open(tester, const HomeShell(), morning); // opened again the same morning
      await settle(tester);
      expect(find.byType(MorningScreen), findsNothing);
      await close(tester);
    });

    testWidgets('a tapped adhkar notification opens them, over anything else', (tester) async {
      NotificationService.opened.value = 'azkar_morning';
      await open(tester, const HomeShell(), morning);
      await settle(tester);
      expect(find.byType(AdhkarScreen), findsOneWidget);
      expect(find.byType(MorningScreen), findsNothing);
      expect(NotificationService.opened.value, isNull);
      await close(tester);
    });

    testWidgets('the coach asks, answers, and writes it in the day', (tester) async {
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: Column(children: [CompanionCard(), MomentsCard()]))), s.dhuhr.add(minute));
      expect(find.textContaining("How's your day going"), findsOneWidget);
      await tester.tap(find.text('Studying'));
      await settle(tester);
      expect(find.text(pickReply(activities[1].replies, now).en), findsOneWidget);
      expect(c.read(momentsProvider).on(dayKey(now)).single.kind, 'study');
      expect(find.byType(MomentTile), findsOneWidget);
      expect(find.text('Studying'), findsOneWidget); // now a line of the day
      await tester.tap(find.text('OK'));
      await settle(tester);
      expect(find.textContaining("How's your day going"), findsNothing);
      expect(tester.takeException(), isNull);
      await close(tester);
    });

    testWidgets('in the evening it asks about the main task and ticks it', (tester) async {
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: CompanionCard())), s.asr.add(minute));
      c.read(dailyEntryProvider.notifier).updateMainTask('Finish slides');
      await settle(tester);
      expect(find.textContaining('Finish slides'), findsOneWidget);
      await tester.tap(find.text('Done'));
      await settle(tester);
      expect(c.read(dailyEntryProvider).mainTaskCompleted, isTrue);
      expect(find.text(taskAnswers.first.replies.first.en), findsOneWidget);
      await close(tester);
    });

    testWidgets('a hard day is met with an offer to talk; "not now" is respected', (tester) async {
      const card = Scaffold(body: SingleChildScrollView(child: CompanionCard()));
      final c = await open(tester, card, s.isha.add(minute));
      await tester.tap(find.byType(AnswerChip).last);
      await settle(tester);
      expect(find.text('Let’s talk'), findsOneWidget);
      expect(c.read(heartProvider).moodsOn(dayKey(now))['night'], adultMoods.last.emoji);
      await close(tester);

      await Hive.box('settings').clear();
      await open(tester, card, s.isha.add(minute));
      await tester.tap(find.text('Not now'));
      await settle(tester);
      expect(find.byType(AnswerChip), findsNothing);
      await close(tester);
    });

    testWidgets('a photo of the day stays on the phone, shows, and goes when deleted', (tester) async {
      final c = await open(tester, const Scaffold(body: SingleChildScrollView(child: MomentsCard())), s.dhuhr);
      await tester.tap(find.textContaining('Photo'));
      await settle(tester);
      await tester.tap(find.text('Take a photo'));
      await settle(tester);
      expect(photos.kept.length, 1);
      final m = c.read(momentsProvider).on(dayKey(now)).single;
      expect(jsonEncode(m.toJson()).length, lessThan(200)); // only its name goes online
      expect(find.byType(KeptPhoto), findsOneWidget);
      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byTooltip('Delete'));
      await settle(tester);
      await tester.tap(find.text('Delete'));
      await settle(tester);
      expect(photos.kept, isEmpty);
      expect(c.read(momentsProvider).on(dayKey(now)), isEmpty);
      await close(tester);
    });

    testWidgets('a receipt is kept with its expense', (tester) async {
      final c = await open(
        tester,
        Scaffold(body: Consumer(builder: (context, ref, _) => TextButton(onPressed: () => showExpenseSheet(context, ref), child: const Text('open')))),
        s.dhuhr,
      );
      await tester.tap(find.text('open'));
      await settle(tester);
      await tester.enterText(find.byType(TextField).first, '45');
      await tester.tap(find.text('Photo of the receipt'));
      await settle(tester);
      await tester.tap(find.text('Take a photo'));
      await settle(tester);
      final add = find.byType(FilledButton).last;
      await tester.ensureVisible(add);
      await tester.pump();
      await tester.tap(add);
      await settle(tester);
      final id = c.read(expensesProvider).items.single.id;
      expect(photos.kept.keys.single, endsWith(receiptName(id)));
      await close(tester);
    });

    testWidgets('adhkar: tapping counts, ticks the day at the end, and picks up where it stopped', (tester) async {
      final c = await open(tester, const AdhkarScreen(morning: true), morning);
      final list = adhkarFor(morning: true);
      Future<void> say(int times) async {
        for (var i = 0; i < times; i++) {
          await tester.tapAt(tester.getCenter(find.byType(PageView)));
          await tester.pump(const Duration(milliseconds: 20));
        }
        await settle(tester);
      }

      await say(list[0].times);
      await close(tester);
      final again = await open(tester, const AdhkarScreen(morning: true), morning);
      expect(find.text('1 / ${list.length}'), findsOneWidget);
      for (final d in list.skip(1)) {
        await say(d.times);
      }
      expect(again.read(dailyEntryProvider).azkar['morning'], isTrue);
      expect(find.text('May Allah accept from you'), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(c, isNotNull);
      await close(tester);
    });
  });
}
