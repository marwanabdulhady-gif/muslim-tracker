import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/room.dart' show roomAt;
import 'child_room.dart';

const filmLong = 54.0;
const phone = Size(390, 844), frameSize = Size(720, 1280);
const _k = 1.36;

/// One thing someone does: from due, where, walking to where, how fast.
class Act {
  final double from;
  final CoachMood mood;
  final Offset at;
  final Offset? to;
  final double pace, start;
  final bool? sits;
  final double slope;
  const Act(this.from, this.mood, this.at, {this.to, this.pace = 1, this.start = 0, this.sits, this.slope = 0});
}

final _home = roomAt(5.6, 7.0), _kidHome = roomAt(7.5, 6.3);
final _pc = roomAt(6.95, 10.15), _pk = roomAt(6.95, 8.3);
final _hide = roomAt(1.6, 5.0), _peek = roomAt(0.95, 5.6), _found = roomAt(2.4, 8.0), _look = roomAt(7.4, 6.2);
final _tc = roomAt(5.0, 7.4), _tk = roomAt(7.2, 5.9);

final coachActs = [
  Act(0, CoachMood.wave, _home, pace: 1.3),
  Act(5.2, CoachMood.water, _home, pace: 1.25),
  Act(10.6, CoachMood.clap, _home, pace: 1.4),
  Act(13.6, CoachMood.listen, _home, pace: 1.3),
  Act(16.2, CoachMood.walk, _home, to: _pc),
  Act(17.6, CoachMood.pray, _pc, pace: 1.6, start: 0.07, slope: 0.5),
  Act(26.0, CoachMood.happy, _pc, pace: 1.4),
  Act(28.4, CoachMood.walk, _pc, to: _home),
  Act(29.8, CoachMood.come, _home, pace: 1.4),
  Act(32.2, CoachMood.clap, _home, pace: 1.5),
  Act(36.4, CoachMood.hush, _home, pace: 1.6),
  Act(37.7, CoachMood.walk, _home, to: _found),
  Act(38.9, CoachMood.walk, _found, to: _hide),
  Act(39.6, CoachMood.hush, _hide, to: _peek, pace: 0.8, sits: true),
  Act(42.8, CoachMood.walk, _peek, to: _found, pace: 1.5),
  Act(43.6, CoachMood.laugh, _found, pace: 1.3, start: 0.1),
  Act(44.6, CoachMood.walk, _found, to: _tc),
  Act(46.0, CoachMood.read, _tc, sits: true),
];
final kidActs = [
  Act(0, CoachMood.jump, _kidHome, pace: 1.3),
  Act(4.4, CoachMood.listen, _kidHome, pace: 1.4),
  Act(6.8, CoachMood.water, _kidHome, pace: 1.35),
  Act(10.6, CoachMood.strong, _kidHome, pace: 1.4),
  Act(13.6, CoachMood.listen, _kidHome, pace: 1.3),
  Act(16.2, CoachMood.walk, _kidHome, to: _pk),
  Act(17.6, CoachMood.pray, _pk, pace: 1.6, start: 0.058, slope: 0.5),
  Act(26.0, CoachMood.highFive, _pk, pace: 1.4),
  Act(28.4, CoachMood.walk, _pk, to: _kidHome),
  Act(29.8, CoachMood.jump, _kidHome, pace: 1.4),
  Act(32.2, CoachMood.cheer, _kidHome, pace: 1.5),
  Act(36.4, CoachMood.listen, _kidHome, pace: 1.6),
  Act(37.7, CoachMood.search, _look, pace: 1.3),
  Act(43.0, CoachMood.jump, _look, pace: 1.5),
  Act(44.6, CoachMood.walk, _look, to: _tk),
  Act(46.0, CoachMood.listen, _tk, sits: true, pace: 0.8),
  Act(50.2, CoachMood.sleepy, _tk, sits: true, pace: 0.9),
];

const lines = [
  (0.3, 'يوسف! وحشتني.\nتعالى نلعب.'),
  (5.0, 'عطشان؟ اشرب معايا\nوشوف السمكة هتعمل إيه.'),
  (10.4, 'هوبّااا! شفت النطّة؟\nفرحانة بيك.'),
  (13.8, 'العصر دخل.\nنصلّي جنب بعض؟'),
  (26.0, 'تقبّل الله يا بطل!\nفانوس العصر نوّر.'),
  (29.8, 'اللعب عايز يروّح بيته.\nمين يلمّ أسرع؟'),
  (33.8, 'غلبتني!\nإيدك أسرع مني.'),
  (36.4, 'غمّض وعدّ لعشرة...\nوأنا هستخبى!'),
  (40.2, 'أنا مش هنا خالص...\nدوّر كويس.'),
  (43.0, 'هههه لقيتني!\nعليك المرة الجاية.'),
  (46.4, 'طفّينا النور.\nبُصّ فوق كده!'),
  (49.6, 'كل نجمة حاجة حلوة عملتها.\nتصبح على خير يا يوسف.'),
];
const titles = [
  (0.0, 'غرفة صغيرة بتاعته لوحده'),
  (5.0, 'يشرب، فالسمكة تتنطّط'),
  (13.6, 'يصلّي جنب المرشد'),
  (29.6, 'يرتّب وكأنها لعبة'),
  (36.4, 'المرشد بيلعب معاه بجد'),
  (45.8, 'بالليل، نجومه بتنوّر'),
];
final taps = [(6.2, bowlAt), (15.4, lampAt(2) + const Offset(0, 14)), (31.6, chestAt), (42.6, _peek + const Offset(-4, -44))];
const _toys = [(Toy.ball, 9.9, 11.9, 32.0), (Toy.red, 9.9, 9.9, 32.5), (Toy.car, 8.2, 13.2, 33.0), (Toy.blue, 12.0, 12.0, 33.4), (Toy.yellow, 11.0, 10.2, 33.8)];
const _newStars = [11.2, 26.6, 35.0, 44.0];

const _eyes = [(0.0, 180.0, 206.0, 2.35), (2.6, 180.0, 214.0, 2.0), (5.6, 180.0, 214.0, 2.0), (7.4, 186.0, 192.0, 2.22), (12.6, 186.0, 192.0, 2.22), (14.4, 176.0, 214.0, 2.0), (17.6, 160.0, 236.0, 2.2), (24.6, 160.0, 236.0, 2.2), (26.2, 172.0, 212.0, 2.0), (30.0, 188.0, 222.0, 2.02), (36.0, 188.0, 222.0, 2.02), (39.6, 154.0, 206.0, 2.05), (44.4, 154.0, 206.0, 2.05), (47.8, 182.0, 206.0, 2.0), (54.0, 184.0, 196.0, 2.08)];

