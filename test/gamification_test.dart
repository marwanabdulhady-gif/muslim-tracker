import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/factories/section_factory.dart';
import 'package:muslim_leader/logic/coach_tools.dart';
import 'package:muslim_leader/logic/day_score.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/khatma.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/data/docs/library.dart';
import 'package:muslim_leader/data/docs/fitness.dart';
import 'package:muslim_leader/data/training_plans.dart';
import 'package:muslim_leader/screens/section_screen.dart';
import 'package:muslim_leader/widgets/periods/period_views.dart';
import 'package:muslim_leader/data/docs/heart.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/widgets/heart/heart_widgets.dart';
import 'package:muslim_leader/widgets/family/family_widgets.dart';
import 'package:muslim_leader/widgets/change_password_sheet.dart';
import 'package:muslim_leader/widgets/delete_account_sheet.dart';
import 'package:muslim_leader/widgets/settings/fun_reminders.dart';
import 'package:muslim_leader/logic/habit_reminders.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/widgets/family/relatives_widgets.dart';
import 'package:muslim_leader/services/home_widget_sync.dart';
import 'package:muslim_leader/services/ai_coach.dart';
import 'package:muslim_leader/logic/insights.dart';
import 'package:muslim_leader/logic/offline_coach.dart';
import 'package:muslim_leader/logic/day_log.dart';
import 'package:muslim_leader/logic/bank_sms.dart';
import 'package:muslim_leader/services/local_coach.dart';
import 'package:muslim_leader/services/web_search.dart';
import 'package:muslim_leader/widgets/illustrations/figures.dart';
import 'package:muslim_leader/widgets/ai/ai_widgets.dart';
import 'package:muslim_leader/widgets/ai/coach_orb.dart';
import 'package:muslim_leader/widgets/ai/next_step_card.dart';
import 'package:muslim_leader/widgets/ai/local_model_widgets.dart';
import 'package:llamadart/llamadart.dart' show ModelCacheEntry;
import 'package:muslim_leader/logic/period_summary.dart' show weekStart;
import 'package:muslim_leader/widgets/journal/doodle_icons.dart';
import 'package:muslim_leader/widgets/journal/decor.dart';
import 'package:muslim_leader/widgets/knowledge/library_widgets.dart' show LinkChip;
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:adhan/adhan.dart' show CalculationMethod;
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/hero_header.dart';
import 'package:muslim_leader/widgets/garden/garden_card.dart';
import 'package:muslim_leader/widgets/journal/sketch.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:muslim_leader/widgets/journal/ink_text.dart';
import 'package:muslim_leader/widgets/ui/page_curl.dart';
import 'helpers/test_helper.dart';

