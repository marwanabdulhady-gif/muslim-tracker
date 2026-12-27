import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart' show nowProvider;
import 'package:muslim_leader/logic/reminder_plan.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/animated_emoji.dart';
import 'package:muslim_leader/widgets/illustrations/base.dart';
import 'package:muslim_leader/widgets/illustrations/flipbook.dart';

class _Counts extends CustomPainter {
  final VoidCallback painted;
  const _Counts(this.painted);
  @override
  void paint(Canvas canvas, Size size) => painted();
  @override
  bool shouldRepaint(_Counts old) => false;
}

class _LaysOut extends SingleChildRenderObjectWidget {
  final VoidCallback laid;
  const _LaysOut(this.laid, {super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _RenderLaysOut(laid);
}

class _RenderLaysOut extends RenderProxyBox {
  final VoidCallback laid;
  _RenderLaysOut(this.laid);
  @override
  void performLayout() {
    laid();
    super.performLayout();
  }
}

void main() {
  Widget app(Widget child) => MaterialApp(theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'), home: child);
  Future<void> beats(WidgetTester tester, int n) async {
    for (var i = 0; i < n; i++) {
      await tester.pump(Flipbook.beat);
    }
  }

  testWidgets('a moving drawing leaves the page around it alone', (tester) async {
    var page = 0, laid = 0, drawn = 0;
    await tester.pumpWidget(app(LayoutBuilder(
      builder: (context, _) => _LaysOut(
        () => laid++,
        child: CustomPaint(
          painter: _Counts(() => page++),
          child: Column(children: [
            Illustration(painter: (_, __, ___, ____, _____) => drawn++, color: Colors.red, smooth: true),
            const AnimatedEmoji('💧', motion: EmojiMotion.wiggle),
            FlipMove(move: (page) => Matrix4.rotationZ(page * 0.01), child: const Text('x')),
          ]),
        ),
      ),
    )));
    await beats(tester, 6);
    page = laid = drawn = 0;
    await beats(tester, 30);
    expect(drawn, 30);
    expect((page, laid), (0, 0));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a drawing scrolled out of sight waits, and goes on when it is back', (tester) async {
    var drawn = 0;
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(app(SingleChildScrollView(
      controller: scroll,
      child: Column(children: [Illustration(painter: (_, __, ___, ____, _____) => drawn++, color: Colors.red), const SizedBox(height: 3000)]),
    )));
    await beats(tester, 6);
    scroll.jumpTo(1500);
    await tester.pump();
    drawn = 0;
    await beats(tester, 30);
    expect(drawn, 0);
    scroll.jumpTo(0);
    await tester.pump();
    drawn = 0;
    await beats(tester, 30);
    expect(drawn, greaterThan(8));
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a FlipMove is seen and touched where it has moved to', (tester) async {
    var taps = 0;
    await tester.pumpWidget(app(Align(
      alignment: Alignment.topLeft,
      child: FlipMove(move: (_) => Matrix4.translationValues(20, 0, 0), child: GestureDetector(onTap: () => taps++, child: const ColoredBox(color: Colors.red, child: SizedBox.square(dimension: 50)))),
    )));
    expect(tester.getTopLeft(find.byType(GestureDetector).last).dx, 20);
    await tester.tapAt(const Offset(10, 25));
    expect(taps, 0);
    await tester.tapAt(const Offset(40, 25));
    expect(taps, 1);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the drawings rest sooner while the battery saver is on', (tester) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('muslim_leader/power'), (_) async => true);
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(const MethodChannel('muslim_leader/power'), null));
    var drawn = 0;
    await tester.pumpWidget(app(Illustration(painter: (_, __, ___, ____, _____) => drawn++, color: Colors.red)));
    await beats(tester, 100);
    expect(drawn, greaterThan(25));
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    drawn = 0;
    await beats(tester, 30);
    expect(drawn, 0);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('the clock stops while the app is away, and is right on coming back', (tester) async {
    final c = ProviderContainer();
    var ticks = 0;
    c.listen(nowProvider, (_, __) => ticks++);
    await tester.pump();
    ticks = 0;
    await tester.pump(const Duration(seconds: 61));
    expect(ticks, 2);
    for (final s in const [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    ticks = 0;
    await tester.pump(const Duration(minutes: 10));
    expect(ticks, 0);
    for (final s in const [AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
      tester.binding.handleAppLifecycleStateChanged(s);
    }
    await tester.pump();
    expect(ticks, 1);
    c.dispose();
  });

  group('reminders', () {
    late List<String> told;
    late ReminderPlan plan;
    var refuse = false;
    setUp(() {
      told = [];
      refuse = false;
      plan = ReminderPlan(clear: () async => told.add('clear'), cancel: (id) async => told.add('cancel $id'));
    });
    Map<int, PlannedReminder> wanted(Map<int, String> m) => {
          for (final e in m.entries)
            e.key: (
              same: e.value,
              set: () async {
                if (refuse) throw StateError('refused');
                told.add('set ${e.key} ${e.value}');
              }
            ),
        };

    test('only what changed is told to the phone', () async {
      await plan.become(wanted({1: 'asr', 2: 'isha'}));
      expect(told, ['clear', 'set 1 asr', 'set 2 isha']);
      told.clear();
      await plan.become(wanted({1: 'asr', 2: 'isha'}));
      expect(told, isEmpty);
      await plan.become(wanted({2: 'isha, firmer', 3: 'fajr'}));
      expect(told, ['cancel 1', 'set 2 isha, firmer', 'set 3 fajr']);
    });

    test('what the phone refused is tried again', () async {
      await plan.become(wanted({}));
      refuse = true;
      await expectLater(plan.become(wanted({1: 'asr'})), throwsStateError);
      refuse = false;
      told.clear();
      await plan.become(wanted({1: 'asr'}));
      expect(told, ['set 1 asr']);
    });

    test('emptied, everything is set again; one set outside the plan is taken back', () async {
      await plan.become(wanted({1: 'asr'}));
      await plan.empty();
      told.clear();
      await plan.become(wanted({1: 'asr'}));
      expect(told, ['set 1 asr']);
      plan.add(1999);
      told.clear();
      await plan.become(wanted({1: 'asr'}));
      expect(told, ['cancel 1999']);
    });
  });
}