class Film {
  double get long => filmLong;
  List<(double, String)> get said => lines;
  List<(double, String)> get heads => titles;
  List<(double, Offset)> get touches => taps;
  List<double> get newStars => _newStars;
  List<(double, double, double, double)> get views => _eyes;
  (double, double) get prayerCut => (25.3, 26.0);
  Offset starFrom(int i) => const Offset(196, 232);
  final Map<String, ui.Image> _kept = {};
  static const _dots = 4.0;

  ui.Image _still(String key, void Function(Canvas) draw) => _kept[key] ??= () {
        final r = ui.PictureRecorder(), c = Canvas(r);
        c
          ..scale(_dots)
          ..translate(-layerBox.left, -layerBox.top);
        draw(c);
        return r.endRecording().toImageSync((layerBox.width * _dots).ceil(), (layerBox.height * _dots).ceil());
      }();
  void _put(Canvas c, ui.Image i, [double a = 1]) => c.drawImageRect(i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), layerBox, Paint()
    ..filterQuality = FilterQuality.medium
    ..color = Colors.white.withValues(alpha: a));

  double nightAt(double t) => ez(t, 45.0, 47.2);

  void _who(Canvas c, List<Act> acts, bool kid, double t) {
    var i = acts.lastIndexWhere((a) => t >= a.from);
    final a = acts[i], end = i + 1 < acts.length ? acts[i + 1].from : long;
    final at = a.to == null ? a.at : Offset.lerp(a.at, a.to, ez(t, a.from, end))!;
    final u = (a.start + (t - a.from) * a.pace / loopOf(a.mood));
    person(c, kid ? childLook : coachLook, a.mood, a.mood == CoachMood.pray ? u.clamp(0.0, 0.999) : (u < 0 ? 0 : u), at, kid ? 0.8 : 1.0, sits: a.sits, slope: a.slope);
  }

  void room(Canvas plain, double t, [double? people]) {
    final hand = (t * 5).floor() % 3, night = nightAt(t);
    _put(plain, _still('day', (c) => paintBack(c, 0)));
    if (night > 0) _put(plain, _still('night', (c) => paintBack(c, 1)), night);
    teddy(plain);
    ropes(plain);
    for (var i = 0; i < 5; i++) {
      final on = switch (i) { < 2 => 1.0, 2 => ez(t, 25.6, 26.4), 3 || 4 => ez(t, 45.2 + i * 0.1, 46.2), _ => 0.0 };
      lantern(plain, lampAt(i), on, t + i, hand);
    }
    bowl(plain, t, t < 8.6 ? 0 : ez(t, 9.4, 10.9, Curves.easeInOut) % 1, ez(t, 10.9, 11.6, Curves.easeOutBack), hand);
    final hiding = t > 38.9 && t < 42.8;
    if (hiding) _who(plain, coachActs, false, t);
    _put(plain, _still('tent', (c) => paintTent(c, 0.5)));
    final roll = ez(t, 15.9, 17.1) * (1 - ez(t, 28.0, 29.2));
    void who(List<Act> a, bool kid) => _who(plain, a, kid, people ?? t);
    prayerRug(plain, 7.65, roll, const Color(0xFF6F93B0), hand, long: 2.9, wide: 1.25);
    prayerRug(plain, 9.45, roll, const Color(0xFF4F8472), hand, long: 3.3, wide: 1.4);
    _put(plain, _still('front', paintFront));
    _put(plain, _still('table', paintTable));
    for (final (what, x, y, due) in _toys) {
      final from = roomAt(x, y), u = ez(t, due, due + 0.75, Curves.easeInOut);
      final at = Offset.lerp(from, chestAt, u)! + Offset(0, -46 * math.sin(u * math.pi));
      if (u < 1) toy(plain, what, at, u * 5, hand, 1 - 0.35 * u);
    }
    if (t > 32.8) {
      // seen over the edge of the box
      for (final (i, (what, _, _, due)) in _toys.take(3).indexed) {
        if (t > due + 0.75) toy(plain, what, chestAt + Offset(-11.0 + i * 11, -1), i * 0.5, hand, 0.62);
      }
    }
    if (t >= 16.2 && t < 29.8) {
      who(kidActs, true);
      who(coachActs, false);
    } else {
      if (!hiding) who(coachActs, false);
      who(kidActs, true);
    }
  }

  void stars(Canvas plain, double t) {
    final night = nightAt(t);
    for (var i = 0; i < 7 + newStars.length; i++) {
      final born = i < 7 ? -9.0 : newStars[i - 7], u = ez(t, born, born + 1.3, Curves.easeInOutCubic);
      if (t < born) continue;
      final from = i < 7 ? starSpots[i] : starFrom(i - 7);
      final at = Offset.lerp(from, starSpots[i], u)! + Offset(math.sin(u * math.pi) * 26, 0);
      final big = i < 7 ? 1.0 : (1 + 1.5 * math.sin(u * math.pi)) * ez(t, born, born + 0.25);
      star(plain, at, big, starColours[i % 4], night * (0.8 + 0.2 * math.sin(t * 1.8 + i * 1.7)), (i * 0.7) % 0.6 - 0.3 + u * (i < 7 ? 0 : math.pi * 2));
    }
  }

  (double, double, double) eye(double t) {
    // the eye leans towards what is happening
    final eyes = views;
    var x = eyes.last.$2, y = eyes.last.$3, z = eyes.last.$4;
    for (var i = 0; i + 1 < eyes.length; i++) {
      if (t < eyes[i + 1].$1) {
        final u = ez(t, eyes[i].$1, eyes[i + 1].$1, Curves.easeInOutCubic);
        x = ui.lerpDouble(eyes[i].$2, eyes[i + 1].$2, u)!;
        y = ui.lerpDouble(eyes[i].$3, eyes[i + 1].$3, u)!;
        z = ui.lerpDouble(eyes[i].$4, eyes[i + 1].$4, u)!;
        break;
      }
    }
    return (x, y, z);
  }

  /// Held up in front of the room.
  void over(Canvas plain, double t) {}

  void inside(Canvas plain, double t) {
    final night = nightAt(t);
    final (x, y, z) = eye(t);
    plain
      ..save()
      ..translate(195, 410)
      ..scale(z)
      ..translate(-x, -y);
    // the prayer takes its time, so the film leaves the rest of it out
    final skip = ez(t, prayerCut.$1, prayerCut.$2);
    room(plain, t, t < prayerCut.$2 ? math.min(t, prayerCut.$2 - 0.01) : null);
    if (skip > 0 && t < prayerCut.$2) {
      plain.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: skip));
      room(plain, t, prayerCut.$2);
      plain.restore();
    }
    if (night > 0) {
      plain.drawRect(
          layerBox.inflate(80),
          Paint()
            ..blendMode = BlendMode.multiply
            ..color = Color.lerp(Colors.white, const Color(0xFF8490D2), night)!);
      glow(plain, tentDoor + const Offset(4, -8), 62, const Color(0xFFFFC765), 1.5 * night);
      glow(plain, roomAt(6.0, 6.6) + const Offset(0, -24), 78, const Color(0xFFFFD78A), 1.0 * night);
      if (t > 48 && this is DayFilm) glow(plain, roomAt(1.5, 9.8, 3), 80, const Color(0xFFFFD78A), 1.1 * night);
      for (var i = 0; i < 5; i++) {
        glow(plain, lampAt(i) + const Offset(0, 14), 20, const Color(0xFFFFD778), 1.3 * night);
      }
    }
    stars(plain, t);
    for (final (due, at) in touches) {
      // what the coach means glows softly first, then a finger comes
      final hint = ez(t, due - 1.6, due - 0.9) * (1 - ez(t, due, due + 0.4));
      if (hint > 0) glow(plain, at, 34 + 3 * math.sin(t * 5), const Color(0xFFFFF2A6), 1.5 * hint);
      final u = (t - due + 0.15) / 0.7;
      if (u > 0 && u < 1) {
        plain
          ..drawCircle(at, 7 + 16 * u, strokeP(Colors.white.withValues(alpha: 1 - u), 3))
          ..drawCircle(at, 8, Paint()..color = Colors.white.withValues(alpha: 0.75 * (1 - u)));
      }
    }
    plain.restore();
    over(plain, t);
    _note(plain, t);
  }

  TextPainter _text(String s, double size, Color col, double width, {double high = 1.5}) => TextPainter(
        text: TextSpan(text: s, style: TextStyle(fontFamily: 'Marhey', fontWeight: FontWeight.w700, fontSize: size, color: col, height: high)),
        textDirection: TextDirection.rtl,
        textAlign: TextAlign.center,
      )..layout(minWidth: width, maxWidth: width);

  /// What the coach says, on a torn piece of the notebook; its ear reads it out.
  void _note(Canvas plain, double t) {
    final i = said.lastIndexWhere((l) => t >= l.$1);
    if (i < 0) return;
    final u = ez(t, said[i].$1, said[i].$1 + 0.45, Curves.easeOutBack), top = 716 + (1 - u) * 26;
    final p = Path()..moveTo(-4, top + 6);
    for (var x = 0.0; x <= 400; x += 10) {
      p.lineTo(x, top + 4 * math.sin(x * 0.045) + 1.8 * math.sin(x * 0.9));
    }
    p
      ..lineTo(400, 860)
      ..lineTo(-4, 860)
      ..close();
    plain.drawPath(p.shift(const Offset(0, -4)), Paint()
      ..color = const Color(0x44352A40)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7));
    plain
      ..drawPath(p, fillP(const Color(0xFFFFF8E6)))
      ..drawPath(p, strokeP(const Color(0xFFD9BE94), 1.3));
    final shown = ez(t, said[i].$1 + 0.1, said[i].$1 + 0.5);
    final words = _text(said[i].$2, 23, const Color(0xFF2C7360).withValues(alpha: shown), 290);
    words.paint(plain, Offset(66, top + (844 - top - words.height) / 2 - 2));
    // a drawn ear for listening again
    final c = crayon(plain, (t * 5).floor() % 3), at = Offset(40, top + 60);
    c
      ..drawCircle(at, 20, fillP(const Color(0xFFF6D58C)))
      ..drawPath(Path()..addPolygon([at + const Offset(-10, -4), at + const Offset(-4, -4), at + const Offset(3, -10), at + const Offset(3, 10), at + const Offset(-4, 4), at + const Offset(-10, 4)], true), fillP(const Color(0xFF2C7360)))
      ..drawArc(Rect.fromCircle(center: at + const Offset(3, 0), radius: 6), -0.9, 1.8, false, strokeP(const Color(0xFF2C7360), 1.8))
      ..drawArc(Rect.fromCircle(center: at + const Offset(3, 0), radius: 10.5), -0.9, 1.8, false, strokeP(const Color(0xFF2C7360), 1.8));
  }

  void frame(Canvas canvas, double t) {
    canvas.drawRect(Offset.zero & frameSize, Paint()..color = const Color(0xFFE6EEEE));
    final i = heads.lastIndexWhere((l) => t >= l.$1), u = ez(t, heads[i].$1, heads[i].$1 + 0.5);
    _text(heads[i].$2, 34, const Color(0xFF26324E).withValues(alpha: u), 700, high: 1.3).paint(canvas, const Offset(10, 36));
    canvas
      ..save()
      ..translate((frameSize.width - phone.width * _k) / 2, 112)
      ..scale(_k)
      ..clipRRect(RRect.fromRectAndRadius(Offset.zero & phone, const Radius.circular(30)));
    inside(canvas, t);
    canvas
      ..drawRRect(RRect.fromRectAndRadius(Offset.zero & phone, const Radius.circular(30)), strokeP(const Color(0xFF9FB4B2), 1.5))
      ..restore();
  }
}

