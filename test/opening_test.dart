import 'dart:async';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/logic/day_light.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/room_look.dart';
import 'package:muslim_leader/logic/seasonal_resolver.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/screens/auth_wrapper.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/login_screen.dart';
import 'package:muslim_leader/screens/opening_screen.dart';
import 'package:muslim_leader/services/auth_service.dart';
import 'package:muslim_leader/services/notification_service.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart';
import 'package:muslim_leader/widgets/room/pop_up.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

class _Auth extends Fake implements AuthService {
  final said = StreamController<AuthState>();
  Session? now;
  _Auth(this.now);
  @override
  Stream<AuthState> get authStateChanges => said.stream;
  @override
  Session? get currentSession => now;
  @override
  User? get currentUser => now?.user;
}

final _session = Session(accessToken: 'a', tokenType: 'bearer', user: const User(id: 'u1', appMetadata: {}, userMetadata: {}, aud: 'x', createdAt: ''));

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
  });

  Widget app(Widget home, {List<Override> with_ = const []}) => ProviderScope(
        overrides: with_,
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          home: home,
        ),
      );

  group('before anything but the settings is open', () {
    setUpAll(() async => Hive.openBox('settings', bytes: Uint8List(0)));
    setUp(() async {
      OpeningCover.forget();
      await Hive.box('settings').clear();
    });
    tearDownAll(Hive.close);

    testWidgets('the cover with its name is up at once, and gives way when the rest is read', (tester) async {
      await Hive.box('settings').putAll({'onboarded': true, 'companionName': 'Salma'});
      expect(Hive.isBoxOpen('daily_entries'), isFalse);
      final read = Completer<void>();
      await tester.pumpWidget(app(OpeningScreen(load: () => read.future, home: (_) => const Text('home'))));
      await tester.pump(); // the words, on clean paper
      await tester.pump();
      expect(find.byType(CoverFace), findsOneWidget);
      expect(find.text('Salma'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('home'), findsNothing, reason: 'no page is built before its boxes are open');
      read.complete();
      await tester.pump();
      await tester.pump();
      expect(find.text('home'), findsOneWidget);
      expect(find.byType(CoverFace), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });

    for (final (who, saved) in [
      ('someone new', <String, Object>{}),
      ('a child', {'onboarded': true, 'userRole': UserRole.child.index}),
      ('the simple look', {'onboarded': true, 'simpleLook': true}),
    ]) {
      testWidgets('clean paper, with no cover, for $who', (tester) async {
        await Hive.box('settings').putAll(saved);
        await tester.pumpWidget(app(OpeningScreen(load: () => Completer<void>().future, home: (_) => const SizedBox())));
        await tester.pump();
        await tester.pump();
        expect(find.byType(CoverFace), findsNothing);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(minutes: 1));
      });
    }

    testWidgets('when the data cannot be opened it can be tried again', (tester) async {
      await Hive.box('settings').put('onboarded', true);
      final heard = FlutterError.onError;
      FlutterError.onError = (_) {};
      var tries = 0;
      await tester.pumpWidget(app(OpeningScreen(load: () async => ++tries == 1 ? throw StateError('box') : null, home: (_) => const Text('home'))));
      await tester.pump();
      await tester.pump();
      FlutterError.onError = heard;
      await tester.tap(find.text('Try again'));
      await tester.pump();
      await tester.pump();
      expect(find.text('home'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
    });

    testWidgets('a cover that was already up is not held a second time', (tester) async {
      expect(OpeningCover.left, const Duration(milliseconds: 250));
      OpeningCover.shown();
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 260)));
      expect(OpeningCover.left, Duration.zero);
    });
  });

  group('who is signed in', () {
    setUpAll(() async {
      await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
      await openTestBoxes();
      await Hive.box('settings').put('backupReady_u1', true); // not onboarded: the home is the light first page
    });
    tearDownAll(Hive.close);

    testWidgets('a lost connection does not sign anyone out; signing out does', (tester) async {
      final auth = _Auth(_session);
      await tester.pumpWidget(app(const AuthWrapper(), with_: [authServiceProvider.overrideWithValue(auth)]));
      await tester.pump(); // the words
      expect(find.byType(HomeShell), findsOneWidget, reason: 'known from the phone, before the first word');
      auth.said.add(AuthState(AuthChangeEvent.initialSession, _session));
      await tester.pump();
      auth.said.addError(AuthRetryableFetchException(message: 'offline'));
      await tester.pump();
      expect(find.byType(HomeShell), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      auth.now = null;
      auth.said.add(const AuthState(AuthChangeEvent.signedOut, null));
      await tester.pump();
      expect(find.byType(LoginScreen), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(minutes: 1));
      unawaited(auth.said.close());
    });
  });

  test('opening asks only what it was opened by; the channels wait for the first reminder', () async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    const channel = MethodChannel('dexterous.com/flutter/local_notifications');
    final asked = <String>[];
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.method);
      return switch (call.method) {
        'initialize' => true,
        'getNotificationAppLaunchDetails' => {
            'notificationLaunchedApp': true,
            'notificationResponse': {'notificationId': 1, 'notificationResponseType': 0, 'payload': 'azkar_morning'},
          },
        'requestNotificationsPermission' => true,
        _ => null,
      };
    });
    addTearDown(() {
      debugDefaultTargetPlatformOverride = null;
      messenger.setMockMethodCallHandler(channel, null);
      NotificationService.opened.value = null;
    });
    await Future.wait([NotificationService.init(), NotificationService.init()]);
    expect(asked, ['initialize', 'getNotificationAppLaunchDetails']);
    expect(NotificationService.opened.value, 'azkar_morning', reason: 'known before the home asks');
    await NotificationService.requestPermission();
    expect(asked.skip(2), ['createNotificationChannel', 'createNotificationChannel', 'createNotificationChannel', 'requestNotificationsPermission']);
  });

  test('the clock\'s hands over the room look as they did in it', () async {
    final day = DateTime(2027, 1, 2), schedule = PrayerSchedule.of(cityById(null), day);
    Future<Uint8List> shot(List<CustomPainter> painters) async {
      final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
      for (final p in painters) {
        canvas.save();
        p.paint(canvas, roomSize * 2);
        canvas.restore();
      }
      final image = await recorder.endRecording().toImage(roomSize.width.round() * 2, roomSize.height.round() * 2);
      return (await image.toByteData())!.buffer.asUint8List();
    }

    // The pen's own wobble moves a hand by less than a dot; what matters is
    // that every dot of one picture is in the other, a dot away at most.
    final wide = roomSize.width.round() * 2;
    bool found(Uint8List a, Uint8List b, int i) {
      for (var y = -1; y <= 1; y++) {
        for (var x = -1; x <= 1; x++) {
          final j = i + (y * wide + x) * 4;
          if (j >= 0 && j + 2 < b.length && [0, 1, 2].every((k) => (a[i + k] - b[j + k]).abs() < 45)) return true;
        }
      }
      return false;
    }

    for (final (at, season, look) in [
      for (final look in RoomLook.values) (schedule.dhuhr, SeasonalEvent.none, look),
      (schedule.isha.add(const Duration(hours: 1)), SeasonalEvent.none, RoomLook.korrasti),
      (schedule.isha.add(const Duration(hours: 1)), SeasonalEvent.ramadan, RoomLook.reef),
      (schedule.dhuhr, SeasonalEvent.eidFitr, RoomLook.hijaz), // with its bunting
    ]) {
      final around = Ambience(light: DayLight.at(schedule, at), season: season, look: look);
      final whole = await shot([RoomPainter(around: around, hour: 4, minute: 50)]);
      final apart = await shot([RoomPainter(around: around, hour: 0, minute: 0, hands: false), RoomHands(4, 50, night: around.light.stars)]);
      var off = 0;
      for (var i = 0; i < whole.length; i += 4) {
        if ((whole[i] - apart[i]).abs() < 24 && (whole[i + 1] - apart[i + 1]).abs() < 24) continue;
        if (!found(whole, apart, i) || !found(apart, whole, i)) off++;
      }
      expect(off, lessThan(40), reason: '$look $season at $at');
    }
    final a = Ambience(light: DayLight.at(schedule, schedule.dhuhr));
    RoomPainter still() => RoomPainter(around: a, hour: 0, minute: 0, hands: false);
    expect(still().shouldRepaint(still()), isFalse);
    expect(const RoomHands(4, 50).shouldRepaint(const RoomHands(4, 51)), isTrue);
  });
}
