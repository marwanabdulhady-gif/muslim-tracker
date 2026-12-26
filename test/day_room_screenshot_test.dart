import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_leader/factories/section_factory.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/day_room.dart';

import 'device_harness_test.dart' show loadAppFonts;

/// Real rendering of the day room alone for hill-climb before/after review.
/// SHOT=hillclimb1 HOUR=10 flutter test --update-goldens test/day_room_screenshot_test.dart
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
  });

  SectionDef def(String id, String title, double progress, String summary) => SectionDef(
        id: id,
        title: title,
        color: Colors.teal,
        progress: progress,
        summary: summary,
        build: (_) => const SizedBox.shrink(),
      );

  testWidgets('day room screenshot', (tester) async {
    tester.view.physicalSize = const Size(1170, 1700);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    final hour = int.tryParse(Platform.environment['HOUR'] ?? '') ?? 10;
    await tester.pumpWidget(MaterialApp(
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
      home: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(child: DayRoom(
            hour: hour,
            sections: [
              def('prayer', 'الصلاة', 0.6, '3 / 5 فرض'),
              def('knowledge', 'المعرفة', 0.5, 'اليوم +12'),
              def('tasks', 'مهامي', 0, 'لسه ما فيش مهمة'),
              def('water', 'المية', 0.75, '6 / 8 أكواب'),
              def('fitness', 'الرياضة', 0.4, '12 دقيقة'),
              def('selfCare', 'العناية', 0.2, 'نجمة واحدة'),
            ],
          )),
        ),
      ),
    ));
    await tester.pump();
    final shot = Platform.environment['SHOT'] ?? 'hillclimb-final';
    await expectLater(find.byType(DayRoom), matchesGoldenFile('../screenshots/room-$shot.png'));
  });
}