// ------------------------------------------------- the whole of a child's day

final _bk = roomAt(6.9, 3.7), _bc = roomAt(4.9, 4.4); // by the bed: him to its foot
final _wk = roomAt(3.4, 10.6), _wc = roomAt(3.0, 8.3); // at the basin
final _sc = roomAt(7.6, 4.0), _sk = roomAt(9.6, 4.4); // at the timetable
final _dk = roomAt(10.2, 2.6), _dc = roomAt(12.4, 2.2); // at the table
final _gc = roomAt(5.5, 7.4), _gk = roomAt(7.9, 6.0); // on the rug

final _coachDay = [
  Act(0, CoachMood.wave, _bc, pace: 1.3),
  Act(3.6, CoachMood.clap, _bc, pace: 1.4),
  Act(7.0, CoachMood.walk, _bc, to: _wc),
  Act(8.6, CoachMood.brush, _wc),
  Act(14.4, CoachMood.happy, _wc, pace: 1.3),
  Act(17.4, CoachMood.walk, _wc, to: _sc),
  Act(19.4, CoachMood.point, _sc, pace: 1.1),
  Act(24.6, CoachMood.thumb, _sc, pace: 1.3),
  Act(27.0, CoachMood.walk, _sc, to: _dc),
  Act(28.4, CoachMood.read, _dc, sits: true),
  Act(33.0, CoachMood.clap, _dc, pace: 1.4, sits: true),
  Act(35.0, CoachMood.walk, _dc, to: _gc),
  Act(36.6, CoachMood.run, _gc),
  Act(41.6, CoachMood.strong, _gc, pace: 1.4),
  Act(43.6, CoachMood.walk, _gc, to: _wc),
  Act(45.2, CoachMood.clap, _wc, pace: 1.3),
  Act(49.4, CoachMood.brush, _wc, pace: 1.3),
  Act(54.2, CoachMood.walk, _wc, to: _tc),
  Act(55.8, CoachMood.read, _tc, sits: true),
];
final _kidDay = [
  Act(0, CoachMood.stretch, _bk, pace: 1.6),
  Act(3.4, CoachMood.hug, _bk, pace: 1.5),
  Act(5.8, CoachMood.jump, _bk, pace: 1.6),
  Act(7.0, CoachMood.walk, _bk, to: _wk),
  Act(8.6, CoachMood.brush, _wk, start: 0.04),
  Act(14.4, CoachMood.cheer, _wk, pace: 1.4),
  Act(17.4, CoachMood.walk, _wk, to: _sk),
  Act(19.4, CoachMood.listen, _sk, pace: 1.2),
  Act(24.6, CoachMood.jump, _sk, pace: 1.6),
  Act(27.0, CoachMood.walk, _sk, to: _dk),
  Act(28.4, CoachMood.write, _dk, sits: true),
  Act(33.0, CoachMood.cheer, _dk, pace: 1.5, sits: true),
  Act(35.0, CoachMood.walk, _dk, to: _gk),
  Act(36.6, CoachMood.run, _gk, start: 0.05),
  Act(41.6, CoachMood.strong, _gk, pace: 1.4),
  Act(43.6, CoachMood.walk, _gk, to: _wk),
  Act(45.2, CoachMood.laugh, _wk, pace: 1.2),
  Act(49.4, CoachMood.brush, _wk, start: 0.04, pace: 1.3),
  Act(54.2, CoachMood.walk, _wk, to: _tk),
  Act(55.8, CoachMood.listen, _tk, sits: true, pace: 0.8),
];