/// Finds words or a mark that the journal draws with its own pen.
Finder findDrawn(String text) =>
    find.byWidgetPredicate((w) => (w is InkText && w.data == text) || (w is EmojiGlyph && w.emoji == text), description: 'drawn "$text"');

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();

    // Mock HTTP interactions
    HttpOverrides.global = TestHttpOverrides();
    
    // Mock SharedPreferences
    SharedPreferences.setMockInitialValues({});
    
     // Config Google Fonts to ALLOW fetching
    
    // Init Intl
    await initializeDateFormatting();

    await openTestBoxes();

    // Supabase Fake Init
    Supabase.initialize(
      url: 'https://example.supabase.co',
      anonKey: 'fake-anon-key',
      debug: false,
    );
  });

  tearDownAll(() async {
    await Hive.close();
  });

  group('DayScore', () {
    test('empty adult day is 0%', () {
      final d = DailyEntry.createDefault('2026-11-27_adultMale_guest');
      final s = DayScore.of(d, UserRole.adultMale);
      expect(s.hasanat, 0);
      expect(s.fardDone, 0);
      expect(s.progress, 0);
    });

    test('man is not penalised for household or kid keys', () {
      final d = DailyEntry.createDefault('2026-11-27_adultMale_guest');
      // 7 prayers + quran/azkar 3 + fitness + water + main task + silat + knowledge + 5 parents
      expect(DayScore.of(d, UserRole.adultMale).total, 7 + 3 + 1 + 1 + 3 + 5);
      // woman also counts the 6 household tasks
      expect(DayScore.of(d, UserRole.adultFemale).total, 7 + 3 + 1 + 1 + 3 + 5 + 6);
    });

    test('only chosen habits count', () {
      final d = DailyEntry.createDefault('2026-11-27_adultMale_guest');
      expect(DayScore.of(d, UserRole.adultMale, habits: {'prayer'}).total, 7);
      expect(DayScore.of(d, UserRole.adultMale, habits: {'prayer', 'water'}).total, 8);
    });

    test('on-time prayers earn a bonus', () {
      final d = DailyEntry.createDefault('2026-11-27_adultMale_guest');
      d.prayerStatus['asr'] = PrayerDetails(fard: true, onTime: true);
      expect(DayScore.of(d, UserRole.adultMale).hasanat, 15);
    });

    test('fard + sunnah hasanat add up', () {
      final d = DailyEntry.createDefault('2026-11-27_adultMale_guest');
      d.prayerStatus['fajr'] = PrayerDetails(fard: true, sunnahBefore: true);
      d.quranRead = true;
      final s = DayScore.of(d, UserRole.adultMale);
      expect(s.fardDone, 1);
      expect(s.hasanat, 10 + 5 + 20); // onTime defaults to false
    });

    test('child stars count prayers, quran, azkar and activities', () {
      final d = DailyEntry.createDefault('2026-11-27_child_guest');
      d.prayerStatus['fajr'] = PrayerDetails(fard: true);
      d.azkar['morning'] = true;
      d.roleSpecificTasks['play'] = true;
      expect(DayScore.of(d, UserRole.child).stars, 3);
    });
  });

  group('PrayerSchedule', () {
    final s = PrayerSchedule.of(cityById('jeddah'), DateTime(2026, 11, 27));

    test('times are in order', () {
      expect(s.fajr.isBefore(s.sunrise), isTrue);
      expect(s.sunrise.isBefore(s.dhuhr), isTrue);
      expect(s.dhuhr.isBefore(s.asr), isTrue);
      expect(s.asr.isBefore(s.maghrib), isTrue);
      expect(s.maghrib.isBefore(s.isha), isTrue);
      expect(s.isha.isBefore(s.nextFajr), isTrue);
    });

    test('windows and states', () {
      final midAsr = s.asr.add(const Duration(minutes: 30));
      expect(s.currentFard(midAsr), 'asr');
      expect(s.isOnTime('asr', midAsr), isTrue);
      expect(s.stateOf('dhuhr', midAsr), PrayerState.passed);
      expect(s.stateOf('maghrib', midAsr), PrayerState.upcoming);
      expect(s.nextFard(midAsr), 'maghrib');
      // Isha stays "current" until the next Fajr
      expect(s.isOnTime('isha', s.isha.add(const Duration(hours: 4))), isTrue);
    });

    test('unknown city falls back to the first city', () {
      expect(cityById('nowhere').id, cities.first.id);
    });
  });

  group('DailyEntry.copyWith', () {
    test('changing one field keeps every other field', () {
      final d = DailyEntry.createDefault('2026-11-27_adultMale_guest')
        ..familyTiesName = 'Mama'
        ..fitnessActivity = 'walking'
        ..salawatCount = 40;
      final c = d.copyWith(quranSurah: 'الكهف');
      expect(c.quranSurah, 'الكهف');
      expect(c.familyTiesName, 'Mama');
      expect(c.fitnessActivity, 'walking');
      expect(c.salawatCount, 40);
    });

    test('new fields survive JSON round-trip', () {
      final d = DailyEntry.createDefault('x')
        ..salawatCount = 12
        ..reflection = 'الحمد لله';
      final back = DailyEntry.fromJson(d.toJson());
      expect(back.salawatCount, 12);
      expect(back.reflection, 'الحمد لله');
      // old cloud data without the new keys still loads
      final old = DailyEntry.fromJson({'id': 'y'});
      expect(old.salawatCount, 0);
      expect(old.reflection, '');
    });
  });

  group('Khatma', () {
    DailyEntry day(String date, int pages) =>
        DailyEntry.createDefault('${date}_adultMale_guest')..quranPages = pages;

    test('progress and today portion', () {
      final plan = KhatmaPlan(start: DateTime(2026, 11, 20), days: 30, startPage: 1);
      final history = [day('2026-11-20', 20), day('2026-11-21', 20), day('2026-11-22', 0)];
      final live = day('2026-11-27', 5);
      final k = computeKhatma(plan, history, live, DateTime(2026, 11, 27));
      expect(k.currentPage, 45); // 40 before today + 5 today
      expect(k.daysLeft, 23); // 30 - 7 elapsed
      expect(k.todayGoal, ((604 - 40) / 23).ceil());
      expect(k.juz, 3);
    });

    test('juz lookup', () {
      expect(juzOfPage(1), 1);
      expect(juzOfPage(21), 1);
      expect(juzOfPage(22), 2);
      expect(juzOfPage(604), 30);
    });
  });

  group('Library', () {
    test('logging units, progress and auto-finish', () {
      final n = LibraryNotifier();
      n.add(LibItem(id: 'b', type: LibType.book, title: 'Book', total: 30, createdAt: DateTime(2026)));
      expect(n.setUnits('b', '2026-11-27', 10), isFalse);
      expect(n.state.first.done, 10);
      expect(n.state.first.progress, closeTo(1 / 3, 0.001));
      // reaching the total finishes it
      expect(n.setUnits('b', '2026-11-28', 20), isTrue);
      expect(n.state.first.finished, isTrue);
      // lowering again un-finishes it
      n.setUnits('b', '2026-11-28', 5);
      expect(n.state.first.finished, isFalse);
      n.remove('b');
      expect(n.state, isEmpty);
    });

    test('JSON round-trip', () {
      final i = LibItem(id: 'x', type: LibType.course, title: 'C', author: 'A', total: 12, color: 3, createdAt: DateTime(2026), log: const {'2026-11-28': 2});
      final back = LibItem.fromJson(i.toJson());
      expect(back.type, LibType.course);
      expect(back.total, 12);
      expect(back.unitsOn('2026-11-28'), 2);
    });
  });

  group('Fitness', () {
    test('minutes per sport and custom sports', () {
      final n = FitnessNotifier();
      expect(n.setMinutes('2026-11-28', 'walking', 20), 20);
      expect(n.setMinutes('2026-11-28', 'swimming', 30), 50);
      expect(n.setMinutes('2026-11-28', 'walking', 0), 30);
      final s = n.addSport('Padel', '🎾');
      expect(n.state.sports.any((e) => e.id == s.id), isTrue);
      n.removeSport(s.id);
      expect(n.state.customSports, isEmpty);
    });

    test('completing plan sessions logs minutes and finishes the plan', () {
      final n = FitnessNotifier();
      n.startPlan('walk21');
      final sessions = planById('walk21')!.sessions('ar');
      for (var i = 0; i < sessions.length - 1; i++) {
        expect(n.completeSession(i, sessions.length, '2026-12-${(i % 28) + 1}', 'walking', sessions[i].minutes), isFalse);
      }
      expect(n.state.plan!.next, sessions.length - 1);
      expect(n.completeSession(sessions.length - 1, sessions.length, '2026-12-30', 'walking', 45), isTrue);
      expect(n.state.finishedPlans, contains('walk21'));
    });

    test('every plan builds sessions in both languages', () {
      for (final p in trainingPlans) {
        expect(p.sessions('ar'), isNotEmpty, reason: p.id);
        expect(p.sessions('en').length, p.sessions('ar').length, reason: p.id);
        expect(p.sessions('en').every((s) => s.minutes > 0 && s.steps.isNotEmpty), isTrue, reason: p.id);
      }
    });
  });

  test('custom to-do keys exclude built-in habit keys', () {
    expect(isCustomTodoKey('Call Khaled'), isTrue);
    for (final k in ['callParents', 'cooking', 'nap', 'knowledge_x', 'fitness_x', 'friday_kahf', 'usefulVideo']) {
      expect(isCustomTodoKey(k), isFalse, reason: k);
    }
  });

  test('GPS method choice by region', () {
    expect(methodFor(21.5, 39.2), CalculationMethod.umm_al_qura); // Jeddah
    expect(methodFor(30.0, 31.2), CalculationMethod.egyptian); // Cairo
    expect(methodFor(25.28, 51.53), CalculationMethod.qatar); // Doha
    expect(methodFor(25.2, 55.27), CalculationMethod.dubai); // Dubai
    expect(methodFor(51.5, -0.12), CalculationMethod.muslim_world_league); // London
  });

  final web = _FakeWeb();
  Widget host(UserRole role, Widget Function(BuildContext, WidgetRef) build, {FamilyGroupNotifier? family, AiCoachClient? ai, DateTime? at}) => ProviderScope(
        overrides: [
          if (at != null) ...clockAt(at),
          if (ai != null) aiClientProvider.overrideWithValue(ai),
          localCoachProvider.overrideWith((ref) => _FakeLocal()),
          webSearchProvider.overrideWithValue(web),
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(role)),
          if (family != null) familyProvider.overrideWith((ref) => family),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          home: Scaffold(body: Consumer(builder: (c, ref, _) => build(c, ref))),
        ),
      );

  testWidgets('the header shows the plant of the day and no counters', (tester) async {
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const SingleChildScrollView(child: HeroHeader())));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(DayPlant), findsOneWidget);
    expect(find.byType(StepStrip), findsOneWidget);
    expect(find.byType(SketchRing), findsNothing);
    await _drain(tester);
  });

  testWidgets('section page opens on the chosen section', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const SectionScreen(initialId: 'water')));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.text('Water Intake'), findsWidgets);
    await _drain(tester);
  });

  for (final role in UserRole.values) {
    testWidgets('${role.name} journal page builds', (tester) async {
      tester.view.physicalSize = const Size(1080, 6000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(role, (c, ref) {
        final data = ref.watch(dailyEntryProvider);
        return SingleChildScrollView(
          child: Column(children: [for (final d in SectionFactoryProvider.getFactory(role).sections(c, ref, data)) Builder(builder: d.build)]),
        );
      }));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(find.text('Water Intake'), findsOneWidget);
      await _drain(tester);
    });
  }

  for (final role in UserRole.values) {
    testWidgets('${role.name} week and month views build', (tester) async {
      tester.view.physicalSize = const Size(1080, 6000);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(host(role, (c, ref) => const SingleChildScrollView(
            child: Column(children: [PeriodSwitch(), WeekView(), MonthView()]),
          )));
      await tester.pump(const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(find.text('Week'), findsOneWidget);
      expect(find.byType(WeekView), findsOneWidget);
      await _drain(tester);
    });
  }

  test('mood check-ins: set, replace, clear, average', () {
    final n = HeartNotifier();
    n.setMood('2026-11-28', 'morning', '😄');
    n.setMood('2026-11-28', 'noon', '😔');
    expect(n.state.moodsOn('2026-11-28'), {'morning': '😄', 'noon': '😔'});
    expect(n.state.lastMood('2026-11-28'), '😔');
    expect(n.state.avgScore('2026-11-28'), 2.5);
    n.setMood('2026-11-28', 'noon', '😔'); // same again clears it
    expect(n.state.lastMood('2026-11-28'), '😄');
    expect(currentMoodSlot(DateTime(2026, 1, 1, 13)).id, 'noon');
    expect(currentMoodSlot(DateTime(2026, 1, 1, 22)).id, 'night');
    expect(currentMoodSlot(DateTime(2026, 1, 1, 6)).id, 'morning');
    n.dispose();
  });

  test('niyyah: renew, undo, custom actions survive a round trip', () {
    final n = HeartNotifier();
    expect(n.toggleNiyyah('d', 'prayer'), isTrue);
    expect(n.toggleNiyyah('d', 'work'), isTrue);
    expect(n.toggleNiyyah('d', 'work'), isFalse);
    expect(n.state.renewedOn('d'), {'prayer'});
    n.addCustom('السواقة', 'أوصل أهلي بأمان', '🚗');
    final back = HeartDoc.fromJson(n.state.toJson());
    expect(back.items.length, builtInNiyyat.length + 1);
    expect(back.items.last.name('ar'), 'السواقة');
    expect(back.renewedOn('d'), {'prayer'});
    n.removeCustom(back.items.last.key);
    expect(n.state.custom, isEmpty);
    n.dispose();
  });

  test('family: create, members, cheers, publish (in memory)', () async {
    final b = MemoryFamilyBackend();
    final n = FamilyGroupNotifier(b);
    await Future<void>.delayed(Duration.zero);
    expect(n.state.signedIn, isTrue);
    expect(n.state.family, isNull);
    expect(await n.create('Home', 'Dad', '🧔'), isNull);
    expect(n.state.family!.name, 'Home');
    b.people.add(const FamilyMember(userId: 'mom', name: 'Mom', avatar: '👩'));
    b.cheers.add(Cheer(id: 'x', fromUser: 'mom', toUser: 'me', emoji: '👏', message: 'Proud of you!', seen: false, at: DateTime.now()));
    await n.load();
    expect(n.state.members.length, 2);
    expect(n.state.unseen, 1);
    expect(n.state.nameOf('mom'), 'Mom');
    expect(await n.cheer('mom', '🤲', 'May Allah accept'), isNull);
    expect(b.cheers.where((c) => c.toUser == 'mom').single.emoji, '🤲');
    await n.markAllSeen();
    expect(n.state.unseen, 0);
    // invites: one person, asking only, the keeper says yes or no
    expect(n.state.iKeep, isTrue);
    expect(inviteIn('come read with me: k7qm pxrw 9dht 4nab'), 'K7QM-PXRW-9DHT-4NAB');
    expect(inviteIn('A1B2C3'), isNull);
    expect((await n.ask('WRONG', 'x', '🙂')).status, JoinStatus.notFound);
    expect((await n.ask('A1B2C3', 'x', '🙂')).status, JoinStatus.oldCode);
    final code = await n.makeInvite();
    expect((await n.ask(code, 'x', '🙂')).status, JoinStatus.asked);
    expect((await n.ask(code, 'x', '🙂')).status, JoinStatus.notFound, reason: 'an invite is for one person');
    b.asks.add(const JoinRequest(userId: 'kid', name: 'Salma', avatar: '👧'));
    await n.load();
    expect(n.state.requests.single.name, 'Salma');
    expect(await n.answer('kid', true), isNull);
    expect(n.state.members.map((m) => m.userId), contains('kid'));
    expect(await n.remove('kid'), isNull);
    expect(n.state.members.map((m) => m.userId), isNot(contains('kid')));
    final out = await n.leave();
    expect(out, isNull);
    expect(n.state.family, isNull);
    n.dispose();
  });

  testWidgets('mood, niyyah and family cards build', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final fam = FamilyGroupNotifier.seeded(
      MemoryFamilyBackend(),
      FamilyState(
        signedIn: true,
        myId: 'me',
        family: const FamilyGroup(id: 'f', name: 'Home', code: 'A1B2C3'),
        members: const [
          FamilyMember(userId: 'me', name: 'Dad', avatar: '🧔'),
          FamilyMember(userId: 'mom', name: 'Mom', avatar: '👩'),
        ],
        today: const {'mom': MemberDay(percent: 60, fard: 4, mood: '🙂')},
        inbox: [Cheer(id: '1', fromUser: 'mom', toUser: 'me', emoji: '👏', message: 'Keep going!', seen: true, at: DateTime(2026))],
      ),
    );
    await tester.pumpWidget(host(
      UserRole.adultMale,
      (c, ref) => const SingleChildScrollView(child: Column(children: [MoodCard(), NiyyahCard(), FamilyCard()])),
      family: fam,
    ));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.text('Mood through the day'), findsOneWidget);
    expect(find.text('Renew your intention'), findsOneWidget);
    expect(find.text('Mom'), findsWidgets); // her tile, and her place on the rug
    expect(find.text('Keep going!'), findsOneWidget);
    // pick a mood
    await tester.tap(find.byWidgetPredicate((w) => w is EmojiGlyph && w.emoji == '😄').first);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Great'), findsWidgets);
    await tester.pump(const Duration(seconds: 4));
    await _drain(tester);
  });

  test('new password rules', () {
    expect(passwordProblem('old-pass-1', 'short', 'short'), 'pwTooShort');
    expect(passwordProblem('old-pass-1', 'new-pass-1', 'new-pass-2'), 'pwMismatch');
    expect(passwordProblem('same-pass-1', 'same-pass-1', 'same-pass-1'), 'pwSameAsOld');
    expect(passwordProblem('old-pass-1', 'new-pass-1', 'new-pass-1'), isNull);
  });

  testWidgets('change-password sheet checks input before calling the server', (tester) async {
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const ChangePasswordSheet()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Save new password'), findsOneWidget);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'old-pass-1');
    await tester.enterText(fields.at(1), 'new-pass-1');
    await tester.enterText(fields.at(2), 'new-pass-2');
    await tester.tap(find.text('Save new password'));
    await tester.pump();
    expect(find.text("The two passwords don't match"), findsOneWidget);
    await _drain(tester);
  });

  testWidgets('delete-account sheet explains, and needs the password', (tester) async {
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const DeleteAccountSheet()));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('cannot be undone'), findsOneWidget);
    await tester.tap(find.text('Delete for good'));
    await tester.pump();
    expect(find.text('The current password is wrong'), findsOneWidget);
    await _drain(tester);
  });

  test('habit nudges: water every N hours, skip what is done, weekly family call', () {
    final now = DateTime(2026, 11, 26, 13, 30); // Thursday
    const prefs = ReminderPrefs(water: true, waterEvery: 3, waterFrom: 9, waterTo: 21, exercise: true, exerciseAt: 18 * 60, silat: true, silatDay: DateTime.friday, silatAt: 19 * 60);
    final plan = planHabitNudges(prefs, now, const TodaySoFar());
    final waterToday = plan.where((n) => n.kind == Nudge.water && n.when.day == 26).map((n) => n.when.hour).toList();
    expect(waterToday, [15, 18, 21]); // 9 and 12 already passed
    expect(plan.where((n) => n.kind == Nudge.water && n.when.day == 27).length, 5); // 9,12,15,18,21
    expect(plan.where((n) => n.kind == Nudge.exercise).map((n) => n.when.day), [26, 27, 28]);
    final silat = plan.where((n) => n.kind == Nudge.silat).toList();
    expect(silat.single.when, DateTime(2026, 11, 27, 19));
    expect(plan.map((n) => n.id).toSet().length, plan.length); // unique ids

    // goal reached today → no more water / exercise nudges today
    final quiet = planHabitNudges(prefs, now, const TodaySoFar(waterCups: 8, fitnessMinutes: 20));
    expect(quiet.where((n) => n.when.day == 26 && n.kind != Nudge.silat), isEmpty);
    // nothing on → nothing planned
    expect(planHabitNudges(const ReminderPrefs(), now, const TodaySoFar()), isEmpty);
    // every message has both languages
    for (final list in nudgeTexts.values) {
      for (final t in list) {
        expect(t.title('ar').isNotEmpty && t.body('en').isNotEmpty, isTrue);
      }
    }
  });

  testWidgets('friendly nudges card toggles and shows options', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const SingleChildScrollView(child: FunRemindersCard())));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Friendly nudges'), findsOneWidget);
    expect(find.text('Drink water'), findsOneWidget);
    expect(find.textContaining('Try it'), findsNothing);
    await tester.tap(findDrawn('😴').first);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(Hive.box('settings').get('remindWater'), isTrue);
    expect(find.textContaining('Try it'), findsOneWidget);
    expect(find.text('2h'), findsOneWidget);
    await tester.tap(find.text('3h'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(Hive.box('settings').get('remindWaterEvery'), 3);
    await tester.tap(find.textContaining('Try it'));
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 1));
    await _drain(tester);
  });

  test('relatives: plan, mark, who to nudge never picks someone who passed away', () {
    final n = RelativesNotifier();
    n.add('منى', 'maternalAunt');
    n.add('جدتي فاطمة', 'grandmother', passedAway: true);
    n.add('أحمد', 'brother');
    final mona = n.state.people[0], fatma = n.state.people[1], ahmed = n.state.people[2];
    expect(n.state.living.map((r) => r.name), ['منى', 'أحمد']);
    expect(n.state.remembered.single.name, 'جدتي فاطمة');

    // nobody reached yet → someone living, never the one who passed away
    for (final d in ['2026-11-20', '2026-11-26']) {
      expect(n.state.whoToNudge(d)!.passedAway, isFalse);
    }
    // reached Mona earlier → Ahmed is due
    n.mark('2026-11-20', mona.id, TieWay.call);
    expect(n.state.whoToNudge('2026-11-26')!.id, ahmed.id);
    // planned for today and not reached → that person first
    n.togglePlan('2026-11-26', mona.id);
    expect(n.state.whoToNudge('2026-11-26')!.id, mona.id);
    n.mark('2026-11-26', mona.id, TieWay.visit);
    expect(n.state.whoToNudge('2026-11-26')!.id, ahmed.id);
    // duaa doesn't count as "last contact"
    n.mark('2026-11-26', fatma.id, TieWay.duaa);
    expect(n.state.lastContact(fatma.id), isNull);
    // same way again clears it
    n.mark('2026-11-26', mona.id, TieWay.visit);
    expect(n.state.doneOn('2026-11-26').containsKey(mona.id), isFalse);
    // round trip
    final back = RelativesDoc.fromJson(n.state.toJson());
    expect(back.people.length, 3);
    expect(back.planOn('2026-11-26'), [mona.id]);
    // everyone passed away → nobody to nudge about
    expect(const RelativesDoc(people: [Relative(id: 'x', name: 'x', relation: 'father', passedAway: true)]).whoToNudge('d'), isNull);
    n.remove(mona.id);
    expect(n.state.planOn('2026-11-26'), isEmpty);
    n.dispose();
  });

  test('family nudge names a living relative, or stays general', () {
    final now = DateTime(2026, 11, 26, 10); // Thursday
    const prefs = ReminderPrefs(silat: true, silatDay: DateTime.friday, silatAt: 19 * 60);
    final named = planHabitNudges(prefs, now, const TodaySoFar(silatName: 'منى')).single;
    expect(named.text.title('ar') + named.text.body('ar'), contains('منى'));
    final general = planHabitNudges(prefs, now, const TodaySoFar()).single;
    expect(general.text.body('ar'), isNot(contains('{name}')));
    for (final t in nudgeTexts[Nudge.silat]!) {
      expect('${t.titleAr}${t.bodyAr}', isNot(contains('تيتة')));
    }
  });

  testWidgets('relatives panel: plan someone and mark a call', (tester) async {
    tester.view.physicalSize = const Size(1080, 4000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    late WidgetRef r;
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) {
      r = ref;
      return const SingleChildScrollView(child: RelativesPanel());
    }));
    await tester.pump(const Duration(seconds: 1));
    r.read(relativesProvider.notifier).add('Mona', 'maternalAunt');
    r.read(relativesProvider.notifier).add('Grandpa', 'grandfather', passedAway: true);
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Who will you reach today?'), findsOneWidget);
    expect(find.textContaining('Grandpa'), findsOneWidget);
    await tester.tap(find.text('Mona'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('How will you reach them?'), findsOneWidget);
    await tester.tap(findDrawn('📞'));
    await tester.pump(const Duration(seconds: 1));
    expect(findDrawn('Called ✓'), findsOneWidget);
    expect(r.read(dailyEntryProvider).silatRahim, isTrue);
    expect(r.read(dailyEntryProvider).familyTiesName, 'Mona');
    await tester.pump(const Duration(seconds: 3));
    await _drain(tester);
  });

  test('home-screen widget snapshot', () {
    final e = DailyEntry.createDefault('2026-11-26_adultMale', mainTask: 'مراجعة سورة الكهف');
    e.prayerStatus['fajr'] = PrayerDetails(fard: true);
    e.prayerStatus['dhuhr'] = PrayerDetails(fard: true);
    e.waterIntake = 5;
    final snap = WidgetSnapshot.of(data: e, role: UserRole.adultMale, city: cityById('jeddah'), lang: 'ar', now: DateTime(2026, 11, 26, 14));
    final d = snap.toData();
    expect(d['w_fard'], 2);
    expect(d['w_water'], 5);
    expect(d['w_task'], 'مراجعة سورة الكهف');
    expect((d['w_prayer_names'] as String).split('|'), ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء', 'الفجر']);
    final times = (d['w_prayer_times'] as String).split('|').map(int.parse).toList();
    expect(times.length, 6);
    for (var i = 1; i < times.length; i++) {
      expect(times[i], greaterThan(times[i - 1])); // in order, tomorrow's Fajr last
    }
    expect(d['w_date'] as String, isNot(contains('٢'))); // western digits
    expect(HomeWidgetSync.isAddWater(Uri.parse('muslimleader://water')), isTrue);
    expect(HomeWidgetSync.isAddWater(Uri.parse('muslimleader://open')), isFalse);
    expect(HomeWidgetSync.isAddWater(null), isFalse);
  });

  DailyEntry dayOf(DateTime d, {int fard = 5, bool quran = true, int water = 8, String task = '', bool done = false, int fit = 0, String note = ''}) {
    final e = DailyEntry.createDefault('${DateFormat('yyyy-MM-dd').format(d)}_adultMale', mainTask: task);
    for (var i = 0; i < fard; i++) {
      e.prayerStatus[fardPrayers[i]] = PrayerDetails(fard: true);
    }
    e.quranRead = quran;
    e.waterIntake = water;
    e.mainTaskCompleted = done;
    e.fitnessDuration = fit;
    e.reflection = note;
    return e;
  }

  test('insights: missed prayer, Quran gap, low water, stuck task, quiet relative', () {
    final now = DateTime(2026, 12, 21, 9);
    final history = [
      for (var i = 1; i <= 7; i++)
        dayOf(now.subtract(Duration(days: i)), fard: i <= 4 ? 4 : 5, quran: i > 3, water: 3, task: i <= 3 ? 'Write the report' : 'Other', fit: i.isEven ? 20 : 0),
    ];
    const rel = RelativesDoc(people: [Relative(id: 'm', name: 'Mona', relation: 'maternalAunt'), Relative(id: 'g', name: 'Grandpa', relation: 'grandfather', passedAway: true)]);
    final found = findInsights(history: history, now: now, relatives: rel);
    final ids = found.map((i) => i.id).toList();
    expect(ids, contains('prayer_isha')); // 5th prayer missed on 4 days
    expect(found.firstWhere((i) => i.id == 'prayer_isha').args['n'], 4);
    expect(ids, contains('quran'));
    expect(ids, contains('water'));
    expect(ids, contains('task_split'));
    expect(ids, contains('relative_m')); // never the one who passed away
    expect(ids.any((i) => i == 'relative_g'), isFalse);
    expect(found.first.priority, greaterThanOrEqualTo(found.last.priority));
    // reminders already on → no "turn on" action
    final quiet = findInsights(history: history, now: now, waterRemindersOn: true, prayerRemindersOn: true);
    expect(quiet.firstWhere((i) => i.id == 'water').action, isNull);
    expect(quiet.firstWhere((i) => i.id.startsWith('prayer_')).action, isNull);
    // too little data → nothing
    expect(findInsights(history: history.take(2).toList(), now: now), isEmpty);
    // a full streak is celebrated
    final good = [for (var i = 1; i <= 5; i++) dayOf(now.subtract(Duration(days: i)))];
    expect(findInsights(history: good, now: now).map((i) => i.id), contains('streak'));
  });

  test('coach context carries numbers, never reflections', () {
    final now = DateTime(2026, 12, 21, 9);
    final history = [dayOf(now.subtract(const Duration(days: 1)), note: 'private thoughts', task: 'Gym')];
    final ctx = buildCoachContext(history: history, role: UserRole.adultMale, now: now);
    final text = ctx.toString();
    expect(text, isNot(contains('private thoughts')));
    expect(text, contains('Gym'));
    expect((ctx['days'] as List).length, 14);
    expect((ctx['days'] as List).last['logged'], isFalse); // today not logged
  });

  test('AI results parse and stay safe', () {
    final r = CoachReply.fromJson({
      'reply': 'Try a 10-minute walk.',
      'actions': [
        {'type': 'add_todo', 'label': 'Add', 'value': 'Walk 10 min'},
        {'type': 'none', 'label': '', 'value': ''},
      ],
    });
    expect(r.actions.single.value, 'Walk 10 min');
    final w = WeeklyReview.fromJson({'title': 'T', 'wins': ['a'], 'focus': [], 'goals': [{'text': 'g', 'area': 'quran'}], 'closing': 'c'});
    expect(WeeklyReview.fromJson(w.toJson()).goals.single.area, 'quran');
    final n = DailyNudge.fromJson({'title': 't', 'body': 'b', 'notify_at': '18:30', 'action': {'type': 'none', 'label': '', 'value': ''}});
    expect(n.action, isNull);
    expect(n.when(DateTime(2026, 12, 21, 9)), DateTime(2026, 12, 21, 18, 30));
    expect(n.when(DateTime(2026, 12, 21, 19)), isNull); // already past
    expect(DailyNudge.fromJson({'notify_at': '25:99'}).when(DateTime(2026, 12, 21)), isNull);
  });

  test('offline coach: every ready question answers from your own numbers, no AI', () {
    final now = DateTime(2026, 12, 21, 9);
    final history = [
      for (var i = 1; i <= 7; i++) dayOf(now.subtract(Duration(days: i)), fard: i.isEven ? 4 : 5, quran: i < 4, water: 3),
    ];
    const rel = RelativesDoc(people: [Relative(id: 'm', name: 'Mona', relation: 'maternalAunt'), Relative(id: 'g', name: 'Grandpa', relation: 'grandfather', passedAway: true)]);
    final d = CoachData(history: history, role: UserRole.adultMale, now: now, l10n: AppLocalizations(const Locale('en')), relatives: rel);
    final ar = CoachData(history: history, role: UserRole.adultMale, now: now, l10n: AppLocalizations(const Locale('ar')), relatives: rel);
    for (final id in coachPresets) {
      for (final data in [d, ar]) {
        final r = answerPreset(id, data);
        expect(r.reply, isNotEmpty, reason: id);
        expect(r.reply, isNot(contains('{')), reason: '$id: unfilled placeholder');
        for (final a in r.actions) {
          expect(a.label, isNotEmpty, reason: '$id action label');
        }
      }
    }
    expect(answerPreset('fajr', d).reply, contains('7 of the last 7'));
    expect(answerPreset('family', d).reply, contains('Mona'));
    expect(answerPreset('family', d).actions.single.value, 'm');
    expect(answerPreset('today', d).reply, contains('5 prayers'));
    expect(answerPreset('nope', d).reply, contains('didn’t catch'));
    // too little data for a week answer
    final empty = CoachData(history: const [], role: UserRole.adultMale, now: now, l10n: AppLocalizations(const Locale('en')));
    expect(answerPreset('week', empty).reply, contains('few more days'));

    // daily note: time-aware, schedules for later today
    final morning = offlineNudge(empty);
    expect(morning.title, contains('Good morning'));
    expect(morning.when(now), isNotNull);
    final noticed = offlineNudge(d);
    expect(noticed.title, 'Noticed lately'); // leads with an insight
    expect(noticed.body, isNot(contains('{')));
    final night = offlineNudge(CoachData(history: const [], role: UserRole.adultMale, now: DateTime(2026, 12, 21, 22), l10n: d.l10n));
    expect(night.when(DateTime(2026, 12, 21, 22)), isNull); // too late to notify

    // weekly review from the week's numbers
    final w = offlineReview(d, weekStart(now.subtract(const Duration(days: 1))));
    expect(w.title, isNotEmpty);
    expect(w.wins, isNotEmpty);
    expect(w.wins.first, contains('fard prayers'));
    expect(w.goals.length, lessThanOrEqualTo(3));
    expect(coachQuotes, contains(w.closing));
  });

  test('local coach: prompt carries numbers, replies are cleaned, actions fit the question', () {
    final now = DateTime(2026, 12, 21, 9);
    final d = CoachData(history: [dayOf(now.subtract(const Duration(days: 1)), note: 'secret')], role: UserRole.adultMale, now: now, l10n: AppLocalizations(const Locale('ar')));
    final p = localSystemPrompt(d);
    expect(p, contains('العامية المصرية'));
    expect(p, contains('ممنوع آيات أو أحاديث'));
    expect(p, isNot(contains('secret')));
    expect(p, isNot(contains('أرقام المستخدم'))); // only when asked about them
    expect(localSystemPrompt(d, numbers: true), allOf(contains('أرقام المستخدم'), isNot(contains('secret'))));
    expect(asksAboutSelf('إنت شايف إني ماشي كويس؟'), isTrue);
    expect(asksAboutSelf('مديري زعقلي قدام الناس'), isFalse);
    expect(asksAboutSelf('اقترح نشاط لحصة رياضيات'), isFalse); // maths, not sport
    expect(cleanLocalReply('خد بالك «حديث مش موجود» (رواه البخاري) وكمّل'), isNot(contains('«')));
    expect(cleanLocalReply('افتكر ${coachQuotes[1]}'), contains('أدومها'));
    final en = AppLocalizations(const Locale('en'));
    expect(localActionsFor('عايز أقرا قرآن أكتر', en).single.value, 'quran');
    expect(localActionsFor('I feel down and tired', en).first.value, 'mood');
    expect(localActionsFor('hello', en), isEmpty);
    expect(soundsDown('أنا مضايق'), isTrue);
    // any model from a link
    final hf = parseModelLink('https://huggingface.co/mradermacher/Nile-Chat-4B-GGUF/blob/main/Nile-Chat-4B.Q4_K_M.gguf')!;
    expect(hf.uri, 'hf://mradermacher/Nile-Chat-4B-GGUF/Nile-Chat-4B.Q4_K_M.gguf');
    expect(hf.name, 'Nile-Chat-4B.Q4_K_M');
    expect(hf.custom, isTrue);
    expect(parseModelLink('https://huggingface.co/a/b/resolve/main/sub/x.gguf?download=true')!.uri, 'hf://a/b/sub/x.gguf');
    expect(parseModelLink('hf://a/b/c.gguf')!.uri, 'hf://a/b/c.gguf');
    expect(parseModelLink('https://example.com/m.gguf')!.uri, 'https://example.com/m.gguf');
    expect(parseModelLink('https://huggingface.co/a/b'), isNull);
    expect(parseModelLink('javascript:alert(1).gguf'), isNull);
    expect(parseModelLink(''), isNull);
    // the harness: only known actions become buttons
    expect(actionFromJson({'action': 'add_todo', 'todo': 'أقرا صفحة'}, en)!.value, 'أقرا صفحة');
    expect(actionFromJson({'action': 'add_todo', 'todo': ''}, en), isNull);
    expect(actionFromJson({'action': 'open_quran', 'todo': ''}, en)!.value, 'quran');
    expect(actionFromJson({'action': 'delete_everything', 'todo': ''}, en), isNull);
    final merged = mergeActions(actionFromJson({'action': 'open_quran', 'todo': ''}, en), localActionsFor('قرآن ومية', en));
    expect(merged.map((a) => a.value), ['quran', 'water']);
    expect(parseModelLink('https://huggingface.co/a/b/blob/main/x.gguf')!.id, parseModelLink('https://huggingface.co/a/b/resolve/main/x.gguf')!.id);
  });

  test('local coach: the chat it reads takes turns and starts with the user', () {
    final h = localChatHistory([
      {'role': 'user', 'content': 'old'},
      {'role': 'assistant', 'content': 'a1'},
      {'role': 'assistant', 'content': 'a2'},
      {'role': 'user', 'content': 'q1'},
      {'role': 'assistant', 'content': 'b1'},
      {'role': 'assistant', 'content': 'b2'},
      {'role': 'user', 'content': 'q2'},
    ]);
    expect(h.map((m) => m['role']), ['user', 'assistant', 'user', 'assistant', 'user']);
    expect(h[3]['content'], 'b1\nb2');
    final long = localChatHistory([{'role': 'user', 'content': 'x' * 1300}, {'role': 'assistant', 'content': 'y' * 1300}, {'role': 'user', 'content': 'q'}]);
    expect(long.single['content'], 'q');
  });

  test('day log: only what was said, in the user’s own words', () {
    final ar = AppLocalizations(const Locale('ar'));
    for (final (q, want) in [
      ('صليت العصر ودفعت 10 ريال بنزين', '🕌 صليت العصر|💸 10 في بنزين'),
      ('النهارده صليت الضهر والعصر في المسجد وشربت 3 كوبايات مية', '🕌 صليت الظهر|🕌 صليت العصر|💧 3 كوبايات مية'),
      ('صليت الفجر متأخر والضهر في وقته', '🕌 صليت الفجر (متأخر)|🕌 صليت الظهر'),
      ('صليت العشا بس كنت سرحان', '🕌 صليت العشاء بس من غير تركيز'),
      ('كل الصلوات في وقتها الحمد لله', '🕌 صليت الفجر|🕌 صليت الظهر|🕌 صليت العصر|🕌 صليت المغرب|🕌 صليت العشاء'),
      ('قريت صفحتين قرآن وأذكار الصبح', '📖 2 صفحات قرآن|أذكار الصباح'),
      ('رحت الجيم ساعة ونص وبعدين كلمت أمي', '🏃 90 دقيقة رياضة (الجيم)|✓ كلمت أمي'),
      ('دفعت خمسين ريال في البقالة وخمسة وعشرين مواصلات', '💸 50 في البقالة|💸 25 في مواصلات'),
      ('دفعت 1,200 ريال إيجار الشقة', '💸 1200 في إيجار الشقة'),
      ('غسلت العربية وناوي أكلم أخويا بالليل', '✓ غسلت العربية|☐ تعملها بعدين: أكلم أخويا بالليل'),
      // not done, not theirs to tick
      ('ما صليتش المغرب', '☐ لسه ما صليتش المغرب'),
      ('هصلي العشا', '☐ تعملها بعدين: هصلي العشا'),
      ('صليت سنة الفجر', '✓ صليت سنة الفجر'),
      ('ما شربتش مية ولا اتمرنت', '✎ ما شربتش مية ولا اتمرنت'),
      ('مشيت من الشغل الساعة 5', '✓ مشيت من الشغل الساعة 5'),
    ]) {
      expect(DayLog.fromWords(q).describe(ar).join('|'), want, reason: q);
    }
    expect(DayLog.fromWords('دفعت 50 ريال').describe(ar).single, isNot(endsWith('في ')));
    // someone who wants to talk: nothing to tick, whatever the mode
    for (final q in ['بصنا النهارده يعني كنت مضيق و ماعملتش ه تاخرت على الشغل فانا مش عارف اعمل اي', 'أنا زهقان ومش عايز أعمل حاجة', 'متضايق ولازم أعمل إيه؟']) {
      expect(DayLog.fromWords(q).isTalk, isTrue, reason: q);
      expect(wantsTalk(q), isTrue, reason: q);
    }
    expect(wantsTalk('صليت العصر ودفعت 10 ريال بنزين'), isFalse);
    expect(DayLog.fromWords('').isEmpty, isTrue);
  });

  test('day log: a misheard sentence is asked about, never ticked', () {
    final ar = AppLocalizations(const Locale('ar')), en = AppLocalizations(const Locale('en'));
    // word for word what the phone heard, 2026-12-23
    final log = DayLog.fromWords('انا ماصلتش ولا الظهر ولا الفقر ويارييت تصلي العصر يعني انا جبت فطار انا يوسف بخ وعشرين ريال وجبت اهوال صمول بسبعه ريال');
    expect(log.prayers, isEmpty);
    expect(log.done, isEmpty);
    expect([for (final l in log.lines) '${l.log.describe(ar).single} <${l.heard}>'], [
      '☐ لسه ما صليتش الظهر <>',
      '☐ لسه ما صليتش الفجر <الفقر>',
      '☐ تعملها بعدين: تصلي العصر <يارييت تصلي العصر يعني انا>',
      '💸 20 في فطار يوسف <بخ وعشرين>',
      '💸 7 في اهوال صمول <>',
    ]);
    expect(log.spent.map((s) => s.category), ['food', 'groceries']);
    expect(DayLog.fromWords('صليت الفقر والضهر').lines.map((l) => l.heard), containsAll(['الفقر', '']));
    // Gemma's correction doubts only the prayer it corrected
    final fixed2 = DayLog.corrected('ما صليتش الضهر ولا الفطر', const {
      'lines': [{'heard': 'ما صليتش الضهر ولا الفطر', 'means': 'ما صليتش الضهر ولا الفجر'}],
    });
    expect({for (final l in fixed2.lines) l.log.missed.single: l.heard}, {'fajr': 'الفطر', 'dhuhr': ''});
    // late, or not yet? asked
    expect(DayLog.fromWords('صليت الضهر بس اتأخرت في العصر').lines.map((l) => (l.log.prayers.single.prayer, l.heard)), [('dhuhr', ''), ('asr', 'اتأخرت في العصر')]);
    expect(DayLog.fromWords('فاتني الفجر').missed, ['fajr']);
    expect(DayLog.fromWords('كنت عايز أروح الجيم').todo, isEmpty);
    expect(DayLog.fromWords('مشيت تلت ساعة').exerciseMinutes, 20);
    for (final q in ['ياريت أصلي العصر', 'يا ريت أصحى بدري', 'مصلتش العصر', 'ما صليتش العصر ولا المغرب']) {
      final l = DayLog.fromWords(q);
      expect(l.prayers, isEmpty, reason: q);
      expect(l.done, isEmpty, reason: q);
    }
    // every line reads back as itself, and a correction is understood
    for (final (l10n, q) in [
      (ar, 'صليت الفجر متأخر والعصر في وقته وقريت 3 صفحات قرآن وشربت كوبايتين مية ومشيت نص ساعة وأذكار الصبح ودفعت 25 ريال في الفطار وما صليتش المغرب'),
      (en, 'I prayed fajr late and read 3 pages and drank 2 glasses of water and walked 30 minutes and spent 25 riyals on lunch'),
    ]) {
      final lines = DayLog.fromWords(q).lines;
      expect(lines.length, greaterThan(4));
      for (final l in lines) {
        expect(l.log.reread(l.log.say(l10n)).map((x) => x.log.describe(l10n).join()).join('|'), l.log.describe(l10n).join(), reason: l.log.say(l10n));
      }
    }
    final fixed = log.lines[3].log.reread('دفعت 25 في الفطار').single;
    expect(fixed.log.spent.single.amount, 25);
    expect(fixed.heard, isEmpty);
    expect(log.lines.first.log.reread('  '), isEmpty);
  });

  test('day log: the model may correct a misheard word, and nothing else', () {
    final ar = AppLocalizations(const Locale('ar'));
    List<String> read(String text, List<(String, String)> lines) => [
          for (final l in DayLog.corrected(text, {
            'lines': [for (final (h, m) in lines) {'heard': h, 'means': m}],
          }).lines)
            '${l.log.describe(ar).single} <${l.heard}>',
        ];
    // Gemma's real answers
    expect(read('ودفعت خمسين ريال بنزيل', [('ودفعت خمسين ريال بنزيل', 'ودفعت خمسين ريال بنزين')]), ['💸 50 في بنزين <بنزيل>']);
    expect(read('وكلمت المدير في الاكتماع', [('وكلمت المدير في الاكتماع', 'وكلمت المدير في الاجتماع')]), ['✓ كلمت المدير في الاجتماع <الاكتماع>']);
    expect(read('واكلت كفتا عند امي', [('واكلت كفتا عند امي', 'وأكلت كفتة عند أمي')]), ['✓ اكلت كفتة عند امي <>']);
    expect(read('جبت اهوال صمول بسبعه ريال', [('جبت اهوال صمول بسبعه ريال', 'جبت أهوائي صلاة بسبعة ريال')]), ['💸 7 في اهوال صمول <>']);
    // a prayer, a number, "not" or a deed stays the user's
    for (final (h, m) in [
      ('صليت العصر', 'صليت العشا'), ('ما صليتش العصر', 'أنا صليت العصر'), ('دفعت 20 ريال بنزين', 'دفعت 25 ريال بنزين'), //
      ('دفعت خمسه ريال شاي', 'دفعت خمسين ريال شاي'), ('ناوي اصلي العصر', 'صليت أصلي العصر'), ('صليت العصر', 'صليت العصر والمغرب'),
    ]) {
      expect(read(h, [(h, m)]), read(h, const []), reason: m);
    }
    expect(DayLog.corrected('صليت العصر', const {'lines': 'x'}).prayers.single.prayer, 'asr');
  });

  test('bank messages read by the model: only real amounts, only spending', () {
    final m = SmsMessage('Bank', 'تم خصم ٧٥٫٥٠ من حسابك لصالح مطعم الريف', DateTime(2026, 12, 20));
    final ok = bankTxnFromModel({
      'is_spending': true, 'amount': 75.5, 'currency': 'SAR', 'merchant': 'مطعم الريف', 'kind': 'purchase', 'category': 'food',
    }, m)!;
    expect(ok.amount, 75.5);
    expect(ok.category, 'food');
    expect(ok.ref, smsRef(m));
    // number not in the message → dropped
    expect(bankTxnFromModel({'is_spending': true, 'amount': 750, 'currency': '', 'merchant': '', 'kind': 'purchase', 'category': 'food'}, m), isNull);
    expect(bankTxnFromModel({'is_spending': false, 'amount': 75.5, 'currency': '', 'merchant': '', 'kind': 'purchase', 'category': 'food'}, m), isNull);
  });

  testWidgets('coach: ready questions work for everyone offline; typing searches the journal and the web without a model', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    // no AI access → coach still there, settings card hidden
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const Column(children: [CoachOrb(), AiSettingsCard()]), ai: _FakeCoach(false)));
    await tester.pump(const Duration(seconds: 1));
    expect(find.bySemanticsLabel('Coach'), findsOneWidget);
    expect(find.text('Smart coach (AI)'), findsNothing);

    final offline = _FakeCoach(false);
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const CoachScreen(), ai: offline));
    await tester.pump(const Duration(seconds: 1));
    expect(findDrawn('🌐 The web'), findsOneWidget);
    Future<void> say(String t) async {
      await tester.enterText(find.byType(TextField), t);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(seconds: 1)); // it scrolls to the answer
      }
    }

    await say('remind me tomorrow at 7 to call dad');
    expect(find.byWidgetPredicate((w) => w is InkText && w.data.contains('⏰') && w.data.contains('call dad')), findsOneWidget);
    expect(find.textContaining('I need the model'), findsNothing);
    await say('How do I sleep earlier?');
    expect(find.textContaining('I need the model'), findsOneWidget);
    expect(offline.calls, isEmpty); // nothing left the phone
    ProviderScope.containerOf(tester.element(find.byType(CoachScreen))).read(aiDocProvider.notifier).clearChat();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('I’m busy. What should I focus on?'));
    await tester.pump(const Duration(seconds: 1));
    expect(offline.calls, isEmpty); // answered on the phone
    expect(find.textContaining('keep the essentials'), findsOneWidget);
    expect(findDrawn('✓ One page of Quran'), findsOneWidget);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 500)); // it scrolls to the answer
    }
    await tester.tap(findDrawn('✓ One page of Quran'));
    await tester.pump(const Duration(seconds: 1));
    expect(findDrawn('Added to today ✓'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await _drain(tester);

    // access + switched on → typed questions go to the AI
    Hive.box('settings').put('aiEnabled', true);
    Hive.box('settings').put('aiAccess', true);
    final fake = _FakeCoach(true);
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const CoachScreen(), ai: fake));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField), 'How do I sleep earlier?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(seconds: 1));
    expect(fake.calls.single, 'chat');
    await tester.pump(const Duration(seconds: 1)); // it scrolls to the answer
    await tester.pump(); // the list finds its real end once it's down there
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Good week! One small step:'), findsOneWidget);
    expect(findDrawn('✓ Add a walk'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    Hive.box('settings').put('aiEnabled', false);
    Hive.box('settings').put('aiAccess', false);
    await _drain(tester);
  });

  testWidgets('coach: searches the journal, and changes something only after a tap', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const CoachScreen(), ai: _FakeCoach(false)));
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(tester.element(find.byType(CoachScreen)));
    container.read(aiDocProvider.notifier).clearChat();
    container.read(expensesProvider.notifier).add(dayKey(DateTime.now()), 45, category: 'food', note: 'pizza');
    final local = container.read(localCoachProvider.notifier) as _FakeLocal;
    local.tools = {
      'please set my budget to 900': [const ToolCall('set_budget')],
      'who is Ibn al-Haytham?': [const ToolCall('web_search', text: 'Ibn al-Haytham')],
    };
    local.ready();
    await tester.pump();
    Future<void> say(String t) async {
      await tester.enterText(find.byType(TextField), t);
      await tester.testTextInput.receiveAction(TextInputAction.send);
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(seconds: 1)); // it scrolls to the answer
      }
    }

    await say('how much did I spend on pizza this month?');
    expect(find.textContaining('45 SAR'), findsOneWidget);

    await say('please set my budget to 900');
    expect(container.read(expensesProvider).monthlyBudget, 0);
    await tester.ensureVisible(findDrawn('✓ Month’s budget: 900 SAR'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(findDrawn('✓ Month’s budget: 900 SAR'));
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(expensesProvider).monthlyBudget, 900);
    await tester.pump(const Duration(seconds: 5));

    // the web: the words are shown first, and nothing is sent until agreed
    await say('who is Ibn al-Haytham?');
    await tester.ensureVisible(findDrawn('✓ 🌐 Search the web: Ibn al-Haytham'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(findDrawn('✓ 🌐 Search the web: Ibn al-Haytham'));
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Only these words leave your phone'), findsOneWidget);
    expect(web.asked, isEmpty);
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(findDrawn('Answer here from Wikipedia'));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(web.asked, ['Ibn al-Haytham']);
    final said = container.read(aiDocProvider).chat.last;
    expect(said['content'], contains('A scholar of optics.'));
    expect(said['local'], true); // never passed on to the cloud coach
    expect(tester.takeException(), isNull);
    container.read(aiDocProvider.notifier).clearChat();
    await _drain(tester);
  });

  testWidgets('coach: with a model on the phone, typed questions go to it and never to the cloud', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    Hive.box('settings').put('aiEnabled', true);
    Hive.box('settings').put('aiAccess', true);
    final fake = _FakeCoach(true);
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const CoachScreen(), ai: fake));
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(tester.element(find.byType(CoachScreen)));
    container.read(aiDocProvider.notifier).clearChat();
    await tester.pump();
    expect(find.text('Offline coach'), findsOneWidget); // the note that offers the download
    (container.read(localCoachProvider.notifier) as _FakeLocal).ready();
    await tester.pump();
    expect(find.text('Offline coach'), findsNothing);
    await tester.enterText(find.byType(TextField), 'I want to read more Quran');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(seconds: 1));
    expect(fake.calls, isEmpty);
    await tester.scrollUntilVisible(findDrawn('✓ Open Quran'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.textContaining('One page after Fajr.'), findsOneWidget);
    expect(find.textContaining('made up'), findsNothing); // unverified quote removed
    await tester.pump(const Duration(seconds: 5));

    // log mode: understood, confirmed, then written into today's page
    await tester.tap(findDrawn('📝 Log what I did'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'I read 2 pages');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(seconds: 1));
    final before = container.read(dailyEntryProvider).quranPages;
    await tester.tap(findDrawn('✓ Save to today'));
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(dailyEntryProvider).quranPages, before + 2);
    // what isn't clear is off until the user says yes; any line can be changed
    await tester.enterText(find.byType(TextField), 'I prayed fajt and I read 4 pages and I washed the car');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(seconds: 1));
    expect(findDrawn('I heard “fajt”. Is this right?'), findsOneWidget);
    expect([for (final c in tester.widgetList<Checkbox>(find.byType(Checkbox))) c.value], [false, true, true]);
    await tester.tap(find.byTooltip('Change it').at(1));
    await tester.pump(const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).last, 'I read 3 pages');
    await tester.tap(find.text('Save'));
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byType(Checkbox).last);
    await tester.pump();
    await tester.tap(findDrawn('✓ Save to today'));
    await tester.pump(const Duration(seconds: 1));
    final page = container.read(dailyEntryProvider);
    expect(page.quranPages, before + 5);
    expect(page.prayerStatus['fajr']?.fard ?? false, isFalse);
    expect(page.roleSpecificTasks.keys, isNot(contains('washed the car')));
    // talk while logging is answered, and nothing is ticked
    await tester.enterText(find.byType(TextField), 'I was upset and late for work, what should I do?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(seconds: 1));
    expect(findDrawn('✓ Save to today'), findsNothing);
    expect(findDrawn('✎ Keep my words in today’s notes'), findsOneWidget);
    expect(container.read(aiDocProvider).chat.last['content'], contains('One page after Fajr.'));

    // the model is gone: the cloud coach answers, without seeing that chat
    (container.read(localCoachProvider.notifier) as _FakeLocal).absent();
    await tester.pump();
    await tester.enterText(find.byType(TextField), 'How do I sleep earlier?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(seconds: 1));
    expect(fake.calls.single, 'chat');
    expect((fake.payloads.single['messages'] as List).map((m) => m['content']), ['How do I sleep earlier?']);
    await tester.pump(const Duration(seconds: 5));
    container.read(aiDocProvider.notifier).clearChat();
    Hive.box('settings').put('aiEnabled', false);
    Hive.box('settings').put('aiAccess', false);
    await _drain(tester);
  });

  testWidgets('offline models: the list offers a download, a pick and a delete', (tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(UserRole.adultMale, (c, ref) => const SingleChildScrollView(child: LocalModelsSettingsCard())));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.tap(find.text('Choose a model to download'));
    await tester.pumpAndSettle();
    final local = ProviderScope.containerOf(tester.element(find.byType(LocalModelsSheet))).read(localCoachProvider.notifier) as _FakeLocal;
    for (final m in localModels) {
      expect(find.text(m.name), findsOneWidget);
    }
    await tester.tap(findDrawn('⬇ Download (2.1 GB)'));
    await tester.pump();
    await tester.pump();
    expect(local.model.id, 'nile3b');
    expect(find.descendant(of: find.byType(LocalModelsSheet), matching: find.textContaining('40%')), findsOneWidget);
    local.onPhone.add('nile3b');
    local.idle();
    await tester.pumpAndSettle();
    expect(findDrawn('✓ On your phone · 2.1 GB'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete the model'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete the model'));
    await tester.pumpAndSettle();
    expect(local.onPhone, isEmpty);
    expect(findDrawn('⬇ Download (2.1 GB)'), findsOneWidget);
    Hive.box('settings').delete('localModel');
    await _drain(tester);
  });

  testWidgets('weekly review and next step draw with no AI', (tester) async {
    tester.view.physicalSize = const Size(1080, 3000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    final fake = _FakeCoach(false);
    await tester.pumpWidget(host(
        UserRole.adultMale,
        (c, ref) => SingleChildScrollView(
              child: Column(children: [const NextStepCard(), WeeklyReviewCard(weekStart: weekStart(DateTime.now()))]),
            ),
        ai: fake,
        at: DateUtils.dateOnly(DateTime.now()).add(const Duration(hours: 13)))); // at night there is no next step
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
    expect(fake.calls, isEmpty);
    expect(find.byType(CoachAvatar), findsNWidgets(2));
    await _drain(tester);
  });

  test('library links: cleaned, http(s) only, saved with the item', () {
    expect(cleanLink('coursera.org/learn/x').toString(), 'https://coursera.org/learn/x');
    expect(cleanLink(' https://youtu.be/abc ').toString(), 'https://youtu.be/abc');
    expect(cleanLink('http://example.com').toString(), 'http://example.com');
    expect(cleanLink(''), isNull);
    expect(cleanLink('not a link'), isNull);
    expect(cleanLink('javascript:alert(1)'), isNull);
    expect(cleanLink('ftp://files.example.com'), isNull);
    expect(cleanLink('localhost'), isNull);
    final item = LibItem(id: 'a', type: LibType.course, title: 'Flutter', total: 10, createdAt: DateTime(2026), url: 'https://x.dev/c');
    expect(LibItem.fromJson(item.toJson()).url, 'https://x.dev/c');
    expect(LibItem.fromJson(item.copyWith(url: '').toJson()).url, '');
  });

  testWidgets('hand-drawn icons, memo papers, coach character and link chip all draw', (tester) async {
    tester.view.physicalSize = const Size(1080, 6000);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(UserRole.adultFemale, (c, ref) => SingleChildScrollView(
          child: Column(children: [
            Wrap(children: [for (final i in doodledIcons) Doodle(i, size: 24, color: Colors.black)]),
            const Doodle(null),
            for (final edge in NoteEdge.values)
              StickyNote(edge: edge, curl: true, child: const SizedBox(width: 120, height: 40)),
            const CoachAvatar(size: 80),
            for (final m in CoachMood.values) CoachAvatar(size: 60, mood: m, react: true),
            LinkChip(link: Uri.parse('https://www.youtube.com/watch?v=1'), color: Colors.blue),
          ]),
        )));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.byType(Doodle), findsNWidgets(doodledIcons.length + 1));
    expect(find.text('youtube.com'), findsOneWidget);
    // tapping the coach makes it react, then it settles back
    await tester.tap(find.byType(CoachAvatar).last);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 3));
    await _drain(tester);
  });

  testWidgets('no phone emoji: everything the app marks with an emoji has a drawing', (tester) async {
    final emoji = RegExp(r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{21A9}\u{21AA}][\u{1F3FB}-\u{1F3FF}\u{FE0F}]*(?:\u{200D}[\u{1F300}-\u{1FAFF}]\u{FE0F}?)*', unicode: true);
    final missing = <String>{};
    for (final f in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!f.path.endsWith('.dart') || f.path.contains('preview_main') || f.path.contains('doodle_')) continue;
      missing.addAll(emoji.allMatches(f.readAsStringSync()).map((m) => m[0]!).where((e) => !EmojiGlyph.has(e)));
    }
    expect(missing, isEmpty);
  });

  testWidgets('turning a page shows the next one and keeps the earlier page as it was', (tester) async {
    Widget book(int i) => MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          home: NotebookPages(index: i, pages: const [TextField(key: Key('a')), Text('second')]),
        );
    await tester.pumpWidget(Material(child: book(0)));
    await tester.pumpWidget(Material(child: book(1)));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('a')), findsOneWidget); // still turning
    expect(find.text('second'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('a')), findsNothing);
    expect(find.text('second'), findsOneWidget);
  });
}

