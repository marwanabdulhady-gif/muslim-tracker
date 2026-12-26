import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/widgets/ui/motion.dart';

/// Hit-area batch (backlog remainder): small visuals (38dp tie buttons,
/// 30dp colour swatches, 28dp prayer star) keep their look but expose a
/// 48dp touch target, per flutter_accessibility_as_code (48dp standard)
/// measured by computed geometry (flutter_widget_golden_a11y_testing).
void main() {
  Future<void> pump(WidgetTester tester, Widget child) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Center(child: child)),
    ));
  }

  testWidgets('minTarget expands hit area to 48 without growing visual',
      (tester) async {
    var taps = 0;
    await pump(
      tester,
      TapScale(
        minTarget: 48,
        semanticLabel: 'call',
        semanticSelected: true,
        onTap: () => taps++,
        child: Container(
          key: const Key('visual'),
          width: 30,
          height: 30,
          color: Colors.green,
        ),
      ),
    );
    expect(tester.getSize(find.byKey(const Key('visual'))),
        const Size(30, 30));
    final target = tester.getSize(find.byType(TapScale));
    expect(target.width, greaterThanOrEqualTo(48));
    expect(target.height, greaterThanOrEqualTo(48));
    // A tap 20dp from centre misses the 30dp visual but hits the target.
    final centre = tester.getCenter(find.byType(TapScale));
    await tester.tapAt(centre + const Offset(20, 0));
    expect(taps, 1);
    expect(
      tester.getSemantics(find.bySemanticsLabel('call')),
      matchesSemantics(
        label: 'call',
        isButton: true,
        isSelected: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
  });

  testWidgets('without minTarget the target stays the visual size',
      (tester) async {
    await pump(
      tester,
      TapScale(
        onTap: () {},
        child: Container(width: 30, height: 30, color: Colors.green),
      ),
    );
    expect(tester.getSize(find.byType(TapScale)), const Size(30, 30));
  });
}