class DayFilm extends Film {
  @override
  double get long => 61.2;
  @override
  (double, double) get prayerCut => (-2, -1);
  @override
  double nightAt(double t) => ez(t, 48.6, 50.4);
  @override
  List<double> get newStars => const [15.0, 25.0, 33.4, 53.4];
  @override
  Offset starFrom(int i) => switch (i) { 0 => const Offset(70, 200), 1 => const Offset(280, 220), 2 => const Offset(320, 215), _ => const Offset(70, 200) };
  @override
  List<(double, String)> get heads => const [(0, 'يصحى ويرتّب سريره'), (7.0, 'سنانه ووشّه، والمرشد معاه'), (17.4, 'حصصه ومذاكرته وتمرينه في جدول'), (27.0, 'يذاكر، والمرشد قاعد جنبه'), (35.0, 'يسخّن قبل تمرينه'), (43.6, 'يرجع من التمرين وينضّف نفسه'), (49.0, 'سنانه قبل النوم'), (54.4, 'آخر اليوم، نجومه بتنوّر')];
  @override
  List<(double, String)> get said => const [
        (0.3, 'صباح الخير يا يوسف!\nنفرد البطانية سوا؟'),
        (5.6, 'سرير ملوك!\nيلا على الحوض.'),
        (8.4, 'فوق وتحت وجوّه...\nأنا كمان بغسل معاك.'),
        (14.4, 'بتلمع!\nدلوقتي وشّك وإيديك.'),
        (18.6, 'النهارده الأحد، عندك رسم.\nالألوان في الشنطة؟'),
        (24.6, 'كله جوّه الشنطة.\nمدرسة جميلة يا بطل!'),
        (28.2, 'نخلّص الحساب سوا،\nوبعده تمرين الكورة.'),
        (33.0, 'خلّصت!\nدماغك شغّالة حلو.'),
        (36.2, 'تمرينك الساعة خمسة.\nنسخّن: واحد، اتنين!'),
        (41.4, 'كده جاهز للملعب.'),
        (44.8, 'هدوم التمرين في السبت.\nوبعدها دُش سريع!'),
        (49.2, 'سنانك قبل النوم،\nوأنا جنبك.'),
        (55.6, 'سنانك بتلمع يا يوسف.\nنقرا شوية وننام؟'),
      ];
  @override
  List<(double, Offset)> get touches => [(3.2, roomAt(5.2, 1.6, 1.8)), (8.0, brushesAt), (22.0, tableAt + const Offset(14, -16)), (30.0, tableAt + const Offset(-2, -15)), (34.6, sportCell), (46.6, basketAt)];
  @override
  List<(double, double, double, double)> get views => const [
        (0, 206, 214, 2.2), (6.4, 206, 214, 2.05), (8.8, 62, 210, 2.2), (17.0, 62, 210, 2.2), (19.0, 330, 150, 2.5), (19.9, 342, 128, 2.9), (21.2, 342, 128, 2.9), (22.1, 316, 190, 2.02), (27.0, 316, 190, 2.02), (29.0, 324, 202, 2.12), (35.0, 324, 202, 2.12), //
        (36.8, 184, 216, 2.05), (43.2, 184, 216, 2.05), (45.4, 56, 212, 2.2), (53.8, 56, 212, 2.2), (56.4, 182, 206, 2.0), (61.2, 184, 200, 2.06),
      ];

