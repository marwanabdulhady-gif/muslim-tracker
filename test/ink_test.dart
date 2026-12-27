import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/ink.dart';
import 'package:muslim_leader/widgets/doodles/ink_paper.dart';

void main() {
  const blue = Color(0xFF3E7CB1);

  test('a drawing comes back as it was kept', () {
    final drawn = [
      InkStroke(InkTool.pen, blue, 7, const [Offset(10, 990), Offset(0, 1500), Offset(1000, 3), Offset(400, 40000)]),
      InkStroke(InkTool.crayon, const Color(0x80FF0000), 40, const [Offset(5, 5)]),
    ];
    final back = Strokes.read(Strokes.write(drawn));
    expect(back.length, 2);
    for (final (i, s) in back.indexed) {
      expect((s.tool, s.color, s.width), (drawn[i].tool, drawn[i].color, drawn[i].width));
      expect(s.points, drawn[i].points);
    }
    expect(Strokes.depth(back), 40003.5);
  });

  test('it is small, and a spoiled line loses only itself', () {
    final page = [
      for (var i = 0; i < 150; i++) InkStroke(InkTool.pen, blue, 6, [for (var j = 0; j < 30; j++) Offset(j * 6.0, i * 8.0 + j % 5)]),
    ];
    final text = Strokes.write(page);
    expect(text.length, lessThan(15000));
    final lines = text.split('\n')..[3] = 'x,!! ??';
    expect(Strokes.read(lines.join('\n')).length, 149);
    expect(Strokes.read(''), isEmpty);
  });

  testWidgets('one finger draws, two scroll, the eraser and undo take back', (tester) async {
    final pen = InkPen();
    var scrolled = 0.0;
    addTearDown(pen.dispose);
    await tester.pumpWidget(MaterialApp(
      home: SingleChildScrollView(child: SizedBox(width: 500, child: InkPaper(pen: pen, height: 900, onScroll: (d) => scrolled += d))),
    ));
    await tester.dragFrom(const Offset(100, 100), const Offset(0, 200));
    expect(pen.strokes.length, 1);
    final k = Strokes.across / tester.getSize(find.byType(InkPaper)).width;
    expect(pen.strokes.single.points.first, const Offset(100, 100) * k);
    expect(tester.getTopLeft(find.byType(InkPaper)).dy, 0); // the page stayed

    final a = await tester.startGesture(const Offset(200, 100), pointer: 7);
    await a.moveBy(const Offset(0, 40));
    final b = await tester.startGesture(const Offset(300, 100), pointer: 8);
    await b.moveBy(const Offset(0, -30));
    await a.up();
    await b.up();
    expect(pen.strokes.length, 1);
    expect(scrolled, lessThan(0));

    pen.rub();
    await tester.dragFrom(const Offset(60, 200), const Offset(100, 0));
    expect(pen.isEmpty, isTrue);
    pen.undo();
    expect(pen.strokes.length, 1);
    pen.undo();
    expect(pen.isEmpty, isTrue);
    expect(pen.canUndo, isFalse);
  });
}
