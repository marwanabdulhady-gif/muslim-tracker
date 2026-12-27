import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/docs/library.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/doodle.dart';
import 'package:muslim_leader/logic/ink.dart';
import 'package:muslim_leader/logic/room_own.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/screens/doodle_screen.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/doodles/ink_paper.dart';

import 'helpers/test_helper.dart';

/// What in the room is the user's own: their books, their wird, their drawings.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await openTestBoxes();
  });
  tearDownAll(Hive.close);
  setUp(() => Hive.box('settings').clear());

  const line = InkStroke(InkTool.crayon, Colors.red, 20, [Offset(100, 100), Offset(400, 300)]);
  Drawing drawing(String id, {bool hung = true}) => Drawing(id: id, strokes: const [line], hung: hung);

  test('books being read stand first, the finished ones after them', () {
    LibItem book(String id, int read) => LibItem(id: id, type: LibType.book, title: id, total: 300, createdAt: DateTime(2026), log: {'2026-01-01': read});
    final books = booksOf([book('done', 300), book('reading', 150)]);
    expect([for (final b in books) b.done], [false, true]);
    expect(books.first.read, 0.5);
  });

  test('the stand holds the surah of the day, then the last one of two weeks', () {
    DailyEntry day(String date, [String surah = '']) => DailyEntry.createDefault('${date}_adultMale_guest').copyWith(quranSurah: surah);
    final now = DateTime(2026, 12, 27), bare = day('2026-12-27');
    expect(onTheStand(day('2026-12-27', 'الكهف'), now, null, const []).surah, 'الكهف');
    expect(onTheStand(bare, now, null, [bare, day('2026-12-20', 'يس')]).surah, 'يس');
    expect(onTheStand(bare, now, null, [day('2026-11-20', 'يس')]), (surah: '', juz: 0));
    expect(surahIn('الكهف', 'en'), 'Al-Kahf');
  });

  test('the plant only grows', () {
    final sizes = [for (var d = 0; d < 200; d++) plantAfter(d)];
    expect((sizes.first, sizes.last), (0, 4));
    for (var i = 1; i < sizes.length; i++) {
      expect(sizes[i], greaterThanOrEqualTo(sizes[i - 1]));
    }
  });

  test('drawings stay for each account; a full wall keeps the drawing without hanging it', () {
    final mine = DoodlesNotifier('a');
    for (var i = 0; i < wallHolds; i++) {
      expect(mine.keep(drawing('$i')), isTrue);
    }
    expect(mine.keep(drawing('more')), isFalse);
    expect(mine.keep(drawing('0', hung: false)), isFalse);
    expect(mine.keep(drawing('more')), isTrue);
    final back = mine.remove('1');
    expect(DoodlesNotifier('a').state.length, wallHolds);
    back();
    final again = DoodlesNotifier('a').state;
    expect(again.length, wallHolds + 1);
    expect(again.first.strokes.single.points, line.points);
    expect(DoodlesNotifier('b').state, isEmpty);
  });

  testWidgets('drawn, walked away from, and hung', (tester) async {
    final box = ProviderContainer();
    addTearDown(box.dispose);
    bool? hung;
    await tester.pumpWidget(UncontrolledProviderScope(
      container: box,
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'en'),
        localizationsDelegates: const [AppLocalizations.delegate],
        home: Builder(builder: (context) => TextButton(onPressed: () async => hung = await DoodleScreen.open(context), child: const Text('go'))),
      ),
    ));
    Future<void> settle() async {
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
    }

    Future<void> draw() async {
      await tester.tap(find.text('go'));
      await settle();
      await tester.drag(find.byType(InkPaper), const Offset(80, 60), warnIfMissed: false);
      await tester.pump();
    }

    await settle();
    await draw();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle();
    expect(hung, isFalse);
    expect(box.read(doodlesProvider).single.hung, isFalse);

    await draw();
    await tester.tap(find.text('Hang it in the room'));
    await settle();
    expect(hung, isTrue);
    expect(box.read(doodlesProvider).length, 2);
    expect([for (final d in box.read(doodlesProvider)) if (d.hung) d.id], [box.read(doodlesProvider).first.id]);
  });
}