  @override
  void room(Canvas plain, double t, [double? people]) {
    final hand = (t * 5).floor() % 3, night = nightAt(t);
    _put(plain, _still('day', (c) => paintBack(c, 0)));
    if (night > 0) _put(plain, _still('night', (c) => paintBack(c, 1)), night);
    messyQuilt(plain, ez(t, 3.4, 5.6), hand);
    if (t > 5.0) teddy(plain);
    ropes(plain);
    for (var i = 0; i < 5; i++) {
      final on = i == 0 ? 1.0 : (i == 1 ? ez(t, 27, 28) : (i == 2 ? ez(t, 43, 44) : ez(t, 48.6, 49.6)));
      lantern(plain, lampAt(i), on, t + i, hand);
    }
    bowl(plain, t, 0, 1, hand);
    // today on the timetable
    final today = ez(t, 19.6, 20.4) * (1 - ez(t, 26.4, 27.4));
    if (today > 0) {
      plain
        ..drawPath(dayRow(0), Paint()
          ..blendMode = BlendMode.multiply
          ..color = Color.lerp(Colors.white, const Color(0xFFFFE07A), today)!)
        ..drawOval(Rect.fromCenter(center: drawingCell, width: 24, height: 20), strokeP(const Color(0xFFB8564B).withValues(alpha: today), 2));
    }
    for (final (cell, from, to) in [(studyCell, 26.8, 30.0), (sportCell, 34.4, 36.4)]) {
      final on = ez(t, from, from + 0.6) * (1 - ez(t, to - 0.5, to));
      if (on > 0) plain.drawOval(Rect.fromCenter(center: cell, width: 23, height: 20), strokeP(const Color(0xFFB8564B).withValues(alpha: on), 2));
    }
    final packed = ez(t, 22.8, 23.4);
    bag(plain, packed, math.sin(ez(t, 23.0, 23.8) * math.pi), hand);
    _put(plain, _still('tent', (c) => paintTent(c, 0.5)));
    _put(plain, _still('front', paintFront));
    // the tap runs while they wash
    final water = ez(t, 14.6, 15.0) * (1 - ez(t, 16.8, 17.2)) + ez(t, 47.2, 47.6) * (1 - ez(t, 48.8, 49.2));
    if (water > 0) {
      final from = roomAt(0.2, 10, 2.55) + const Offset(9, -5);
      plain.drawLine(from, from + Offset(math.sin(t * 20) * 0.5, 9), strokeP(const Color(0xFF6FB6D2).withValues(alpha: water.clamp(0, 1)), 3));
    }
    final sitting = t > 27.4 && t < 35.4;
    if (sitting) {
      _who(plain, _coachDay, false, t);
      _who(plain, _kidDay, true, t);
      _put(plain, _still('table', paintTable));
    } else {
      _put(plain, _still('table', paintTable));
      if (t > 35.4 && t < 43.6) {
        // the ball goes from one to the other
        final u = (t - 36.6) * 0.8, k = u % 2, w = k < 1 ? k : 2 - k;
        final a = _gc + const Offset(8, 8), b = _gk + const Offset(-6, 8);
        if (t > 36.6) toy(plain, Toy.ball, Offset.lerp(a, b, w)! + Offset(0, 14 - 12 * math.sin((u % 1) * math.pi)), u * 4, hand, 0.8);
      }
      _who(plain, _coachDay, false, t);
      _who(plain, _kidDay, true, t);
    }
    // colours into the bag
    if (t > 22.0 && t < 23.2) {
      final u = ez(t, 22.1, 23.1), at = Offset.lerp(tableAt + const Offset(14, -16), bagAt + const Offset(0, -16), u)! + Offset(0, -40 * math.sin(u * math.pi));
      for (final (i, col) in const [Color(0xFFB8564B), Color(0xFFE2AC48), Color(0xFF6E9A5E)].indexed) {
        crayon(plain, hand).drawLine(at + Offset(i * 4 - 4, 5), at + Offset(i * 4 - 2, -6), strokeP(col, 2.8));
      }
    }
    // foam for the teeth, more of it for the shower
    bubbles(plain, _wk + const Offset(2, -44), t, 0.9 * ez(t, 9.4, 10.2) * (1 - ez(t, 13.8, 14.6)), wide: 15, many: 8);
    bubbles(plain, _wk + const Offset(0, -24), t, ez(t, 14.8, 15.2) * (1 - ez(t, 16.6, 17.2)), wide: 26);
    bubbles(plain, _wk + const Offset(0, -20), t, ez(t, 47.4, 47.8) * (1 - ez(t, 48.8, 49.4)), wide: 26);
    bubbles(plain, _wk + const Offset(2, -44), t, 0.9 * ez(t, 50.0, 50.6) * (1 - ez(t, 53.0, 53.6)), wide: 15, many: 8);
    final u = ez(t, 46.6, 47.6);
    if (t > 45.4 && u < 1) shirt(plain, Offset.lerp(roomAt(4.6, 12.6), basketAt, u)! + Offset(0, -34 * math.sin(u * math.pi)), u * 5, 1 - 0.3 * u);
  }
}

// ------------------------------------------ the child's own things in the room

typedef Stroke = (Color, double, List<Offset>, bool); // colour, width, points, a smooth line

const _crayons = [Color(0xFFD9534A), Color(0xFFF0B02E), Color(0xFF5DA35A), Color(0xFF4E8FC4), Color(0xFF8E62A8), Color(0xFF7A5238)];
List<Offset> _ring(double x, double y, double r, [double turns = 1.1]) => [for (var i = 0; i <= 18; i++) Offset(x + math.cos(i / 18 * turns * 2 * math.pi) * r * (1 + 0.06 * math.sin(i * 2.0)), y + math.sin(i / 18 * turns * 2 * math.pi) * r)];
List<Offset> _hatch(double x0, double y0, double x1, double y1, double gap) => [for (var x = x0, i = 0; x <= x1; x += gap, i++) ...i.isEven ? [Offset(x, y0), Offset(x + gap * 0.6, y1)] : [Offset(x, y1), Offset(x + gap * 0.6, y0)]];

/// Him and the coach, hand in hand, in front of the tent.
final drawingOfUs = <Stroke>[
  (_crayons[1], 7, _ring(246, 50, 22), true),
  (_crayons[1], 9, _hatch(232, 38, 258, 62, 6), true),
  for (var i = 0; i < 6; i++) (_crayons[1], 6, [Offset(246 + math.cos(i * 0.9 + 1.2) * 32, 50 + math.sin(i * 0.9 + 1.2) * 32), Offset(246 + math.cos(i * 0.9 + 1.2) * 47, 50 + math.sin(i * 0.9 + 1.2) * 46)], false),
  (_crayons[2], 8, const [Offset(20, 238), Offset(62, 72), Offset(112, 240), Offset(18, 236)], false),
  (_crayons[2], 8, const [Offset(48, 130), Offset(82, 134)], false),
  (_crayons[2], 8, const [Offset(36, 180), Offset(97, 184)], false),
  (_crayons[0], 7, const [Offset(62, 72), Offset(63, 46), Offset(86, 56), Offset(64, 64)], false),
  (_crayons[5], 7, _ring(158, 112, 17), true), // the coach
  (_crayons[3], 11, const [Offset(140, 98), Offset(158, 88), Offset(177, 98), Offset(142, 102)], true),
  (_crayons[5], 8, const [Offset(158, 130), Offset(138, 214), Offset(180, 214), Offset(158, 131)], false),
  (_crayons[5], 7, const [Offset(154, 150), Offset(130, 170)], false),
  (_crayons[5], 7, _ring(222, 156, 14), true), // the child
  (_crayons[0], 8, const [Offset(222, 172), Offset(210, 216), Offset(236, 216), Offset(222, 173)], false),
  (_crayons[4], 7, const [Offset(164, 150), Offset(194, 186), Offset(220, 184)], true),
  (_crayons[0], 7, const [Offset(226, 184), Offset(246, 168)], false),
  (_crayons[2], 9, _hatch(14, 252, 284, 272, 9), true),
];

