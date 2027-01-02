import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/base.dart';
import 'package:muslim_leader/widgets/illustrations/flipbook.dart';

void main() {
  testWidgets('drawings rest when nobody touches the screen or it is left, and wake after', (tester) async {
    var last = 0;
    Widget app({bool seen = true}) => TickerMode(
          enabled: seen,
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Flip(builder: (_, page, __) {
              last = page;
              return const SizedBox.expand();
            }),
          ),
        );
    Future<int> turned(Duration d) async {
      final from = last;
      for (var t = Duration.zero; t < d; t += Flipbook.page) {
        await tester.pump(Flipbook.page);
      }
      return last - from;
    }

    await tester.pumpWidget(app());
    expect(await turned(const Duration(seconds: 1)), 10);
    await turned(Flipbook.patience);
    expect(await turned(const Duration(seconds: 2)), 0);
    expect(tester.binding.hasScheduledFrame, isFalse); // nothing is drawn at rest

    await tester.tapAt(const Offset(50, 50));
    expect(await turned(const Duration(seconds: 1)), 10);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(await turned(const Duration(seconds: 1)), 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(await turned(const Duration(seconds: 1)), 10);

    await tester.pumpWidget(app(seen: false));
    expect(await turned(const Duration(seconds: 1)), 0);
  });

  testWidgets('a person moves at every beat, the drawings around it page by page', (tester) async {
    final drawn = [0, 0];
    Widget drawing(int i) => Illustration(painter: (_, __, ___, ____, _____) => drawn[i]++, color: Colors.red, smooth: i == 1);
    await tester.pumpWidget(MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'), home: Column(children: [drawing(0), drawing(1)])));
    await tester.pump();
    drawn.fillRange(0, 2, 0);
    for (var i = 0; i < 30; i++) {
      await tester.pump(Flipbook.beat);
    }
    expect(drawn, [10, 30]);
    for (var i = 0; i < 31; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    drawn.fillRange(0, 2, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(drawn, [0, 0]);
  });
}
