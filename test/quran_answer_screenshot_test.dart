import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show FontLoader;
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_leader/logic/quran_answer.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/quran_answer.dart';

import 'device_harness_test.dart' show loadAppFonts;

/// Real rendering of «الإجابة القرآنية» sheet for before/after review.
/// flutter test --update-goldens test/quran_answer_screenshot_test.dart
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
    // MaterialIcons is not loaded by default in goldens (tofu boxes);
    // load it from the SDK cache so screenshots show real icons.
    final iconFont = File(
        '${Platform.environment['HOME']}/workspace/flutter-sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf');
    if (iconFont.existsSync()) {
      final loader = FontLoader('MaterialIcons')
        ..addFont(Future.value(
            ByteData.sublistView(iconFont.readAsBytesSync())));
      await loader.load();
    }
    await Hive.openBox('settings', bytes: Uint8List(0));
    await Hive.openBox('user_docs', bytes: Uint8List(0));
    // Seed two saved verses so «آياتي المحفوظة» renders real content.
    await Hive.box('settings').put('quranAnswerSavedVerses', [
      versesFor(QuranStateId.anger).first.id,
      versesFor(QuranStateId.patience).first.id,
    ]);
  });

  testWidgets('quran answer sheet screenshot', (tester) async {
    tester.view.physicalSize = const Size(1170, 2100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const Scaffold(
          body: SafeArea(
            child: QuranAnswerSheet(initialState: QuranStateId.anger),
          ),
        ),
      ),
    ));
    await tester.pump();
    await expectLater(
      find.byType(QuranAnswerSheet),
      matchesGoldenFile('../screenshots/quran2-after.png'),
    );
  });

  testWidgets('quran saved verses screenshot', (tester) async {
    tester.view.physicalSize = const Size(1170, 2100);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ProviderScope(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const Scaffold(
          body: SafeArea(
            child: QuranAnswerSheet(initialSaved: true),
          ),
        ),
      ),
    ));
    await tester.pump();
    await expectLater(
      find.byType(QuranAnswerSheet),
      matchesGoldenFile('../screenshots/quran2-saved-after.png'),
    );
  });
}