/// The one on paper at home: a boat on the sea.
final drawingOnPaper = <Stroke>[
  (_crayons[3], 9, _hatch(16, 222, 286, 262, 11), true),
  (_crayons[3], 8, [for (var i = 0; i <= 18; i++) Offset(14.0 + i * 15, 212 + (i.isEven ? -7 : 7))], true),
  (_crayons[5], 9, const [Offset(78, 168), Offset(222, 164), Offset(192, 206), Offset(106, 208), Offset(78, 168)], false),
  (_crayons[5], 9, _hatch(98, 176, 200, 200, 9), true),
  (_crayons[5], 8, const [Offset(150, 164), Offset(148, 52)], false),
  (_crayons[0], 8, const [Offset(154, 60), Offset(216, 144), Offset(154, 148), Offset(154, 60)], false),
  (_crayons[0], 9, _hatch(158, 104, 194, 142, 8), true),
  (_crayons[1], 8, const [Offset(140, 74), Offset(94, 144), Offset(140, 148), Offset(140, 74)], false),
  (_crayons[1], 7, _ring(50, 52, 20), true),
  (_crayons[4], 7, const [Offset(236, 60), Offset(248, 50), Offset(258, 60), Offset(270, 48), Offset(280, 58)], true),
];

/// A drawing on its sheet of 300 by 300, as far as [u].
void drawingSheet(Canvas plain, List<Stroke> strokes, double u, {bool peg = false}) {
  const sheet = Rect.fromLTWH(0, 0, 300, 290);
  plain
    ..drawRect(sheet.shift(const Offset(3, 5)), Paint()..color = const Color(0x33352A40))
    ..drawRect(sheet, fillP(const Color(0xFFFFFDF6)))
    ..drawRect(sheet, strokeP(const Color(0xFFC9B48C), 2.4));
  final many = strokes.length * u;
  for (final (i, (col, w, points, smooth)) in strokes.indexed) {
    final k = (many - i).clamp(0.0, 1.0);
    if (k <= 0) break;
    final p = Path()..moveTo(points[0].dx, points[0].dy);
    for (var n = 1; n < points.length; n++) {
      final m = (points[n - 1] + points[n]) / 2;
      smooth ? p.quadraticBezierTo(points[n - 1].dx, points[n - 1].dy, m.dx, m.dy) : p.lineTo(points[n].dx, points[n].dy);
    }
    for (final m in p.computeMetrics()) {
      final part = m.extractPath(0, m.length * k);
      plain
        ..drawPath(part, strokeP(col, w))
        ..drawPath(part.shift(Offset(w * 0.18, -w * 0.18)), strokeP(Colors.white.withValues(alpha: 0.28), w * 0.3));
    }
  }
  if (peg) plain.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(136, -16, 28, 44), const Radius.circular(6)), fillP(_crayons[1]));
}

/// Where the pen is after [u] of the drawing.
Offset penAt(List<Stroke> strokes, double u) {
  final many = (strokes.length * u).clamp(0.0, strokes.length - 0.001), pts = strokes[many.floor()].$3, k = (many % 1) * (pts.length - 1);
  return Offset.lerp(pts[k.floor()], pts[math.min(k.floor() + 1, pts.length - 1)], k % 1)!;
}

final _hungA = _onLeft(8.55, 10.55, 7.0, 1.95), _hungB = _onLeft(10.85, 12.75, 7.0, 1.85);

/// From the sheet to a place on the left wall: its corner and two sides.
List<double> _onLeft(double y0, double y1, double z0, double high) {
  final o = roomAt(0, y1, z0 + high), a = (roomAt(0, y0, z0 + high) - o) / 300, b = (roomAt(0, y1, z0) - o) / 290;
  return [a.dx, a.dy, b.dx, b.dy, o.dx, o.dy];
}

void _placed(Canvas c, List<double> m, void Function() draw) {
  c
    ..save()
    ..transform(Matrix4(m[0], m[1], 0, 0, m[2], m[3], 0, 0, 0, 0, 1, 0, m[4], m[5], 0, 1).storage);
  draw();
  c.restore();
}

final _mushafAt = roomAt(5.5, 3.5), _storiesAt = roomAt(7.4, 3.0);
final _wa = roomAt(2.6, 8.6), _wb = roomAt(3.4, 11.2);

final _coachArt = [
  Act(0, CoachMood.listen, _dc, sits: true),
  Act(12.2, CoachMood.walk, _dc, to: _wa),
  Act(14.2, CoachMood.clap, _wa, pace: 1.4),
  Act(17.0, CoachMood.listen, _wa),
  Act(22.4, CoachMood.proud, _wa, pace: 1.3),
  Act(25.0, CoachMood.walk, _wa, to: _tc),
  Act(26.8, CoachMood.read, _tc, sits: true),
  Act(33.0, CoachMood.happy, _tc, pace: 1.3, sits: true),
  Act(36.0, CoachMood.wave, _tc, pace: 1.3),
];
final _kidArt = [
  Act(0, CoachMood.write, _dk, sits: true),
  Act(12.2, CoachMood.walk, _dk, to: _wb),
  Act(14.2, CoachMood.jump, _wb, pace: 1.5),
  Act(17.0, CoachMood.phone, _wb, pace: 1.2),
  Act(22.4, CoachMood.cheer, _wb, pace: 1.4),
  Act(25.0, CoachMood.walk, _wb, to: _tk),
  Act(26.8, CoachMood.read, _tk, sits: true, start: 0.1),
  Act(33.0, CoachMood.cheer, _tk, pace: 1.4, sits: true),
  Act(36.0, CoachMood.jump, _tk, pace: 1.3),
];

