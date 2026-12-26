import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_leader/factories/section_factory.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/day_room.dart';

/// «غرفة اليوم»: six tappable zones over the original isometric room.
/// flutter_accessibility_as_code: every zone is a Semantics button with a
/// spoken label + summary (never colour alone), >=48dp, authored sortKey.
/// flutter_widget_golden_a11y_testing: pinned 360dp device, Arabic RTL,
/// 2.0 text scale, overflow asserted — never swallowed.
void main() {
  SectionDef def(String id, String title, double progress, String summary) => SectionDef(
        id: id,
        title: title,
        color: Colors.teal,
        progress: progress,
        summary: summary,
        build: (_) => const SizedBox.shrink(),
      );

  List<SectionDef> sections() => [
        def('prayer', 'الصلاة', 0.6, '3 / 5 فرض'),
        def('knowledge', 'المعرفة', 0.5, 'اليوم +12'),
        def('tasks', 'مهامي', 0, 'لسه ما فيش مهمة'),
        def('water', 'المية', 0.75, '6 / 8 أكواب'),
        def('fitness', 'الرياضة', 0.4, '12 دقيقة'),
        def('selfCare', 'العناية', 0.2, '★☆☆☆☆'),
      ];

  Widget host({double textScale = 1.0}) => MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(textScale),
            disableAnimations: true, // reduced motion: no ambient loop
          ),
          child: child!,
        ),
        home: Scaffold(body: SingleChildScrollView(child: DayRoom(sections: sections()))),
      );

  void useDevice(WidgetTester tester) {
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(360, 800) * 3.0;
    addTearDown(tester.view.reset);
  }

  testWidgets('room shows six zones with spoken labels and summaries', (tester) async {
    useDevice(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host());
    await tester.pump();

    for (final label in ['صلاة', 'قراءة', 'شغل', 'قهوة ومية', 'مشي ورياضة', 'سناك وعناية']) {
      expect(find.text(label), findsOneWidget, reason: 'zone $label visible');
    }
    expect(find.text('3 / 5 فرض'), findsOneWidget);
    expect(find.text('12 دقيقة'), findsOneWidget);

    // Every zone is a button node whose label carries state in words.
    final buttons = tester.semantics.simulatedAccessibilityTraversal();
    final labels = buttons.map((n) => n.label).toList();
    expect(labels.any((l) => l.contains('صلاة') && l.contains('3 / 5')), isTrue,
        reason: 'prayer zone announces label + summary: $labels');
    for (final node in buttons) {
      if (node.hasFlag(SemanticsFlag.isButton)) {
        expect(node.rect.height, greaterThanOrEqualTo(48),
            reason: 'zone target >=48dp: ${node.label}');
      }
    }
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('room at 360dp, Arabic RTL, 2.0 text — no overflow', (tester) async {
    useDevice(tester);
    await tester.pumpWidget(host(textScale: 2.0));
    await tester.pump();
    expect(find.byType(DayRoom), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
