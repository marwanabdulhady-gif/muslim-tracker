import 'dart:io';

import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/moments.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_story.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/services/floating_coach.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/companion/floating_pictures.dart';
import 'package:muslim_leader/widgets/companion/floating_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide UserResponse;

import 'helpers/test_helper.dart';

void main() {
  final en = AppLocalizations(const Locale('en')), ar = AppLocalizations(const Locale('ar'));
  DailyEntry empty() => DailyEntry.createDefault('2026-12-23');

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

  group('the switch in settings', () {
    late Map<String, Object?> phone;
    late List<String> calls;
    late Map<Object?, Object?> saved;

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
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('muslim_leader/floating'), (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'turnOn':
            return phone['isOn'] = phone['allowed'];
          case 'turnOff' || 'clear':
            phone['isOn'] = false;
          case 'save':
            saved = call.arguments as Map;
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
      for (var i = 0; i < 80 && !done(); i++) {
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

      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.text(en.get('floatOn')));
      await tester.pump(const Duration(seconds: 1));
      expect(calls.last, 'turnOff');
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