class ArtFilm extends Film {
  @override
  double get long => 39;
  @override
  (double, double) get prayerCut => (-2, -1);
  @override
  double nightAt(double t) => 0;
  @override
  List<double> get newStars => const [];
  @override
  List<(double, String)> get heads => const [(0, 'يرسم بإيده جوّه التطبيق'), (12.2, 'ورسمته تتعلّق في غرفته'), (16.8, 'أو يصوّر رسمة من الورق'), (25.2, 'المصحف مفتوح على سورته'), (30.6, 'وكل قصة يخلّصها تفضل عنده'), (35.4, 'غرفة بتكبر معاه')];
  @override
  List<(double, String)> get said => const [
        (0.3, 'الورقة فاضية والألوان جاهزة.\nهترسملي إيه؟'),
        (8.6, 'استنى... ده أنا وإنت؟\nوالخيمة كمان!'),
        (13.8, 'في أحلى مكان على الحيطة.'),
        (17.0, 'عندك رسمة على ورق؟\nصوّرها وهاتها هنا.'),
        (22.4, 'مركب! الحيطة\nبقت معرضك يا فنان.'),
        (26.6, 'وردك النهارده سورة الإخلاص.\nالمصحف مستنيك عليها.'),
        (31.0, 'خلّصت قصة سيدنا يونس!\nحطّيتها جنب إخواتها.'),
        (35.6, 'شايف؟\nكل دي حاجاتك إنت.'),
      ];
  @override
  List<(double, Offset)> get touches => [(2.8, tableAt + const Offset(-2, -15))];
  @override
  List<(double, double, double, double)> get views => const [
        (0, 318, 214, 2.3), (12.0, 318, 214, 2.3), (14.0, 32, 176, 2.1), (24.8, 32, 176, 2.1), (27.2, 206, 212, 2.7), (34.4, 206, 212, 2.7), (36.6, 94, 198, 1.58), (39, 94, 198, 1.56), //
      ];

  @override
  void room(Canvas plain, double t, [double? people]) {
    final hand = (t * 5).floor() % 3;
    _put(plain, _still('day', (c) => paintBack(c, 0)));
    teddy(plain);
    ropes(plain);
    for (var i = 0; i < 5; i++) {
      lantern(plain, lampAt(i), i < 3 ? 1 : 0, t + i, hand);
    }
    bowl(plain, t, 0, 1, hand);
    if (t >= 13.9) _placed(plain, _hungA, () => drawingSheet(plain, drawingOfUs, 1, peg: true));
    if (t >= 22.3) _placed(plain, _hungB, () => drawingSheet(plain, drawingOnPaper, 1, peg: true));
    bag(plain, 1, 0, hand);
    _stories(plain, t, hand);
    _put(plain, _still('tent', (c) => paintTent(c, 0.5)));
    _mushaf(plain, t, hand);
    _put(plain, _still('front', paintFront));
    if (t < 12.8) {
      _who(plain, _coachArt, false, t);
      _who(plain, _kidArt, true, t);
      _put(plain, _still('table', paintTable));
    } else {
      _put(plain, _still('table', paintTable));
      _who(plain, _coachArt, false, t);
      _who(plain, _kidArt, true, t);
    }
  }

  void _label(Canvas plain, String s, Offset at, double size, Color col, [double tilt = 0]) {
    final w = TextPainter(text: TextSpan(text: s, style: TextStyle(fontFamily: 'Marhey', fontWeight: FontWeight.w700, fontSize: size, color: col, height: 1.2)), textDirection: TextDirection.rtl)..layout();
    plain
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(tilt);
    w.paint(plain, Offset(-w.width / 2, -w.height / 2));
    plain.restore();
  }

  /// The mushaf on its stand, with the name of today's surah over it.
  void _mushaf(Canvas plain, double t, int hand) {
    final c = crayon(plain, hand), at = _mushafAt - const Offset(0, 20), on = ez(t, 27.4, 28.2);
    if (on > 0) glow(plain, at + const Offset(0, -18), 34 + math.sin(t * 2) * 2, const Color(0xFFFFE48A), 1.3 * on);
    c
      ..drawLine(at + const Offset(-13, 22), at + const Offset(9, -13), strokeP(const Color(0xFF8A5B38), 4))
      ..drawLine(at + const Offset(13, 22), at + const Offset(-9, -13), strokeP(const Color(0xFFB9824F), 4));
    for (final s in const [-1.0, 1.0]) {
      final page = Path()
        ..moveTo(at.dx, at.dy - 11)
        ..quadraticBezierTo(at.dx + s * 9, at.dy - 18, at.dx + s * 19, at.dy - 15)
        ..lineTo(at.dx + s * 19, at.dy - 27)
        ..quadraticBezierTo(at.dx + s * 9, at.dy - 30, at.dx, at.dy - 23)
        ..close();
      c
        ..drawPath(page.shift(const Offset(0, 2)), fillP(const Color(0xFF4F8472)))
        ..drawPath(page, fillP(const Color(0xFFFFFDF6)));
      for (var i = 0; i < 3; i++) {
        c.drawLine(at + Offset(s * 4, -20.0 + i * 3), at + Offset(s * 16, -23.0 + i * 3), strokeP(const Color(0xFFC7B892), 0.9));
      }
    }
    final u = ez(t, 27.4, 28.2, Curves.easeOutBack);
    if (u <= 0) return;
    final o = at + Offset(0, -42 + math.sin(t * 1.6));
    plain
      ..save()
      ..translate(o.dx, o.dy)
      ..scale(u);
    c.drawPath(Path()..addPolygon(const [Offset(-32, -8), Offset(32, -8), Offset(27, 0), Offset(32, 8), Offset(-32, 8), Offset(-27, 0)], true), fillP(const Color(0xFF4F8472)));
    _label(plain, 'سورة الإخلاص', Offset.zero, 8, const Color(0xFFFFF6E3));
    plain.restore();
  }

