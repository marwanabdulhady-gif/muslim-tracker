import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/health_source.dart';
import 'package:muslim_leader/logic/vitality.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/health_source_provider.dart';
import 'package:muslim_leader/providers/vitality_provider.dart';
import 'package:muslim_leader/services/platform_health_source.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/vitality_card.dart';

import 'helpers/test_helper.dart';

class _FakeHealthSource implements HealthSource {
  _FakeHealthSource({
    this.avail = HealthAvailability.available,
    this.granted = true,
    this.reading,
  });
  final HealthAvailability avail;
  final bool granted;
  final HealthDayReading? reading;
  int reads = 0;

  @override
  Future<HealthAvailability> availability() async => avail;
  @override
  Future<bool> requestPermission() async => granted;
  @override
  Future<HealthDayReading?> readToday() async {
    reads++;
    return reading;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('HealthDayReading.fromMap', () {
    test('keeps null as unknown, never as zero', () {
      final r = HealthDayReading.fromMap({'steps': 8000, 'sleepMinutes': null});
      expect(r, isNotNull);
      expect(r!.steps, 8000);
      expect(r.sleepMinutes, isNull);
      expect(r.exerciseMinutes, isNull);
    });

    test('rejects negative, over-range, non-numeric and all-empty maps', () {
      expect(HealthDayReading.fromMap({'steps': -1}), isNull);
      expect(HealthDayReading.fromMap({'steps': 200001}), isNull);
      expect(HealthDayReading.fromMap({'sleepMinutes': 1441}), isNull);
      expect(HealthDayReading.fromMap({'exerciseMinutes': '20'}), isNull);
      expect(HealthDayReading.fromMap(const {}), isNull);
      expect(HealthDayReading.fromMap(null), isNull);
      expect(HealthDayReading.fromMap('steps'), isNull);
    });

    test('mergedInto preserves fasting and current values for unknowns', () {
      const current = VitalityDay(
        steps: 100,
        sleepMinutes: 400,
        exerciseMinutes: 5,
        fasting: true,
      );
      final merged = const HealthDayReading(steps: 9000).mergedInto(current);
      expect(merged.steps, 9000);
      expect(merged.sleepMinutes, 400);
      expect(merged.exerciseMinutes, 5);
      expect(merged.fasting, isTrue);
      expect(merged.source, VitalityInputSource.platform);
    });

    test('platform source round-trips; legacy unknown source still rejected',
        () {
      const day = VitalityDay(steps: 10, source: VitalityInputSource.platform);
      expect(VitalityDay.fromMap(day.toMap())?.source,
          VitalityInputSource.platform);
      expect(
        VitalityDay.fromMap({
          'steps': 10,
          'sleepMinutes': 0,
          'exerciseMinutes': 0,
          'fasting': false,
          'source': 'health',
        }),
        isNull,
      );
      // A platform day still gets a suggestion (not "unavailable").
      expect(vitalitySuggestion(day).available, isTrue);
    });
  });

  group('proposeHealthReading (human confirmation gate)', () {
    test('ready reading becomes a draft that requires confirmation', () async {
      final fake = _FakeHealthSource(
        reading: const HealthDayReading(steps: 8000, sleepMinutes: 420),
      );
      final p = await proposeHealthReading(fake);
      expect(p.status, HealthProposalStatus.ready);
      expect(p.draft!.steps, 8000);
      expect(p.draft!.requiresConfirmation, isTrue);
    });

    test('unavailable / denied / empty never produce a draft', () async {
      for (final avail in [
        HealthAvailability.notWired,
        HealthAvailability.providerMissing,
        HealthAvailability.notSupported,
        HealthAvailability.unknown,
      ]) {
        final fake = _FakeHealthSource(
          avail: avail,
          reading: const HealthDayReading(steps: 1),
        );
        final p = await proposeHealthReading(fake);
        expect(p.status, HealthProposalStatus.unavailable, reason: '$avail');
        expect(p.draft, isNull);
        expect(fake.reads, 0, reason: 'must not read when $avail');
      }
      final denied = await proposeHealthReading(
        _FakeHealthSource(
            granted: false, reading: const HealthDayReading(steps: 1)),
      );
      expect(denied.status, HealthProposalStatus.permissionDenied);
      final empty = await proposeHealthReading(_FakeHealthSource());
      expect(empty.status, HealthProposalStatus.empty);
      final deniedAvail = await proposeHealthReading(
        _FakeHealthSource(avail: HealthAvailability.permissionDenied),
      );
      expect(deniedAvail.status, HealthProposalStatus.permissionDenied);
    });
  });

  group('MethodChannelHealthSource', () {
    const channel = MethodChannel('muslim_leader/health_test');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    MethodChannelHealthSource source() => MethodChannelHealthSource(
          channel: channel,
          supportedOverride: true,
          clock: () => DateTime(2026, 12, 25, 10, 30),
        );

    test('maps availability strings; garbage and errors stay honest', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'availability');
        return 'notWired';
      });
      expect(await source().availability(), HealthAvailability.notWired);

      messenger.setMockMethodCallHandler(channel, (call) async => 'banana');
      expect(await source().availability(), HealthAvailability.unknown);

      messenger.setMockMethodCallHandler(channel, (call) async {
        throw PlatformException(code: 'boom');
      });
      expect(await source().availability(), HealthAvailability.unknown);
      expect(await source().requestPermission(), isFalse);
      expect(await source().readToday(), isNull);
    });

    test('missing native handler reports notSupported, never throws', () async {
      messenger.setMockMethodCallHandler(channel, null);
      expect(await source().availability(), HealthAvailability.notSupported);
      expect(await source().readToday(), isNull);
    });

    test('unsupported platform never touches the channel', () async {
      var called = false;
      messenger.setMockMethodCallHandler(channel, (call) async {
        called = true;
        return 'available';
      });
      const s = MethodChannelHealthSource(
        channel: channel,
        supportedOverride: false,
      );
      expect(await s.availability(), HealthAvailability.notSupported);
      expect(await s.requestPermission(), isFalse);
      expect(await s.readToday(), isNull);
      expect(called, isFalse);
    });

    test('readToday sends local-midnight window and validates the reply',
        () async {
      Map<dynamic, dynamic>? args;
      messenger.setMockMethodCallHandler(channel, (call) async {
        args = call.arguments as Map<dynamic, dynamic>;
        return {'steps': 1234, 'sleepMinutes': 390, 'exerciseMinutes': null};
      });
      final r = await source().readToday();
      expect(r!.steps, 1234);
      expect(r.sleepMinutes, 390);
      expect(r.exerciseMinutes, isNull);
      expect(args!['startMs'], DateTime(2026, 12, 25).millisecondsSinceEpoch);
      expect(args!['endMs'],
          DateTime(2026, 12, 25, 10, 30).millisecondsSinceEpoch);

      messenger.setMockMethodCallHandler(
          channel, (call) async => {'steps': -5});
      expect(await source().readToday(), isNull);
    });
  });

  group('confirmed save + card integration', () {
    setUpAll(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(
              SystemChannels.platform, (call) async => null);
      await openTestBoxes();
    });
    setUp(() async => Hive.box('settings').clear());
    tearDownAll(() async => Hive.close());

    test('saveConfirmed merges, keeps fasting, persists platform source',
        () async {
      final c = VitalityController(Hive.box('settings'));
      await c.saveManual(
          steps: 100, sleepMinutes: 400, exerciseMinutes: 5, fasting: true);
      await c.saveConfirmed(
        steps: 9000,
        source: VitalityInputSource.platform,
      );
      expect(c.state.steps, 9000);
      expect(c.state.sleepMinutes, 400);
      expect(c.state.fasting, isTrue);
      expect(c.state.source, VitalityInputSource.platform);
      final saved = Hive.box('settings').get('vitalityDay') as Map;
      expect(saved['source'], 'platform');
      c.dispose();
    });

    Widget host(HealthSource fake) => ProviderScope(
          overrides: [healthSourceProvider.overrideWithValue(fake)],
          child: MaterialApp(
            theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'en'),
            locale: const Locale('en'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('en'), Locale('ar')],
            home: const Scaffold(
              body: SingleChildScrollView(child: VitalityCard()),
            ),
          ),
        );

    testWidgets('reading proposes first; nothing saved until user confirms',
        (tester) async {
      final fake = _FakeHealthSource(
        reading: const HealthDayReading(steps: 8000, sleepMinutes: 420),
      );
      await tester.pumpWidget(host(fake));
      await tester.pump();
      await tester.tap(find.text('Read from phone health'));
      await tester.pumpAndSettle();
      // Confirmation sheet is up and Hive is still untouched.
      expect(find.text('Health numbers proposed for today'), findsOneWidget);
      expect(Hive.box('settings').containsKey('vitalityDay'), isFalse);
      await tester.tap(find.text('Save these numbers'));
      await tester.pumpAndSettle();
      final saved = Hive.box('settings').get('vitalityDay') as Map;
      expect(saved['steps'], 8000);
      expect(saved['sleepMinutes'], 420);
      expect(saved['source'], 'platform');
    });

    testWidgets('unavailable native reading explains itself, saves nothing',
        (tester) async {
      final fake = _FakeHealthSource(avail: HealthAvailability.notWired);
      await tester.pumpWidget(host(fake));
      await tester.pump();
      await tester.tap(find.text('Read from phone health'));
      await tester.pumpAndSettle();
      expect(find.textContaining('not available yet'), findsOneWidget);
      expect(Hive.box('settings').containsKey('vitalityDay'), isFalse);
      expect(fake.reads, 0);
    });
  });
}
