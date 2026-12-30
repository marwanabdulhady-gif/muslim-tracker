import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/insights.dart';
import 'package:muslim_leader/logic/offline_coach.dart';
import 'package:muslim_leader/logic/screen_time.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/screen_time_provider.dart';
import 'package:muslim_leader/services/usage_stats_service.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ai/ai_widgets.dart';
import 'package:muslim_leader/widgets/settings/fun_reminders.dart';
import 'package:muslim_leader/widgets/settings/screen_time_card.dart';
import 'package:muslim_leader/widgets/ui/motion.dart';
import 'helpers/test_helper.dart';

const _usageChannel = MethodChannel(UsageStats.channelName);

ScreenTimeSnapshot _readySnapshot() => ScreenTimeSnapshot(
      status: ScreenTimeStatus.ready,
      checkedAt: DateTime(2026, 12, 30, 10, 30),
      apps: const [
        AppUsageStat(
          packageName: 'com.example.video',
          label: 'VideoTube',
          foreground: Duration(hours: 3),
        ),
        AppUsageStat(
          packageName: 'com.example.chat',
          label: 'Chatty',
          foreground: Duration(hours: 2, minutes: 20),
        ),
      ],
    );

class _FakeUsageNotifier extends UsageStatsNotifier {
  _FakeUsageNotifier(super.ref, this._snapshot);

  final ScreenTimeSnapshot _snapshot;
  int opens = 0;

  @override
  Future<ScreenTimeSnapshot> refresh() async {
    state = _snapshot;
    return _snapshot;
  }