  /// The stories read so far, in a pile that only grows.
  void _stories(Canvas plain, double t, int hand) {
    const books = [('قصة نوح', Color(0xFF6F93B0)), ('قصة صالح', Color(0xFFC9704F)), ('قصة يوسف', Color(0xFF6E9A5E)), ('قصة يونس', Color(0xFF8C6A9C))];
    for (final (i, (name, col)) in books.indexed) {
      final u = i < 3 ? 1.0 : ez(t, 31.0, 32.0, Curves.bounceOut);
      if (i == 3 && t < 31.0) continue;
      final at = _storiesAt + Offset(i.isEven ? -1 : 1.5, -5.5 - i * 10.4 - 70 * (1 - u));
      final r = Rect.fromCenter(center: at, width: 46.0 - i, height: 10);
      crayon(plain, hand)
        ..drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), fillP(col))
        ..drawLine(r.topRight + const Offset(-4, 1), r.bottomRight + const Offset(-4, -1), strokeP(const Color(0xFFFFF6E3), 1.4));
      _label(plain, name, at + const Offset(-2, 0), 6.8, const Color(0xFFFFFBF2));
    }
  }

  @override
  void over(Canvas plain, double t) {
    void veil(double a) => a <= 0 ? null : plain.drawRect(Offset.zero & phone, Paint()..color = const Color(0xFF3A2A3E).withValues(alpha: 0.42 * a));
    List<double> wall(List<double> m) {
      final (x, y, z) = eye(t);
      return [m[0] * z, m[1] * z, m[2] * z, m[3] * z, (m[4] - x) * z + 195, (m[5] - y) * z + 410];
    }

    List<double> mix(List<double> a, List<double> b, double u) => [for (var i = 0; i < 6; i++) a[i] + (b[i] - a[i]) * u];
    if (t > 3.0 && t < 13.9) {
      final up = ez(t, 3.0, 3.8, Curves.easeOutCubic), go = ez(t, 12.4, 13.9, Curves.easeInOutCubic);
      veil(up * (1 - ez(t, 12.2, 12.9)));
      final held = [1.14, 0.0, 0.0, 1.14, 24.0, 118 + 700 * (1 - up)], u = ez(t, 4.0, 11.2, Curves.linear);
      _placed(plain, mix(held, wall(_hungA), go), () {
        drawingSheet(plain, drawingOfUs, u, peg: go > 0.9);
        if (u > 0 && u < 1) {
          final at = penAt(drawingOfUs, u), col = drawingOfUs[(drawingOfUs.length * u).clamp(0, drawingOfUs.length - 1).floor()].$1;
          plain
            ..save()
            ..translate(at.dx, at.dy)
            ..rotate(0.6);
          crayon(plain)
            ..drawPath(Path()..addPolygon(const [Offset(0, 0), Offset(-9, -18), Offset(9, -18)], true), fillP(col))
            ..drawRect(const Rect.fromLTWH(-9, -84, 18, 66), fillP(col))
            ..drawRect(const Rect.fromLTWH(-9, -66, 18, 34), fillP(const Color(0xFFFFF6E3)));
          plain.restore();
        }
      });
      // the crayons, an eraser, and the peg that hangs it up
      final low = 516 + 300 * (1 - up * (1 - ez(t, 12.2, 12.7)));
      final used = u <= 0 || u >= 1 ? null : drawingOfUs[(drawingOfUs.length * u).floor()].$1;
      for (final (i, col) in _crayons.indexed) {
        final x = 34.0 + i * 43, y = low + (col == used ? -16 : 0);
        crayon(plain, 0)
          ..drawPath(Path()..addPolygon([Offset(x, y), Offset(x - 13, y + 26), Offset(x + 13, y + 26)], true), fillP(col))
          ..drawRect(Rect.fromLTWH(x - 13, y + 26, 26, 84), fillP(col))
          ..drawRect(Rect.fromLTWH(x - 13, y + 44, 26, 44), fillP(const Color(0xFFFFF6E3)));
      }
      crayon(plain, 0)
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(284, low + 44, 34, 50), const Radius.circular(8)), fillP(const Color(0xFFE58A9B)))
        ..drawRect(Rect.fromLTWH(284, low + 68, 34, 28), fillP(_crayons[3]));
      final ready = ez(t, 11.2, 11.6), peg = Offset(354, low + 66);
      if (ready > 0) glow(plain, peg, 42 + 3 * math.sin(t * 6), const Color(0xFFFFF2A6), 1.8 * ready);
      crayon(plain, 0)
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: peg, width: 26, height: 62), const Radius.circular(7)), fillP(_crayons[1]))
        ..drawLine(peg + const Offset(0, 6), peg + const Offset(0, 30), strokeP(const Color(0xFF8A5B38), 2.4))
        ..drawLine(peg + const Offset(-13, -6), peg + const Offset(13, -6), strokeP(const Color(0xFF8A5B38), 3.4));
      _finger(plain, peg, t, 12.0);
    }
    if (t > 17.6 && t < 22.3) {
      final up = ez(t, 17.6, 18.3, Curves.easeOutCubic), flat = ez(t, 19.7, 20.5), go = ez(t, 20.8, 22.3, Curves.easeInOutCubic), gone = 1 - ez(t, 20.0, 20.6);
      veil(up * (1 - ez(t, 20.8, 21.5)));
      final top = 760 * (1 - up);
      if (gone > 0) {
        // what the camera sees: the paper lying on the kitchen table
        plain.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: gone));
        final r = RRect.fromRectAndRadius(Rect.fromLTWH(18, 96 + top, 354, 496), const Radius.circular(22));
        plain
          ..drawRRect(r, fillP(const Color(0xFFC89664)))
          ..save()
          ..clipRRect(r);
        for (var i = 0; i < 9; i++) {
          crayon(plain).drawLine(Offset(10, 130 + top + i * 56), Offset(390, 118 + top + i * 56), strokeP(const Color(0x55704426), 2));
        }
        plain.restore();
        for (final (x, y, a, b) in const [(40.0, 118.0, 1.0, 1.0), (350.0, 118.0, -1.0, 1.0), (40.0, 508.0, 1.0, -1.0), (350.0, 508.0, -1.0, -1.0)]) {
          plain.drawPath(Path()..moveTo(x + 34 * a, y + top)..lineTo(x, y + top)..lineTo(x, y + top + 34 * b), strokeP(Colors.white, 5));
        }
        plain
          ..drawCircle(Offset(195, 552 + top), 25, fillP(Colors.white))
          ..drawCircle(Offset(195, 552 + top), 31, strokeP(Colors.white, 3.5));
        plain.restore();
      }
      final tilt = 0.13 + 0.015 * math.sin(t * 2), k = 0.92;
      final lying = [math.cos(tilt) * k, math.sin(tilt) * k, -math.sin(tilt) * k, math.cos(tilt) * k, 74.0, 158.0 + top], held = [1.04, 0.0, 0.0, 1.04, 39.0, 160.0];
      _placed(plain, mix(mix(lying, held, flat), wall(_hungB), go), () => drawingSheet(plain, drawingOnPaper, 1, peg: go > 0.9));
      _finger(plain, Offset(195, 552 + top), t, 19.2);
      final flash = ez(t, 19.25, 19.35) * (1 - ez(t, 19.4, 19.8));
      if (flash > 0) plain.drawRect(Offset.zero & phone, Paint()..color = Colors.white.withValues(alpha: 0.9 * flash));
    }
  }

  void _finger(Canvas plain, Offset at, double t, double due) {
    final u = (t - due + 0.15) / 0.7;
    if (u <= 0 || u >= 1) return;
    plain
      ..drawCircle(at, 16 + 34 * u, strokeP(Colors.white.withValues(alpha: 1 - u), 6))
      ..drawCircle(at, 17, Paint()..color = Colors.white.withValues(alpha: 0.75 * (1 - u)));
  }
}