/// flutter_animate schedules zero-length timers when widgets mount;
/// unmount everything and let them fire before the test ends.
Future<void> _drain(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 3));
}

class _FakeLocal extends LocalCoachNotifier {
  final onPhone = <String>{};
  void ready() => state = const LocalCoachState(LocalStage.ready);
  void absent() => state = const LocalCoachState(LocalStage.absent);
  void idle() => state = const LocalCoachState(LocalStage.idle);
  @override
  Future<void> open() async => absent();
  @override
  Future<ModelCacheEntry?> check() async {
    if (!onPhone.contains(model.id)) absent();
    return null;
  }

  @override
  Future<int?> downloadedBytes(LocalModelInfo m) async => onPhone.contains(m.id) ? (m.gb * 1e9).round() : null;
  @override
  Future<void> download() async => state = const LocalCoachState(LocalStage.downloading, fraction: 0.4);
  @override
  Future<void> remove([LocalModelInfo? which]) async => onPhone.remove((which ?? model).id);
  @override
  Future<void> release() async {}
  @override
  Future<CoachAction?> pickAction(String question, String reply, AppLocalizations l10n) async => null;
  /// What the model picks for a message; nothing means "just talk".
  Map<String, List<ToolCall>> tools = {};
  @override
  Future<List<ToolCall>> pickTools(String question) async => tools[question] ?? const [];
  @override
  Stream<String> ask({required String system, required List<Map<String, dynamic>> chat, int maxTokens = 260}) async* {
    yield 'Great idea! ';
    yield 'One page after Fajr. «made up saying» (رواه فلان)';
  }
}

class _FakeWeb extends WebSearch {
  final asked = <String>[];
  @override
  Future<List<WebPage>> find(String words) async {
    asked.add(words);
    return [(title: 'Ibn al-Haytham', text: 'A scholar of optics.', link: Uri.parse('https://en.wikipedia.org/wiki/X'))];
  }
}

class _FakeCoach implements AiCoachClient {
  final bool access;
  final calls = <String>[];
  final payloads = <Map<String, dynamic>>[];
  _FakeCoach(this.access);

  @override
  Future<bool> hasAccess() async => access;

  @override
  Future<Map<String, dynamic>> call(String action, Map<String, dynamic> body) async {
    calls.add(action);
    payloads.add(body);
    return {
      'reply': 'Good week! One small step:',
      'actions': [
        {'type': 'add_todo', 'label': 'Add a walk', 'value': 'Walk 10 minutes'},
      ],
    };
  }
}
