import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/child_lab/film.dart';

void main() {
  test('film', () async {
    await ui.loadFontFromList(File('assets/fonts/Marhey-Bold.ttf').readAsBytesSync(), fontFamily: 'Marhey');
    final film = switch (Platform.environment['FILM']) { 'day' => DayFilm(), 'art' => ArtFilm(), _ => Film() }, stills = Platform.environment['AT'];
    Future<ByteData> shot(double t, ui.ImageByteFormat f) async {
      final r = ui.PictureRecorder();
      film.frame(ui.Canvas(r), t);
      final pic = r.endRecording(), img = await pic.toImage(frameSize.width.toInt(), frameSize.height.toInt());
      final b = await img.toByteData(format: f);
      img.dispose();
      pic.dispose();
      return b!;
    }

    if (stills != null) {
      for (final s in stills.split(',')) {
        File('/tmp/film/s$s.png').writeAsBytesSync((await shot(double.parse(s), ui.ImageByteFormat.png)).buffer.asUint8List());
      }
      return;
    }
    const fps = 25;
    final part = int.parse(Platform.environment['PART']!), n = film.long * fps ~/ 3;
    final ff = await Process.start('ffmpeg', ['-v', 'error', '-y', '-f', 'rawvideo', '-pix_fmt', 'rgba', '-s', '720x1280', '-r', '$fps', '-i', '-', '-c:v', 'libx264', '-crf', '20', '-preset', 'medium', '-pix_fmt', 'yuv420p', '-movflags', '+faststart', '/tmp/film/p$part.mp4']);
    ff.stderr.listen(stderr.add);
    for (var i = part * n; i < (part + 1) * n; i++) {
      ff.stdin.add((await shot(i / fps, ui.ImageByteFormat.rawRgba)).buffer.asUint8List());
      if (i % 5 == 0) await ff.stdin.flush();
    }
    await ff.stdin.close();
    expect(await ff.exitCode, 0);
  },
      timeout: const Timeout(Duration(minutes: 30)),
      skip: Platform.environment.keys.any(const {'AT', 'PART'}.contains) ? false : 'Films the prototype of the child\'s room: set FILM, and PART or AT');
}
