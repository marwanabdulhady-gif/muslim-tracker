import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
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
}
