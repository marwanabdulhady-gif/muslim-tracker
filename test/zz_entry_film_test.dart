import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/entry_lab/entry_film.dart';
import 'package:muslim_leader/logic/dialect_profile.dart';
import 'package:muslim_leader/widgets/illustrations/flipbook.dart';

void main() {
  testWidgets('film', (tester) async {
    final env = Platform.environment, her = env['HER'] != null;
    expect(appLine(Dialect.egyptian, her), her ? 'عاملة إيه النهارده؟' : 'عامل إيه النهارده؟');
    expect(appLine(Dialect.hijazi, her), 'كيف كان يومك؟');
    await tester.runAsync(() async {
      for (final (family, files) in const [('Marhey', ['Marhey-Regular', 'Marhey-Bold']), ('Aref Ruqaa', ['ArefRuqaa-Regular', 'ArefRuqaa-Bold'])]) {
        final l = FontLoader(family);
        for (final f in files) {
          l.addFont(File('assets/fonts/$f.ttf').readAsBytes().then((b) => ByteData.sublistView(b)));
        }
        await l.load();
      }
    });
    tester.view
      ..physicalSize = frameSize
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    Flipbook.stay();
    final now = ValueNotifier(0.0), key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Marhey'),
      home: Directionality(textDirection: TextDirection.rtl, child: Material(child: RepaintBoundary(key: key, child: ValueListenableBuilder(valueListenable: now, builder: (_, t, child) => EntryFilm(t, her: her))))),
    ));
    Future<ByteData> shot(ui.ImageByteFormat f) async => (await tester.runAsync(() async {
          final img = await (key.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage();
          final b = await img.toByteData(format: f);
          img.dispose();
          return b!;
        }))!;

    if (env['AT'] case final stills?) {
      for (final s in stills.split(',')) {
        now.value = double.parse(s);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.pump(const Duration(milliseconds: 400));
        final b = await shot(ui.ImageByteFormat.png);
        File('/tmp/film/s$s${her ? 'h' : ''}.png').writeAsBytesSync(b.buffer.asUint8List());
      }
    } else {
      const fps = 25;
      final part = int.parse(env['PART']!), of = int.parse(env['OF']!), all = (filmLong * fps).round(), a = all * part ~/ of, z = all * (part + 1) ~/ of;
      final raw = File('/tmp/film/p$part.fifo').openSync(mode: FileMode.writeOnly);
      now.value = a / fps;
      await tester.pump();
      if (a > 0) await tester.pump(Duration(milliseconds: a * 40)); // the breeze goes on where the last part left it
      await tester.pump(const Duration(milliseconds: 40));
      for (var i = a; i < z; i++) {
        now.value = i / fps;
        await tester.pump(const Duration(milliseconds: 40));
        raw.writeFromSync((await shot(ui.ImageByteFormat.rawRgba)).buffer.asUint8List());
      }
      raw.closeSync();
    }
    Flipbook.leave();
    await tester.pumpWidget(const SizedBox());
  }, skip: Platform.environment['AT'] == null && Platform.environment['PART'] == null, timeout: const Timeout(Duration(minutes: 30))); // only films when asked
}
