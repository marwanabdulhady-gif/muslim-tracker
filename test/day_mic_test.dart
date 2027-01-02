import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/services/voice/speech_model.dart';
import 'package:muslim_leader/services/voice/voice_device.dart';
import 'package:muslim_leader/services/voice/voice_files.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/companion/companion_card.dart';
import 'package:muslim_leader/widgets/room/day_page.dart';
import 'package:muslim_leader/widgets/voice/speech_widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

/// The microphone outside the coach's own page.
void main() {
  late _Device device;
  late _Speech speech;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
    await openTestBoxes();
  });
  tearDownAll(Hive.close);

  Future<void> show(WidgetTester tester, Widget child) => tester.pumpWidget(ProviderScope(
        overrides: [
          voiceDeviceProvider.overrideWithValue(device),
          voiceFilesProvider.overrideWithValue(_Files()),
          speechProvider.overrideWith((ref) => speech),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          home: Scaffold(body: child),
        ),
      ));

  final pen = FocusNode(), words = TextEditingController();
  final places = <String, Widget Function()>{
    'the day page': () => DayPage(
          pen: pen,
          onWriting: (_) {},
          says: null,
          onTold: (_) {},
          asksName: false,
          onNamed: (_) {},
          onInsights: () {},
          onSettings: () {},
          onRest: () {},
        ),
    'the check-in card': () => TellField(controller: words, onDone: () {}, ink: Colors.black),
  };
  for (final MapEntry(key: name, value: page) in places.entries) {
    testWidgets('$name: tapped again while the model is looked for, it records once, in sight', (tester) async {
      speech = _Speech(device = _Device());
      await show(tester, page());
      await tester.pump(const Duration(seconds: 1));
      final mic = find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Talk to the coach' || w is IconButton && w.tooltip == 'Talk to the coach');
      await tester.tap(mic);
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(mic, warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 300));
      speech.found.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(device.calls, ['record']);
      expect(find.byType(RecordingBar), findsOneWidget);
      expect(find.textContaining('Couldn’t record'), findsNothing);

      await tester.tap(find.byTooltip('Cancel'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(device.calls, ['record', 'stop']);
      expect(find.byType(RecordingBar), findsNothing);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    });

    testWidgets('$name: gone while the microphone starts, nothing goes on recording', (tester) async {
      speech = _Speech(device = _Device());
      speech.found.complete();
      device.starts = Completer();
      await show(tester, page());
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byWidgetPredicate((w) => w is Semantics && w.properties.label == 'Talk to the coach' || w is IconButton && w.tooltip == 'Talk to the coach'));
      await tester.pump();
      expect(device.calls, ['record']);
      await show(tester, const SizedBox());
      device.starts!.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(device.calls, ['record', 'stop']);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 12));
    });
  }
}

class _Device extends VoiceDevice {
  final calls = <String>[];
  Completer<void>? starts;
  @override
  Future<VoiceStart> record(String path) async {
    calls.add('record');
    await starts?.future;
    return VoiceStart.ok;
  }

  @override
  Future<void> stopRecording() async => calls.add('stop');
}

class _Files implements VoiceFiles {
  @override
  Future<String> draft(String uid, String day, DateTime at) async => '$day/1';
  @override
  Future<void> discard(String draft) async {}
  @override
  dynamic noSuchMethod(Invocation i) => super.noSuchMethod(i);
}

/// Takes its time to look for the model, as a phone does after opening.
class _Speech extends SpeechNotifier {
  _Speech(super.device);
  late final found = Completer<void>();
  @override
  Future<void> check() async {
    await found.future;
    state = const SpeechState(SpeechStage.ready, has: {SpeechModel.light});
  }
}