  @override
  Future<bool> openSettings() async {
    opens++;
    return true;
  }
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    try {
      await Supabase.initialize(
        url: 'https://example.supabase.co',
        anonKey: 'fake-anon-key',
        debug: false,
      );
    } catch (_) {
      // Another suite in the same process may already have initialized it.
    }
  });

  setUp(() async {
    await Hive.box('settings').clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_usageChannel, null);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_usageChannel, null);
  });

  Widget host(
    Widget child, {
    UserRole role = UserRole.adultMale,
    ScreenTimeSnapshot? screenTime,
    _FakeUsageNotifier Function(Ref ref)? usageFactory,
  }) =>
      ProviderScope(
        overrides: [
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(role)),
          if (usageFactory != null)
            usageStatsProvider.overrideWith((ref) => usageFactory(ref))
          else if (screenTime != null)
            usageStatsProvider.overrideWith((ref) {
              final notifier = _FakeUsageNotifier(ref, screenTime);
              notifier.state = screenTime;
              return notifier;
            }),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(role, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          home: Scaffold(body: child),
        ),
      );

  group('usage stats bridge', () {
    test('reads today, merges duplicates, sorts apps and excludes this app', () async {
      final calls = <MethodCall>[];
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_usageChannel, (call) async {
        calls.add(call);
        return switch (call.method) {
          'hasUsageAccess' => true,
          'todayUsage' => {
              'granted': true,
              'apps': [
                {
                  'packageName': 'com.example.chat',
                  'label': 'Chatty',
                  'foregroundMs': 80 * 60 * 1000,
                  'lastUsedMs': 2000,
                },
                {
                  'packageName': UsageStats.ownPackage,
                  'label': 'Wanas',
                  'foregroundMs': 60 * 60 * 1000,
                  'lastUsedMs': 3000,
                },
                {
                  'packageName': 'com.example.video',
                  'label': 'VideoTube',
                  'foregroundMs': 180 * 60 * 1000,
                  'lastUsedMs': 1000,
                },
                {
                  'packageName': 'com.example.chat',
                  'label': 'Chatty',
                  'foregroundMs': 60 * 60 * 1000,
                  'lastUsedMs': 4000,
                },
              ],
            },
          _ => null,
        };
      });

      final now = DateTime(2026, 12, 30, 10, 30);
      final snap = await UsageStats.loadToday(now: now, channel: _usageChannel);

      expect(snap.status, ScreenTimeStatus.ready);
      expect(snap.apps.map((a) => a.packageName), ['com.example.video', 'com.example.chat']);
      expect(snap.apps.last.foreground, const Duration(hours: 2, minutes: 20));
      expect(snap.total, const Duration(hours: 5, minutes: 20));
      expect(snap.isOverLimit(240), isTrue);

      final todayCall = calls.singleWhere((c) => c.method == 'todayUsage');
      expect(todayCall.arguments['beginMs'], DateTime(2026, 12, 30).millisecondsSinceEpoch);
      expect(todayCall.arguments['endMs'], now.millisecondsSinceEpoch);
    });

    test('denied access short-circuits before querying usage', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(_usageChannel, (call) async {
        if (call.method == 'hasUsageAccess') return false;
        fail('todayUsage must not be queried without access: ${call.method}');
      });

      final snap = await UsageStats.loadToday(
        now: DateTime(2026, 12, 30, 12),
        channel: _usageChannel,
      );

      expect(snap.status, ScreenTimeStatus.denied);
      expect(snap.apps, isEmpty);
    });

    test('AndroidManifest and MainActivity wire the usage channel', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
      final activity = File(
        'android/app/src/main/kotlin/com/marwanabdulhady/korrasti/MainActivity.kt',
      ).readAsStringSync();

      expect(manifest, contains('android.permission.PACKAGE_USAGE_STATS'));
      expect(activity, contains('UsageStatsManager'));
      expect(activity, contains('muslim_leader/usage'));
      expect(activity, contains('ACTION_USAGE_ACCESS_SETTINGS'));
      expect(activity, contains('todayUsage'));
    });
  });

  group('coach screen-time answers and insights', () {
    const en = Locale('en');
    const ar = Locale('ar');

    test('preset chip exists and explains hours, limit and top app', () {
      expect(coachPresets, contains('screen'));

      final data = CoachData(
        history: const [],
        role: UserRole.adultMale,
        now: DateTime(2026, 12, 30, 10, 30),
        l10n: AppLocalizations(en),
        screenTime: _readySnapshot(),
        screenTimeLimitMinutes: 240,
      );
      final reply = answerPreset('screen', data);

      expect(reply.reply, contains('5h 20m'));
      expect(reply.reply, contains('4h'));
      expect(reply.reply, contains('VideoTube'));
      expect(reply.reply.toLowerCase(), contains('over'));
      expect(reply.reply, isNot(contains('{')));
    });

    test('without access the coach asks for usage access in both languages', () {
      for (final locale in [en, ar]) {
        final data = CoachData(
          history: const [],
          role: UserRole.adultMale,
          now: DateTime(2026, 12, 30, 10, 30),
          l10n: AppLocalizations(locale),
          screenTime: ScreenTimeSnapshot(
            status: ScreenTimeStatus.denied,
            checkedAt: DateTime(2026, 12, 30, 10, 30),
          ),
        );
        final reply = answerPreset('screen', data);

        expect(reply.reply, isNotEmpty);
        expect(reply.reply, isNot(contains('{')));
        expect(reply.actions.single.type, 'open_usage_settings');
        expect(reply.actions.single.label, isNotEmpty);
      }
    });

    test('excessive use becomes the first insight even with no journal history', () {
      final insights = findInsights(
        history: const [],
        now: DateTime(2026, 12, 30, 10, 30),
        screenTime: _readySnapshot(),
        screenTimeLimitMinutes: 240,
        screenTimeText: '5h 20m',
        screenLimitText: '4h',
      );

      expect(insights, hasLength(1));
      expect(insights.single.id, 'screen_time');
      expect(insights.single.key, 'insScreenMuch');
      expect(insights.single.args['t'], '5h 20m');
      expect(insights.single.args['app'], 'VideoTube');
    });
  });

  testWidgets('Screen time card shows today total, warning, top apps and limit', (tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(
      const SingleChildScrollView(child: ScreenTimeCard()),
      screenTime: _readySnapshot(),
    ));
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('Screen time'), findsOneWidget);
    expect(find.text('5h 20m'), findsWidgets);
    expect(find.textContaining('Over your limit'), findsOneWidget);
    expect(find.text('VideoTube'), findsOneWidget);
    expect(find.text('Chatty'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('Screen time card denied state opens Android usage settings', (tester) async {
    tester.view.physicalSize = const Size(1080, 3600);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    late _FakeUsageNotifier fake;
    final denied = ScreenTimeSnapshot(
      status: ScreenTimeStatus.denied,
      checkedAt: DateTime(2026, 12, 30, 10, 30),
    );
    await tester.pumpWidget(host(
      const SingleChildScrollView(child: ScreenTimeCard()),
      usageFactory: (ref) {
        fake = _FakeUsageNotifier(ref, denied);
        fake.state = denied;
        return fake;
      },
    ));
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.text('Allow usage access'));
    await tester.pump(const Duration(milliseconds: 300));

    expect(fake.opens, 1);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });

  testWidgets('Coach avatar stays put and does not keep bobbing forever', (tester) async {
    await tester.pumpWidget(host(const CoachAvatar(size: 48)));
    await tester.pump(const Duration(seconds: 1));

    final settled = tester.getCenter(find.byType(CoachAvatar));
    expect(find.byType(CoachAvatar), findsOneWidget);

    for (final step in const [
      Duration(milliseconds: 800),
      Duration(milliseconds: 800),
      Duration(milliseconds: 800),
      Duration(milliseconds: 800),
    ]) {
      await tester.pump(step);
      expect(tester.getCenter(find.byType(CoachAvatar)), settled);
    }
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });

  Widget overlayHost() => MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
        localizationsDelegates: const [AppLocalizations.delegate],
        supportedLocales: const [Locale('en')],
        home: Scaffold(
          body: Builder(
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Keep the buttons clear of the bubble, which drops in at the top.
                const SizedBox(height: 140),
                TextButton(
                  onPressed: () => showNudgeBubble(context, '💧', 'First title', 'First body', Colors.blue),
                  child: const Text('show_first'),
                ),
                TextButton(
                  onPressed: () => showNudgeBubble(context, '🔔', 'Second title', 'Second body', Colors.orange),
                  child: const Text('show_second'),
                ),
                TextButton(
                  onPressed: () => Celebration.burst(context, count: 8),
                  child: const Text('burst'),
                ),
              ],
            ),
          ),
        ),
      );

  testWidgets('nudge bubble auto-dismisses without a tap', (tester) async {
    await tester.pumpWidget(overlayHost());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('show_first'));
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('First title'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('First title'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('only one nudge bubble is on screen at a time', (tester) async {
    await tester.pumpWidget(overlayHost());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('show_first'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(find.text('show_second'));
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.text('First title'), findsNothing);
    expect(find.text('Second title'), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    expect(find.text('Second title'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('tapping a nudge bubble twice dismisses once without throwing', (tester) async {
    await tester.pumpWidget(overlayHost());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('show_first'));
    await tester.pump(const Duration(milliseconds: 600));

    await tester.tap(find.text('First title'));
    await tester.pump(const Duration(milliseconds: 100));
    if (find.text('First title').evaluate().isNotEmpty) {
      await tester.tap(find.text('First title'), warnIfMissed: false);
    }
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('First title'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('repeated celebrations replace each other and always finish', (tester) async {
    await tester.pumpWidget(overlayHost());
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('burst'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('burst'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(seconds: 3));

    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(milliseconds: 300));
  });
}
