import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_leader/factories/section_factory.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/overview.dart';

/// Accessibility slice: the Today overview grid (section tiles + zoom
/// transition) at the conditions that break layouts on real devices —
/// 360dp wide, Arabic RTL, 2.0 text scale.
///
/// flutter_accessibility_as_code: no ellipsis/FittedBox to make a label
/// fit; text wraps into flexible heights, and traversal order is authored
/// with sortKey, never inherited from layout.
/// flutter_widget_golden_a11y_testing: pinned device (physicalSize =
/// logical * dpr, reset in tearDown), MediaQuery layered via
/// MaterialApp.builder copyWith, pump() not pumpAndSettle(), overflow
/// asserted — never swallowed.
void main() {
  const longTitle = 'أذكار الصباح والمساء وقراءة ورد القرآن اليومي كاملًا';
  const longSummary = 'أنجزت اليوم ثلاث صلوات في وقتها وقرأت صفحتين من الورد '
      'وشربت ستة أكواب من الماء وبقي عليك القليل قبل النوم';
  const secondTitle = 'الرياضة والمشي';
  const secondSummary = 'مشيت أربعة آلاف خطوة اليوم';

  List<SectionDef> sections() => [
        SectionDef(
          id: 'adhkar',
          title: longTitle,
          color: Colors.teal,
          emoji: '📿',
          progress: 0.5,
          summary: longSummary,
          build: (_) => const SizedBox.shrink(),
        ),
        SectionDef(
          id: 'sport',
          title: secondTitle,
          color: Colors.orange,
          emoji: '🚶',
          progress: 0.25,
          summary: secondSummary,
          build: (_) => const SizedBox.shrink(),
        ),
      ];

  void useDevice(WidgetTester tester) {
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(360, 800) * 3.0;
    addTearDown(tester.view.reset);
  }

  Widget host(Widget home) => MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2.0),
          ),
          child: child!,
        ),
        home: home,
      );

  testWidgets(
      'overview tiles: Arabic RTL, 2.0 text, 360dp — title and summary '
      'wrap instead of ellipsising, no overflow', (tester) async {
    useDevice(tester);
    await tester.pumpWidget(host(Scaffold(
      body: SingleChildScrollView(child: OverviewGrid(sections: sections())),
    )));
    // Stepped pumps: a single 1s jump does not run the tiles' entrance
    // animation to completion, and mid-animation tiles have no semantics
    // node yet. pump(duration), never pumpAndSettle() — the emoji motion
    // repeats forever.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }

    // Harness conditions really reached the surface.
    final context = tester.element(find.byType(OverviewGrid));
    expect(MediaQuery.sizeOf(context).width, 360);
    expect(MediaQuery.textScalerOf(context).scale(10), 20);
    expect(Directionality.of(context), TextDirection.rtl);
    expect(tester.takeException(), isNull,
        reason: 'nothing may overflow at 2.0 Arabic on 360dp');

    // No truncation machinery on the tile texts: they wrap.
    for (final text in [longTitle, longSummary]) {
      final widget = tester.widget<Text>(find.text(text));
      expect(widget.overflow, isNot(TextOverflow.ellipsis),
          reason: '"$text" must wrap, not ellipsise');
      expect(widget.maxLines, isNull,
          reason: '"$text" must not be capped to a fixed line count');
    }

    // Geometry proves the wrap really happened: at 2.0 on a half-width
    // (~165dp) tile the long title needs several lines and the summary
    // more than the old two-line cap, so both grow taller than the
    // truncated heights (title 1 line, summary 2 lines).
    final titleSize = tester.getSize(find.text(longTitle));
    final summarySize = tester.getSize(find.text(longSummary));
    expect(titleSize.height, greaterThan(80),
        reason: 'title must wrap onto multiple lines, got $titleSize');
    expect(summarySize.height, greaterThan(90),
        reason: 'summary must wrap past two lines, got $summarySize');

    // The taller tile still fits inside the narrow screen.
    final tileRect = tester.getRect(find.byType(OverviewTile).first);
    expect(tileRect.left, greaterThanOrEqualTo(0));
    expect(tileRect.right, lessThanOrEqualTo(360));
  });

  testWidgets(
      'overview tiles: traversal order is authored with sortKey in '
      'section order', (tester) async {
    useDevice(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(Scaffold(
      body: SingleChildScrollView(child: OverviewGrid(sections: sections())),
    )));
    // Stepped pumps: a single 1s jump does not run the tiles' entrance
    // animation to completion, and mid-animation tiles have no semantics
    // node yet. pump(duration), never pumpAndSettle() — the emoji motion
    // repeats forever.
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);

    // One clean button node per tile: title, summary and progress once —
    // the visual texts are excluded, not read a second time.
    final first = tester
        .getSemantics(find.bySemanticsLabel('$longTitle: $longSummary 50%'));
    final second = tester.getSemantics(
        find.bySemanticsLabel('$secondTitle: $secondSummary 25%'));
    expect(first.sortKey, isA<OrdinalSortKey>(),
        reason: 'tile traversal must be authored, not layout-inherited');
    expect(second.sortKey, isA<OrdinalSortKey>());
    expect((first.sortKey! as OrdinalSortKey).order,
        lessThan((second.sortKey! as OrdinalSortKey).order),
        reason: 'first section must be traversed before the second');
    handle.dispose();
  });

  testWidgets(
      'zoom transition: page scales into the tile rect without a '
      'FittedBox shrinking its text', (tester) async {
    useDevice(tester);
    await tester.pumpWidget(host(Scaffold(
      body: Builder(
        builder: (context) => Center(
          child: ElevatedButton(
            onPressed: () => Navigator.of(context).push(ZoomRoute(
              origin: const Rect.fromLTWH(20, 100, 160, 180),
              builder: (_) => const Scaffold(body: Text('صفحة القسم')),
            )),
            child: const Text('افتح'),
          ),
        ),
      ),
    )));
    await tester.pump();
    await tester.tap(find.text('افتح'));
    await tester.pump();
    // Mid-transition: the incoming page is scaled into the growing rect.
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('صفحة القسم'), findsOneWidget);
    expect(find.byType(FittedBox), findsNothing,
        reason: 'the zoom must scale via transform, not FittedBox');
    expect(tester.takeException(), isNull);
    // Let the transition finish so no ticker is left running.
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });
}
