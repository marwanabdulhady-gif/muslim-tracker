import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/coach_look.dart';
import 'package:muslim_leader/widgets/illustrations/coach_figure.dart';
import 'package:muslim_leader/widgets/illustrations/coach_pose.dart';
void main() {
  test('frames', () async {
    const cols = 6, rows = 5, s = 300.0;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec)..drawColor(const Color(0xFFFDF8E8), BlendMode.src);
    const ts = [0.0, 0.06, 0.4, 0.55, 0.65, 0.76];
    const men = [CoachLook(), CoachLook(person: 1, beard: CoachBeard.long), CoachLook(person: 3, age: CoachAge.kid)];
    const women = [CoachLook(), CoachLook(person: 2, head: 1)];
    for (var i = 0; i < cols * rows; i++) {
      c.save();
      c.translate(i % cols * s, i ~/ cols * s);
      c.scale(s / 100);
      final r = i ~/ cols;
      paintCoach(c, posePray(ts[i % cols]), r < 3 ? men[r] : women[r - 3], her: r > 2, full: true);
      c.restore();
    }
    final img = await rec.endRecording().toImage((cols * s).round(), (rows * s).round());
    File('/tmp/pray.png').writeAsBytesSync((await img.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
  });
}
