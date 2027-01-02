import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/room/notebook.dart';

const _tabs = [
  PageTab('day', 'يومي', Color(0xFFF3C766)),
  PageTab('rug', 'عبادتي', Color(0xFFB9D08B)),
  PageTab('mat', 'جسمي', Color(0xFFE8C39A)),
  PageTab('seat', 'قلبي', Color(0xFFF2B8C6)),
];

void main() {
  late List<String>? moved;
  late String? hidden;
  late int arranged;

  Future<void> open(WidgetTester t) async {
    moved = null;
    hidden = null;
    arranged = 0;
    t.view.physicalSize = const Size(390 * 2, 700 * 2);
    t.view.devicePixelRatio = 2;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      theme: AppThemes.getTheme(UserRole.adultMale),
      locale: const Locale('ar'),
      supportedLocales: const [Locale('ar'), Locale('en')],
      localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
      home: Scaffold(
        body: OpenNotebook(
          tabs: _tabs,
          open: 'day',
          onTab: (_) {},
          onUp: () {},
          onDown: () {},
          fixed: const {'day'},
          onMoveTabs: (ids) => moved = ids,
          onHideTab: (id) => hidden = id,
          onArrangeTabs: () => arranged++,
          child: const SizedBox.expand(),
        ),
      ),
    ));
    for (var i = 0; i < 6; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<TestGesture> hold(WidgetTester t, String label) async {
    final g = await t.startGesture(t.getCenter(find.text(label)));
    await t.pump(const Duration(milliseconds: 500));
    return g;
  }

  testWidgets('a held tab moves along its row, under the finger', (t) async {
    await open(t);
    final g = await hold(t, 'جسمي');
    final to = t.getCenter(find.text('عبادتي').first);
    await g.moveTo(to - const Offset(0, 2));
    await t.pump();
    await g.moveTo(to);
    await t.pump();
    await g.up();
    await t.pump();
    expect(moved, ['day', 'mat', 'rug', 'seat']);
    expect(hidden, isNull);
  });

  testWidgets('let go on the page, it is put away', (t) async {
    await open(t);
    final g = await hold(t, 'قلبي');
    await g.moveBy(const Offset(0, 40));
    await t.pump();
    expect(find.text('سيبه هنا عشان يستخبى'), findsOneWidget);
    await g.moveTo(t.getCenter(find.text('سيبه هنا عشان يستخبى')));
    await t.pump();
    await g.up();
    await t.pump();
    expect(hidden, 'seat');
    expect(moved, isNull);
    expect(find.text('سيبه هنا عشان يستخبى'), findsNothing);
  });

  testWidgets('held and let go where it was, the list of all the tabs opens', (t) async {
    await open(t);
    final g = await hold(t, 'جسمي');
    await g.up();
    await t.pump();
    expect(arranged, 1);
    expect(moved, isNull);
    expect(hidden, isNull);
  });

  testWidgets('the day stays where it is', (t) async {
    await open(t);
    final g = await hold(t, 'يومي');
    expect(find.text('سيبه هنا عشان يستخبى'), findsNothing);
    await g.up();
    await t.pump();
    expect(arranged, 0);
  });
}
