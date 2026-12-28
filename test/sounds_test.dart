import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/logic/coach_sounds.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/services/paper_sounds.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/coach.dart';
import 'package:muslim_leader/widgets/sky/coach_stage.dart';
import 'package:muslim_leader/widgets/sky/page_scene.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
    await openTestBoxes();
  });
  tearDownAll(Hive.close);

  test('every sound has its files, and Android knows them', () {
    final kotlin = File('android/app/src/main/kotlin/com/marwanabdulhady/korrasti/PaperSounds.kt').readAsStringSync();
    final files = [for (final f in Directory('android/app/src/main/res/raw').listSync()) f.uri.pathSegments.last.split('.').first];
    for (final s in PaperSound.values) {
      expect(kotlin, contains('"${s.name}" to listOf('), reason: s.name);
    }
    final used = RegExp(r'R\.raw\.(\w+)').allMatches(kotlin).map((m) => m[1]!).toSet();
    expect(files, containsAll(used));
    expect(files.where((f) => f.startsWith('paper_') || f.startsWith('coach_')).toSet(), used);
  });

  test('the coach hums in a real voice, on files of its own, as quietly as the rest', () {
    final kotlin = File('android/app/src/main/kotlin/com/marwanabdulhady/korrasti/FloatingHum.kt').readAsStringSync();
    final used = RegExp(r'R\.raw\.(\w+)').allMatches(kotlin).map((m) => m[1]!).toSet();
    expect(used, isNotEmpty);
    for (final name in used) {
      final f = File('android/app/src/main/res/raw/$name.wav');
      expect(f.existsSync(), isTrue, reason: name);
      final samples = f.readAsBytesSync().buffer.asInt16List(44);
      final peak = samples.fold(0, (m, s) => s.abs() > m ? s.abs() : m);
      expect(peak, inInclusiveRange(400, 6553), reason: name);
    }
  });

  test('no sound is loud: a peak under a fifth of full scale', () {
    for (final f in Directory('android/app/src/main/res/raw').listSync().whereType<File>().where((f) => RegExp(r'/(paper|coach)_\w+\.wav$').hasMatch(f.path))) {
      final samples = f.readAsBytesSync().buffer.asInt16List(44);
      final peak = samples.fold(0, (m, s) => s.abs() > m ? s.abs() : m);
      expect(peak, inInclusiveRange(400, 6553), reason: f.path);
    }
  });

  test('worship has no sound, and what is heard ends with the move', () {
    for (final m in [CoachMood.pray, CoachMood.dua, CoachMood.read, CoachMood.care, CoachMood.hush]) {
      expect(soundOf(m), isNull, reason: m.name);
    }
    expect(soundOf(CoachMood.water)!.sound, PaperSound.drink);
    for (final m in CoachMood.values) {
      expect(soundOf(m)?.at ?? 0, inInclusiveRange(0, 0.6), reason: m.name);
    }
  });

  testWidgets('a quiet place is quiet only while it is open', (tester) async {
    Future<bool> quiet(Widget w) async {
      await tester.pumpWidget(w);
      return PaperSounds.quiet;
    }

    expect(await quiet(const QuietPlace(child: SizedBox())), isTrue);
    expect(await quiet(const QuietPlace(on: false, child: SizedBox())), isFalse);
    expect(await quiet(const QuietPlace(child: SizedBox())), isTrue);
    expect(await quiet(const SizedBox()), isFalse);
  });

  testWidgets('the coach is heard landing and drinking, and not on a page of worship', (tester) async {
    final heard = <String>[];
    const channel = MethodChannel('korrasti/sounds');
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
      heard.add(call.arguments as String);
      return null;
    });
    debugDefaultTargetPlatformOverride = TargetPlatform.android;

    Future<List<String>> drinkOn(String page) async {
      heard.clear();
      await tester.pumpWidget(ProviderScope(
        key: ValueKey(page),
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          home: Scaffold(
            body: CoachStage(
              page: page,
              child: Column(children: [
                PageScene(page: page),
                Consumer(
                  builder: (context, ref, _) => TextButton(
                    onPressed: () => ref.read(dailyEntryProvider.notifier).updateWaterIntake(ref.read(dailyEntryProvider).waterIntake + 1),
                    child: const Text('cup'),
                  ),
                ),
              ]),
            ),
          ),
        ),
      ));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(find.text('cup'));
      await tester.pump();
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10)); // what was put off is over
      return [...heard];
    }

    final water = await drinkOn('water'), prayer = await drinkOn('prayer');
    debugDefaultTargetPlatformOverride = null;
    expect(water, ['land', 'drink']);
    expect(prayer, isEmpty);
  });
}
