import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:llamadart/llamadart.dart' show ModelCacheEntry;
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/day_log.dart';
import 'package:muslim_leader/logic/insights.dart' show CoachAction;
import 'package:muslim_leader/logic/voice_audio.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/voice_provider.dart';
import 'package:muslim_leader/services/ai_coach.dart' show aiDocProvider;
import 'package:muslim_leader/services/local_coach.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/services/voice/speech_model.dart';
import 'package:muslim_leader/services/voice/voice_device.dart';
import 'package:muslim_leader/services/voice/voice_files.dart';
import 'package:muslim_leader/services/voice/voice_files_io.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ai/ai_widgets.dart';
import 'package:muslim_leader/widgets/voice/speech_widgets.dart';
import 'package:muslim_leader/widgets/voice/voice_notes_card.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

/// [seconds] of a 200 Hz tone, or silence.
Int16List _sound(double seconds, {bool silent = false}) => Int16List.fromList([
      for (var i = 0; i < (seconds * voiceRate).round(); i++) silent ? 0 : (9000 * math.sin(i * 2 * math.pi * 200 / voiceRate)).round(),
    ]);

Uint8List _wav(Int16List s) => Uint8List.fromList([...wavHeader(s.length * 2), ...s.buffer.asUint8List()]);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });
  tearDownAll(Hive.close);

  group('sound', () {
    test('a recording knows its length and samples', () {
      final wav = _wav(_sound(1.5));
      expect(voiceDuration(wav.length), const Duration(milliseconds: 1500));
      final s = wavSamples(wav);
      expect(s.length, 24000);
      expect(s.reduce(math.max), closeTo(9000 / 32768, 0.01));
      expect(wavSamples(Uint8List(10)), isEmpty);
    });

    test('long recordings are cut at a pause, and nothing is lost', () {
      final s = wavSamples(_wav(Int16List.fromList([..._sound(20), ..._sound(0.5, silent: true), ..._sound(15)])));
      final parts = splitAtPauses(s);
      expect(parts.length, 2);
      expect(parts.first.length / voiceRate, inInclusiveRange(20, 20.5));
      expect(parts.fold(0, (a, p) => a + p.length), s.length);
      expect(splitAtPauses(Float32List.sublistView(s, 0, voiceRate)).length, 1);
    });

    bool ends(EndOfSpeech e, List<(double, int)> levels) {
      var at = Duration.zero;
      for (final (db, tenths) in levels) {
        for (var i = 0; i < tenths; i++) {
          if (e.add(db, at += const Duration(milliseconds: 100))) return true;
        }
      }
      return false;
    }

    test('listening ends after a pause, not before anyone talks or between words', () {
      expect(ends(EndOfSpeech(), [(-60, 100)]), isFalse);
      expect(ends(EndOfSpeech(), [(-60, 10), (-18, 20), (-50, 10), (-20, 20)]), isFalse);
      expect(ends(EndOfSpeech(), [(-60, 10), (-18, 20), (-50, 25)]), isTrue);
      expect(ends(EndOfSpeech(), [(-3, 1), (-22, 50)]), isFalse); // a slammed door, then talking
    });

    test('the phone reads the words, not the decoration', () {
      expect(speakable('تمام 🌿\n• صليت **العصر** ✓'), 'تمام \n صليت العصر');
    });
  });

  group('files', () {
    late Directory dir;
    late PhoneVoiceFiles files;
    setUp(() async {
      dir = await Directory.systemTemp.createTemp('voice');
      files = PhoneVoiceFiles(root: dir.path);
    });
    tearDown(() => dir.delete(recursive: true));

    test('a note is kept with its words, by day and account, then deleted', () async {
      final at = DateTime(2026, 12, 22, 9);
      final draft = await files.draft('me', '2026-12-22', at);
      File(draft).writeAsBytesSync(_wav(_sound(2)));
      expect(await files.list('me', '2026-12-22'), isEmpty); // still recording
      final note = (await files.keep(draft))!;
      await files.saveText(note, 'صليت العصر');
      final n = (await files.list('me', '2026-12-22')).single;
      expect((n.at, n.length, n.text), (at, const Duration(seconds: 2), 'صليت العصر'));
      expect(await files.list('me', '2026-12-21'), isEmpty);
      expect(await files.list('other', '2026-12-22'), isEmpty);
      await files.delete(n);
      await files.saveText(n, 'late');
      expect(Directory('${dir.path}/me/2026-12-22').listSync(), isEmpty);
    });

    test('a tap by mistake leaves nothing behind', () async {
      final draft = await files.draft('me', 'd', DateTime(2026));
      File(draft).writeAsBytesSync(_wav(_sound(0.3)));
      expect(await files.keep(draft), isNull);
      expect(File(draft).existsSync(), isFalse);
    });

    test('a recording cut off when the app closed is kept, with a correct header', () async {
      final draft = await files.draft('me', 'd', DateTime(2026));
      final wav = _wav(_sound(2))..setRange(0, wavHeaderBytes, wavHeader(0));
      File(draft).writeAsBytesSync(wav);
      final n = (await PhoneVoiceFiles(root: dir.path).list('me', 'd')).single;
      expect(File(n.path).readAsBytesSync().sublist(0, wavHeaderBytes), wavHeader(64000));
    });

    test('deleting an account deletes its recordings only', () async {
      for (final u in ['me', 'other']) {
        final d = await files.draft(u, 'd', DateTime(2026));
        File(d).writeAsBytesSync(_wav(_sound(1)));
        await files.keep(d);
      }
      await files.wipe('me');
      expect(await files.list('me', 'd'), isEmpty);
      expect(await files.list('other', 'd'), hasLength(1));
    });
  });

  // The real engine and model, where both are present (see docs in android/app/src/main/cpp).
  final clip = Platform.environment['KORRASTI_SPEECH_CLIP'];
  for (final (kind, model) in [
    (SpeechModel.light, Platform.environment['KORRASTI_SPEECH_MODEL']),
    (SpeechModel.accurate, Platform.environment['KORRASTI_HEAR_MODEL']),
  ]) {
    test('writes out a real recording: ${kind.name}', () async {
      final words = await SpeechNotifier.write(kind, model!, clip!, const Duration(minutes: 1));
      expect(words, contains(Platform.environment['KORRASTI_SPEECH_EXPECT']!));
    }, skip: model == null || clip == null ? 'needs the speech engine and model' : false);
  }

  test('the accurate model is used when it is there, and gets more time', () {
    const both = SpeechState(SpeechStage.ready, has: {SpeechModel.light, SpeechModel.accurate});
    expect(both.best, SpeechModel.accurate);
    expect(const SpeechState(SpeechStage.downloading, has: {SpeechModel.light}).best, SpeechModel.light);
    expect(const SpeechState(SpeechStage.absent).best, isNull);
    const minute = Duration(minutes: 1);
    expect(SpeechModel.accurate.limit(minute), greaterThan(SpeechModel.light.limit(minute)));
  });

  test('a man hears the man and a woman the woman, until they pick', () async {
    final box = Hive.box('settings');
    await box.delete('coachVoiceWoman');
    expect(CoachWomanNotifier(UserRole.adultMale).state, isFalse);
    expect(CoachWomanNotifier(UserRole.adultFemale).state, isTrue);
    CoachWomanNotifier(UserRole.adultMale).set(true);
    expect(CoachWomanNotifier(UserRole.adultMale).state, isTrue);
    await box.delete('coachVoiceWoman');
  });

  late _Device device;
  late _Files files;
  late _Speech speech;
  late _Coach coach;

  Widget app(Widget home) => ProviderScope(
        overrides: [
          voiceDeviceProvider.overrideWithValue(device = _Device()),
          voiceFilesProvider.overrideWithValue(files = _Files()),
          speechProvider.overrideWith((ref) => speech = _Speech(device)),
          localCoachProvider.overrideWith((ref) => coach = _Coach()),
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultMale)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          home: home,
        ),
      );

  Future<void> show(WidgetTester tester, Widget home) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(app(home));
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(tester.element(find.byWidget(home)));
    container.read(speechProvider.notifier);
    container.read(localCoachProvider.notifier);
    await tester.pump();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 6));
  }

  void talk(int tenths, [double db = -18]) {
    for (var i = 0; i < tenths; i++) {
      device.onLevel!(db);
    }
  }

  const card = Scaffold(body: SingleChildScrollView(child: VoiceNotesCard()));

  testWidgets('record, listen, write out, delete', (tester) async {
    await show(tester, card);
    await tester.tap(find.text('● Record'));
    await tester.pump();
    expect(PaperSounds.muted, isTrue);
    talk(23);
    await tester.pump();
    expect(find.text('0:02'), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump();
    expect(PaperSounds.muted, isFalse);
    expect(files.notes, hasLength(1));

    // no model yet: the button offers the download
    await tester.tap(find.textContaining('Write it out'));
    await tester.pumpAndSettle();
    expect(find.textContaining('160 MB'), findsOneWidget);
    expect(find.textContaining('1.3 GB'), findsNothing); // not on this machine
    speech.there();
    await tester.pump();
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    speech.slow = true;
    await tester.tap(find.textContaining('Write it out'));
    await tester.pumpAndSettle();
    expect(find.textContaining('taking too long'), findsOneWidget);
    speech.slow = false;
    await tester.tap(find.textContaining('Write it out'));
    await tester.pumpAndSettle();
    expect(find.text('قريت صفحتين'), findsOneWidget);

    // a misheard word can be put right
    await tester.tap(find.textContaining('Fix the words'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'قريت تلات صفحات');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('قريت تلات صفحات'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Play'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(device.calls.last, 'play 0');
    device.onPlayDone!();
    await tester.pump();
    expect(find.bySemanticsLabel('Play'), findsOneWidget);

    await tester.tap(find.byTooltip('Delete recording'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(files.notes, isEmpty);
    await close(tester);
  });

  testWidgets('leaving the page saves the recording; a refused microphone says so', (tester) async {
    await show(tester, card);
    device.answer = VoiceStart.denied;
    await tester.tap(find.text('● Record'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('needs the microphone'), findsOneWidget);
    expect(PaperSounds.muted, isFalse);
    expect(files.drafts, isEmpty);

    device.answer = VoiceStart.ok;
    final container = ProviderScope.containerOf(tester.element(find.byType(VoiceNotesCard)));
    await container.read(voiceProvider.notifier).startNote(DateTime.now());
    talk(30);
    container.read(voiceProvider.notifier).didChangeAppLifecycleState(AppLifecycleState.paused);
    await tester.pump();
    expect(files.notes, hasLength(1));
    expect(device.calls.last, 'stop');
    await close(tester);
  });

  testWidgets('a note is logged through the coach, after a yes', (tester) async {
    await show(tester, card);
    speech.there();
    coach.ready();
    final context = tester.element(find.byType(VoiceNotesCard));
    final container = ProviderScope.containerOf(context);
    final before = container.read(dailyEntryProvider).quranPages;
    await container.read(voiceProvider.notifier).startNote(DateTime.now());
    talk(30);
    await container.read(voiceProvider.notifier).finishNote();
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Log it in my day')); // written out by itself
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(coach.logged, 'قريت صفحتين');
    expect(container.read(dailyEntryProvider).quranPages, before);
    await tester.tap(find.textContaining('Save to today'));
    await tester.pump(const Duration(seconds: 1));
    expect(container.read(dailyEntryProvider).quranPages, before + 2);
    await close(tester);
  });

  testWidgets('talk to the coach: it hears, answers and reads the answer aloud', (tester) async {
    await show(tester, const CoachScreen());
    ProviderScope.containerOf(tester.element(find.byType(CoachScreen))).read(aiDocProvider.notifier).clearChat();
    speech.there();
    coach.ready();
    await tester.pump();
    await tester.tap(find.byTooltip('Talk to the coach'));
    await tester.pump();
    expect(find.textContaining('listening'), findsOneWidget);
    talk(20);
    talk(20, -60); // stopped talking
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('قريت صفحتين'), findsOneWidget);
    expect(device.calls.last, 'speak Well done!');
    expect(files.notes, isEmpty); // only the words are kept
    await tester.tap(find.text('■ Stop reading'));
    await tester.pump();
    expect(find.text('■ Stop reading'), findsNothing);

    // typed questions are answered in writing only
    device.calls.clear();
    await tester.enterText(find.byType(TextField), 'And tomorrow?');
    await tester.testTextInput.receiveAction(TextInputAction.send);
    await tester.pump(const Duration(seconds: 1));
    expect(device.calls.where((c) => c.startsWith('speak')), isEmpty);

    // a phone that is too slow says so
    speech.slow = true;
    await tester.tap(find.byTooltip('Talk to the coach'));
    await tester.pump();
    talk(20);
    talk(20, -60);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.textContaining('taking too long'), findsOneWidget);
    await close(tester);
  });

  testWidgets('tapping a voice picks it and lets it be heard', (tester) async {
    await show(tester, const Scaffold(body: CoachVoiceCard(index: 0)));
    await tester.tap(find.text('Woman'));
    await tester.pump(const Duration(seconds: 1));
    expect(device.calls.last, 'as a woman to a man');
    await tester.tap(find.text('Man'));
    await tester.pump(const Duration(seconds: 1));
    expect(device.calls.last, 'as a man to a man');
    await Hive.box('settings').delete('coachVoiceWoman');
    await close(tester);
  });

  testWidgets('someone with the light model is told once about the accurate one', (tester) async {
    await show(tester, const CoachScreen());
    coach.ready();
    speech.there();
    speech.better = true;
    await tester.pump();
    await tester.tap(find.byTooltip('Talk to the coach'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('1.3 GB'), findsOneWidget);
    expect(device.calls, isEmpty);
    await tester.tap(find.text('OK'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byTooltip('Talk to the coach'));
    await tester.pump();
    expect(find.textContaining('listening'), findsOneWidget);
    talk(20);
    talk(20, -60);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    await close(tester);
  });
}

class _Device extends VoiceDevice {
  final calls = <String>[];
  VoiceStart answer = VoiceStart.ok;
  @override
  Future<VoiceStart> record(String path) async {
    calls.add('record');
    return answer;
  }

  @override
  Future<void> stopRecording() async => calls.add('stop');
  @override
  Future<bool> play(String path, Duration from) async {
    calls.add('play ${from.inMilliseconds}');
    return true;
  }

  @override
  Future<void> stopPlaying() async => calls.add('stopPlaying');
  @override
  Future<VoiceStart> speak(String text, String lang, {bool? woman, bool toWoman = false}) async {
    calls.add('speak $text');
    if (woman != null) calls.add('as a ${woman ? 'woman' : 'man'} to a ${toWoman ? 'woman' : 'man'}');
    return VoiceStart.ok;
  }

  @override
  Future<void> stopSpeaking() async => calls.add('stopSpeaking');
}

class _Files implements VoiceFiles {
  final drafts = <String>{};
  final notes = <String, VoiceNote>{};
  @override
  Future<List<VoiceNote>> list(String uid, String day) async =>
      day == dayKey(DateTime.now()) ? notes.values.where((n) => n.path.startsWith(day)).toList() : const [];
  @override
  Future<String> draft(String uid, String day, DateTime at) async {
    drafts.add('$day/1');
    return '$day/1';
  }

  @override
  Future<VoiceNote?> keep(String draft) async {
    drafts.remove(draft);
    return notes[draft] = VoiceNote(draft, DateTime.now(), const Duration(seconds: 3));
  }

  @override
  Future<void> discard(String draft) async => drafts.remove(draft);
  @override
  Future<void> saveText(VoiceNote n, String text) async => notes[n.path] = VoiceNote(n.path, n.at, n.length, text);
  @override
  Future<void> delete(VoiceNote n) async => notes.remove(n.path);
  @override
  Future<void> wipe(String uid) async => notes.clear();
}

class _Speech extends SpeechNotifier {
  _Speech(super.device);
  @override
  Future<void> check() async => state = const SpeechState(SpeechStage.absent);
  void there() => state = const SpeechState(SpeechStage.ready, has: {SpeechModel.light});
  bool better = false; // a phone that can run the accurate model
  @override
  bool get canBeAccurate => better;
  @override
  Future<String> transcribe(String wav, Duration length) async => slow ? throw TimeoutException('slow') : 'قريت صفحتين';
  bool slow = false;
}

class _Coach extends LocalCoachNotifier {
  String? logged;
  void ready() => state = const LocalCoachState(LocalStage.ready);
  @override
  Future<void> open() async {}
  @override
  Future<ModelCacheEntry?> check() async => null;
  @override
  Future<void> release() async {}
  @override
  Future<DayLog?> extractLog(String text) async {
    logged = text;
    return const DayLog(quranPages: 2);
  }

  @override
  Future<CoachAction?> pickAction(String question, String reply, AppLocalizations l10n) async => null;
  @override
  Stream<String> ask({required String system, required List<Map<String, dynamic>> chat}) async* {
    yield 'Well done!';
  }
}
