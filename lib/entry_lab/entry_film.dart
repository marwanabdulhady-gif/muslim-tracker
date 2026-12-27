// Prototype: the first opening of the app, as a way into the coach's room.
// Nothing here is part of the app; test/zz_entry_film_test.dart films it.
import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../data/cities.dart';
import '../logic/ambience.dart';
import '../logic/coach_look.dart';
import '../logic/day_light.dart';
import '../logic/dialect_profile.dart';
import '../logic/prayer_schedule.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/crayon_canvas.dart';
import '../widgets/illustrations/figures.dart' show FigureStyle;
import '../widgets/illustrations/room.dart';
import '../widgets/room/notebook.dart';
import '../widgets/room/page_marks.dart';
import '../widgets/room/room_beyond.dart';
import '../widgets/room/window_seat.dart';
import '../widgets/ui/crayon.dart';

const filmLong = 63.0;
const phone = Size(390, 844), frameSize = Size(720, 1280);
const _wood = Color(0xFFB9824F), _dark = Color(0xFF8A5B38), _gold = Color(0xFFE2AC48), _green = Color(0xFF4F8472);
const _red = Color(0xFFB8564B), _cream = Color(0xFFFFF6E3), _ink = Color(0xFF3B2A22), _coachInk = Color(0xFF2C7360), _pencil = Color(0xFF857866);

double ez(double t, double a, double b, [Curve c = Curves.easeInOut]) => c.transform(((t - a) / (b - a)).clamp(0.0, 1.0));
Path _poly(List<Offset> p) => Path()..addPolygon(p, true);
CrayonCanvas crayon(Canvas canvas, [int hand = 0]) => CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: _ink, hand: hand);

// ------------------------------------------------------------- the script

// when each part begins
const tRoom = 9.4, tCares = 18.2, tWindow = 28.0, tClothes = 36.4, tTea = 46.8, tEnd = 53.6;
const _knock = 1.7, _who = 4.9, _open = 5.6, _named = 16.2;
const _curtain = 31.4;
const _wear = [(39.0, 2), (40.7, 0), (42.2, 1)];

class Say {
  final double from;
  final String text, her;
  const Say(this.from, this.text, [String? her]) : her = her ?? text;
}

const _says = [
  Say(0, 'خبّط على الباب.', 'خبّطي على الباب.'),
  Say(2.5, 'مين على الباب؟'),
  Say(6.2, 'يا أهلًا وسهلًا!\nاتفضل، البيت بيتك.', 'يا أهلًا وسهلًا!\nاتفضلي، البيت بيتك.'),
  Say(10.2, 'دي كُرّاستك.\nأكتب عليها اسم مين؟'),
  Say(16.5, 'نوّرت المكان يا مروان!', 'نوّرتِ المكان يا سارة!'),
  Say(18.4, 'ودي غرفتنا. إيه يهمك فيها؟\nدوس عليه ينوّر.', 'ودي غرفتنا. إيه يهمك فيها؟\nدوسي عليه ينوّر.'),
  Say(24.9, 'جميل. نبدأ بدول،\nوالباقي مستنيك.'),
  Say(28.3, 'شباكك يفتح على أنهي مدينة؟'),
  Say(31.9, 'أهي جدة، وده وقت صلاتك فيها.'),
  Say(36.6, 'ألبس إيه؟ نقّيلي من ع الحبل.'),
  Say(42.6, 'وأكلّمك إزاي؟'),
  Say(44.0, 'كيف كان يومك؟'),
  Say(45.3, 'عامل إيه النهارده؟', 'عاملة إيه النهارده؟'),
  Say(47.0, 'نشرب شاي سوا كام مرة في اليوم؟\nكل كوباية رسالة صغيرة مني.'),
  Say(51.4, 'خمسة. الشاي عليّا!'),
];
const _heads = [
  (0.0, 'أول مرة تفتح كُرّاستي'), (2.5, 'إنت مين؟ تختار شبشبك'), (tRoom + 0.4, 'اسمك على غلاف كُرّاستك'), (tCares, 'اللي يهمك ينوّر في الغرفة'), //
  (tWindow, 'مدينتك ورا الشباك'), (tClothes, 'تلبّس المرشد من ع الحبل'), (42.6, 'وتختار لهجته'), (tTea, 'كام رسالة؟ كام كوباية شاي؟'), (tEnd, 'وتفتح على بيتك على طول'),
];

/// Words that can be tapped: which part they belong to, and when they are.
class Pick {
  final double from, to;
  final double? tap, off; // chosen from, until
  final String word;
  final bool quiet;
  final int row;
  const Pick(this.row, this.word, this.from, this.to, {this.tap, this.off, this.quiet = false});
}

const _picks = [
  Pick(0, 'ادخل على طول', 0.3, 2.3, quiet: true),
  Pick(0, 'ده اسمي', 14.2, 16.4, tap: 15.7), Pick(0, 'بعدين', 10.8, 16.4, quiet: true), //
  Pick(0, 'كده تمام', 20.0, 24.8, tap: 24.4), Pick(0, 'بعدين', 20.0, 24.8, quiet: true),
  Pick(0, 'مكاني دلوقتي', 28.8, tClothes), Pick(0, 'جدة', 28.8, tClothes, tap: 30.9), Pick(0, 'القاهرة', 28.8, tClothes), Pick(1, 'الرياض', 28.8, tClothes), Pick(1, 'مدينة تانية', 28.8, tClothes), Pick(1, 'بعدين', 28.8, 31.2, quiet: true), Pick(1, 'تمام', 32.4, tClothes, tap: 35.6), //
  Pick(0, 'اختيارات أكتر للشكل', 37.2, 42.6), Pick(0, 'زي ما إنت حلو', 37.2, 42.6, quiet: true), //
  Pick(0, 'مصرية', 42.9, tTea, tap: 45.0), Pick(0, 'حجازية', 42.9, tTea, tap: 43.7, off: 45.0), Pick(0, 'شامية', 42.9, tTea), Pick(0, 'خليجية', 42.9, tTea), Pick(1, 'لهجة تانية', 42.9, tTea), Pick(1, 'بعدين', 42.9, tTea, quiet: true), //
  Pick(0, 'قليل · 3', 47.7, tEnd), Pick(0, 'عادي · 5', 47.7, tEnd, tap: 49.4), Pick(0, 'كتير · 7', 47.7, tEnd), Pick(1, 'مش دلوقتي', 47.7, tEnd, quiet: true), Pick(1, 'افتح الكُرّاسة', 51.4, tEnd, tap: 53.0),
];

/// Where the paper's edge is.
double noteTop(double t) {
  var y = 676.0;
  y = ui.lerpDouble(y, 562, ez(t, tWindow - 0.4, tWindow + 0.5, Curves.easeInOutCubic))!;
  return ui.lerpDouble(y, 900, ez(t, tEnd, tEnd + 0.5))!;
}

int stepOf(double t) => t < _open ? 0 : t < 17.6 ? 1 : t < tWindow ? 2 : t < tClothes ? 3 : t < tTea ? 4 : 5;

final _spotRoom = roomAt(6.3, 6.3);
const _z = 1.2, _eyeAt = Offset(196, 340), _look = Offset(180, 176);
/// Closer to the coach while the notebook is given its name.
double _near(double t) => ez(t, tRoom + 0.1, tRoom + 1.2, Curves.easeInOutCubic) * (1 - ez(t, _named + 0.9, tCares - 0.1, Curves.easeInOutCubic));
double _zoom(double t) => ui.lerpDouble(_z, 2.7, _near(t))!;
Offset _lookNow(double t) => Offset.lerp(_look, _spotRoom + const Offset(0, -26), _near(t))!;
Offset _onScreen(Offset r, [double t = 0]) => _eyeAt + (r - _lookNow(t)) * _zoom(t);
const _doorBox = Rect.fromLTRB(84, 138, 306, 588);
const _doorMid = Offset(195, 372);

/// What can be lit in the room: a name, where it's written, its light, its time.
final _cares = [
  ('الصلاة والقرآن', const Offset(92, 246), const Offset(94, 170), 92.0, 20.8, const Color(0xFFA9CDB6)),
  ('الشغل والمذاكرة', const Offset(166, 92), const Offset(196, 128), 56.0, 23.6, const Color(0xFFCDB6DA)),
  ('الفلوس', const Offset(272, 118), const Offset(228, 150), 48.0, null, const Color(0xFFE8C39A)),
  ('الأهل', const Offset(318, 196), const Offset(314, 206), 66.0, 22.2, const Color(0xFFF0B8C4)),
  ('الرياضة والصحة', const Offset(178, 306), const Offset(180, 296), 62.0, null, const Color(0xFFB9D08B)),
];

final _day = DateTime(2026, 12, 27);
final _times = PrayerSchedule.of(cityById('jeddah'), _day);
final around = Ambience(light: DayLight.at(_times, DateTime(2026, 12, 27, 15, 50)), weather: Weather.spring);

// ------------------------------------------------------------ small things

class Act {
  final double from;
  final CoachMood mood;
  final double pace, start;
  const Act(this.from, this.mood, [this.pace = 1, this.start = 0]);
}

const _acts = [
  Act(0, CoachMood.wave, 1.3), Act(8.0, CoachMood.walk, 1), Act(9.6, CoachMood.write, 1), Act(16.3, CoachMood.hug, 1.4), Act(18.4, CoachMood.point, 1.1), //
  Act(21.0, CoachMood.dua, 1.2), Act(22.4, CoachMood.happy, 1.4), Act(23.8, CoachMood.thumb, 1.4), Act(25.2, CoachMood.clap, 1.3),
  Act(tWindow - 0.2, CoachMood.think, 1.2), Act(31.2, CoachMood.happy, 1.2), Act(34.4, CoachMood.calm, 1), Act(tClothes, CoachMood.shrug, 1.2), Act(39.1, CoachMood.proud, 1.4), Act(40.8, CoachMood.proud, 1.4, 0.1), Act(42.3, CoachMood.happy, 1.3), //
  Act(44.0, CoachMood.listen, 1.2), Act(45.3, CoachMood.listen, 1.2, 0.1), Act(tTea, CoachMood.tea, 1.15), Act(51.4, CoachMood.happy, 1.3), Act(tEnd + 1.5, CoachMood.wave, 1.2),
];
const _colours = IlloColors(ink: _ink, accent: _gold, paper: Color(0xFFFFFBF2), soft: Color(0x33E2AC48));

void coach(Canvas canvas, bool her, double t, Offset feet, double size, {bool? sits, double slope = 0}) {
  final a = _acts[_acts.lastIndexWhere((a) => t >= a.from)];
  final u = a.start + (t - a.from) * a.pace / (a.mood.loop.inMilliseconds / 1000);
  final w = _wear.lastIndexWhere((w) => t >= w.$1);
  canvas
    ..save()
    ..translate(feet.dx - size / 2, feet.dy - size * 0.95)
    ..scale(size / 100);
  // a small hop into other clothes
  for (final (at, _) in _wear) {
    final k = ez(t, at - 0.12, at + 0.45, Curves.linear);
    if (k > 0 && k < 1) {
      final s = math.sin(k * math.pi) * 0.07;
      canvas
        ..translate(50, 95)
        ..scale(1 - s, 1 + s)
        ..translate(-50, -95);
    }
  }
  coachPainter(her ? FigureStyle.woman : FigureStyle.man, mood: a.mood, sky: const Color(0x00000000), look: CoachLook(person: w < 0 ? 1 : _wear[w].$2), full: true, sits: sits, slope: slope)(canvas, const Size(100, 100), u % 1, 0, _colours);
  canvas.restore();
}

TextPainter words(String s, double size, Color col, {double width = 340, String font = 'Marhey', FontWeight weight = FontWeight.w700, double high = 1.35, TextAlign align = TextAlign.center, bool tight = false}) => TextPainter(
      text: TextSpan(text: s, style: TextStyle(fontFamily: font, fontFamilyFallback: const ['Marhey'], fontWeight: weight, fontSize: size, color: col, height: high)),
      textDirection: TextDirection.rtl,
      textAlign: align,
    )..layout(minWidth: tight ? 0 : width, maxWidth: width);

void finger(Canvas c, Offset at, double t, double due) {
  final u = (t - due + 0.18) / 0.75;
  if (u <= 0 || u >= 1) return;
  c
    ..drawCircle(at, 9 + 24 * u, strokeP(const Color(0xFFE2866B).withValues(alpha: 0.8 * (1 - u)), 3.2))
    ..drawCircle(at, 13, Paint()..color = const Color(0xFFE2866B).withValues(alpha: 0.42 * (1 - u)));
}

void sparks(Canvas c, Offset at, double t, double due, [double reach = 46]) {
  final u = (t - due) / 0.8;
  if (u <= 0 || u >= 1) return;
  for (var i = 0; i < 9; i++) {
    final d = Offset.fromDirection(i * math.pi * 2 / 9 + 0.3, reach * Curves.easeOut.transform(u));
    sparkle(c, at + d, 6 * (1 - u), _gold);
  }
}

// ------------------------------------------------------------------- film

class EntryFilm extends StatelessWidget {
  final double t;
  final bool her;
  const EntryFilm(this.t, {super.key, this.her = false});

  @override
  Widget build(BuildContext context) {
    final i = _heads.lastIndexWhere((h) => t >= h.$1), u = ez(t, _heads[i].$1, _heads[i].$1 + 0.45);
    return SizedBox.fromSize(
      size: frameSize,
      child: ColoredBox(
        color: const Color(0xFFE6EEEE),
        child: Stack(children: [
          Positioned(left: 10, right: 10, top: 34, child: Opacity(opacity: u, child: Text(_heads[i].$2, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Marhey', fontWeight: FontWeight.w700, fontSize: 36, height: 1.3, color: Color(0xFF26324E))))),
          Positioned(
            left: (720 - 390 * 1.36) / 2,
            top: 112,
            width: 390 * 1.36,
            height: 844 * 1.36,
            child: FittedBox(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(30),
                child: SizedBox.fromSize(size: phone, child: PhoneFilm(t, her: her)),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}

class PhoneFilm extends StatelessWidget {
  final double t;
  final bool her;
  const PhoneFilm(this.t, {super.key, this.her = false});

  @override
  Widget build(BuildContext context) {
    final atWindow = ez(t, tWindow - 0.5, tWindow + 0.5, Curves.easeInOutCubic), home = ez(t, tEnd + 1.6, tEnd + 2.6);
    final cover = ez(t, tEnd + 0.1, tEnd + 1.1, Curves.easeOutCubic), turned = ez(t, tEnd + 2.3, tEnd + 3.7, Curves.easeInOutCubic);
    final zoom = t > tEnd + 1.2 ? 1.0 : 1.25, seen = t > tEnd + 1.2 ? 378.0 : 500.0;
    return Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
      if (atWindow < 1) Transform.translate(offset: Offset(436 * atWindow, 0), child: CustomPaint(painter: _InsidePainter(t, her))),
      if (atWindow > 0)
        Positioned(
          left: -436 * (1 - atWindow),
          top: 0,
          width: 390,
          height: 844,
          child: ClipRect(
            child: Stack(children: [
              Positioned(
                left: -80 * (zoom - 1),
                top: 0,
                width: 390 * zoom,
                height: 844,
                child: WindowSeat(around: around, seen: seen, coach: CustomPaint(size: const Size(285, 285), painter: _SeatPainter(t, her))),
              ),
            ]),
          ),
        ),
      if (atWindow > 0 && atWindow < 1) Positioned(left: 390 - 436 * (1 - atWindow) - 8, top: 0, width: 58, height: 844, child: const CustomPaint(painter: _FoldPainter())),
      if (t < tEnd + 0.6) CustomPaint(painter: _NotePainter(t, her)),
      if (t > tEnd + 1.2) Positioned(left: 0, right: 0, top: 372, bottom: 0, child: _Home(t, her, home)),
      if (cover > 0 && turned < 0.62)
        Transform(
          alignment: Alignment.centerRight,
          transform: Matrix4.identity()
            ..setEntry(3, 2, 0.0011)
            ..rotateY(-turned * math.pi * 0.66),
          child: Transform.translate(offset: Offset(0, 860 * (1 - cover)), child: CustomPaint(size: phone, painter: _CoverPainter(1, her, whole: true))),
        ),
    ]);
  }
}

/// The app's own home, as it is now, on its very first page.
class _Home extends StatelessWidget {
  final double t, on;
  final bool her;
  const _Home(this.t, this.her, this.on);

  @override
  Widget build(BuildContext context) {
    const tabs = [('يومي', 0xFFF3C766), ('الغرفة', 0xFFE6D3A8), ('صلاة', 0xFFA9CDB6), ('قرآن', 0xFFE7A79B), ('مهام', 0xFFCDB6DA), ('مية', 0xFFA8CBE0)];
    final now = t - tEnd;
    final line = her ? 'أول صفحة ليكِ يا سارة.\nابدئي من أي حتة، وأنا جنبك.' : 'أول صفحة ليك يا مروان.\nابدأ من أي حتة، وأنا جنبك.';
    final shown = (ez(now, 4.0, 6.0, Curves.linear) * line.length).round();
    return OpenNotebook(
      tabs: [for (final (n, c) in tabs) PageTab(n, n, Color(c))],
      open: 'يومي',
      onTab: (_) {},
      onUp: () {},
      onDown: () {},
      sunny: true,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const SizedBox(height: 4),
        const Align(alignment: AlignmentDirectional.centerStart, child: Text('الأحد، 27 ديسمبر', style: TextStyle(fontFamily: 'Aref Ruqaa', fontWeight: FontWeight.w700, fontSize: 21, color: Color(0xFF2A3350)))),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          for (final (i, n) in const ['الفجر', 'الظهر', 'العصر', 'المغرب', 'العشاء'].indexed)
            Column(children: [PageMark.lantern(0, due: i == 2), Text(n, style: TextStyle(fontFamily: 'Marhey', fontWeight: i == 2 ? FontWeight.w700 : FontWeight.w400, fontSize: 13, color: i == 2 ? const Color(0xFF2A3350) : _pencil))]),
        ]),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [for (var i = 0; i < 8; i++) PageMark.glass(0)]),
        const SizedBox(height: 16),
        Text(line.substring(0, shown), style: const TextStyle(fontFamily: 'Aref Ruqaa', fontSize: 25, height: 1.4, color: _coachInk)),
        const Spacer(),
        const Row(children: [Expanded(child: Text('اكتب أو احكيلي...', style: TextStyle(fontFamily: 'Aref Ruqaa', fontSize: 21, color: Color(0xAA857866))))]),
        const SizedBox(height: 26),
      ]),
    );
  }
}

/// The door and the room behind it: one picture, so going in is just closer.
class _InsidePainter extends CustomPainter {
  final double t;
  final bool her;
  const _InsidePainter(this.t, this.her);

  static final Map<String, ui.Image> _kept = {};
  static const _dots = 3.0;
  static void _still(Canvas c, String key, Rect box, void Function(Canvas) draw, [double dots = _dots]) {
    final i = _kept[key] ??= () {
      final r = ui.PictureRecorder(), k = Canvas(r);
      k
        ..scale(dots)
        ..translate(-box.left, -box.top);
      draw(k);
      return r.endRecording().toImageSync((box.width * dots).ceil(), (box.height * dots).ceil());
    }();
    c.drawImageRect(i, Rect.fromLTWH(0, 0, i.width.toDouble(), i.height.toDouble()), box, Paint()..filterQuality = FilterQuality.medium);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final into = ez(t, 8.0, tRoom, Curves.easeInOutCubic), s = 1 + 1.75 * into;
    final mid = Offset.lerp(_doorMid, _eyeAt, into)!;
    if (into < 1) {
      canvas
        ..save()
        ..translate(mid.dx, mid.dy)
        ..scale(s)
        ..translate(-_doorMid.dx, -_doorMid.dy);
      _still(canvas, 'hall', const Rect.fromLTWH(0, 0, 390, 844), _hall);
      final opened = ez(t, _open, _open + 1.3, Curves.easeInOutCubic);
      // the room, small and warm behind the door
      if (opened > 0) {
        canvas
          ..save()
          ..clipPath(_arch(_doorBox))
          ..save()
          ..translate(_doorMid.dx, _doorMid.dy)
          ..scale(1 / 2.75)
          ..translate(-_eyeAt.dx, -_eyeAt.dy);
        _room(canvas, 0);
        canvas.restore();
        glow(canvas, const Offset(195, 380), 190, const Color(0xFFFFDFA0), 0.9 * (1 - into));
        if (opened < 1) canvas.drawRect(_doorBox, Paint()..color = const Color(0xFF6A4A3A).withValues(alpha: 0.75 * (1 - opened)));
        // the coach leads the way in
        final u = ez(t, 8.0, tRoom, Curves.easeInOut);
        final to = _doorMid + (_onScreen(_spotRoom) - _eyeAt) / 2.75;
        coach(canvas, her, t, Offset.lerp(const Offset(172, 584), to, u)!, ui.lerpDouble(312, 112 * _z / 2.75, u)!);
        canvas.restore();
      }
      _leaf(canvas, opened);
      _slippers(canvas);
      _knocks(canvas);
      canvas.restore();
      return;
    }
    _room(canvas, ez(t, tCares - 0.5, tCares + 0.4) * (1 - ez(t, 24.8, 26.0)));
    coach(canvas, her, t, _onScreen(_spotRoom, t), 112 * _zoom(t), slope: 0.5);
    _names(canvas);
    _coverInHand(canvas);
  }

  // ------------------------------------------------------------ the door

  static Path _arch(Rect r) {
    final h = r.width / 2;
    return Path()
      ..moveTo(r.left, r.bottom)
      ..lineTo(r.left, r.top + h * 1.05)
      ..quadraticBezierTo(r.left + 6, r.top + h * 0.32, r.center.dx, r.top)
      ..quadraticBezierTo(r.right - 6, r.top + h * 0.32, r.right, r.top + h * 1.05)
      ..lineTo(r.right, r.bottom)
      ..close();
  }

  static void _hall(Canvas canvas) {
    final c = crayon(canvas);
    const sage = Color(0xFFBFD2B4);
    c.drawRect(const Rect.fromLTRB(-10, -10, 400, 604), fillP(sage));
    canvas.drawRect(const Rect.fromLTRB(-10, -10, 400, 604), Paint()..color = sage.withValues(alpha: 0.62));
    c
      ..drawRect(const Rect.fromLTRB(-10, 596, 400, 860), fillP(const Color(0xFFE6BD8C)))
      ..drawRect(const Rect.fromLTRB(-10, 582, 400, 598), fillP(_cream));
    canvas.drawRect(const Rect.fromLTRB(-10, 600, 400, 860), Paint()..color = const Color(0xFFE6BD8C).withValues(alpha: 0.5));
    for (var i = 0; i < 5; i++) {
      c.drawLine(Offset(-10, 622 + i * 27 + i * i * 2.5), Offset(400, 622 + i * 27 + i * i * 2.5), strokeP(const Color(0x66946038), 1.2));
    }
    // a band of tiles goes round the doorway
    c
      ..drawPath(_arch(Rect.fromLTRB(_doorBox.left - 34, _doorBox.top - 40, _doorBox.right + 34, 598)), fillP(const Color(0xFF2F8A8C)))
      ..drawPath(_arch(Rect.fromLTRB(_doorBox.left - 13, _doorBox.top - 13, _doorBox.right + 13, 598)), fillP(_gold));
    canvas.drawPath(_arch(_doorBox), Paint()..color = const Color(0xFF5B3A2C));
    for (final x in const [62.0, 328.0]) {
      for (var i = 0; i < 9; i++) {
        final o = Offset(x, 290.0 + i * 34);
        c.drawPath(_poly([o + const Offset(0, -10), o + const Offset(7, 0), o + const Offset(0, 10), o + const Offset(-7, 0)]), fillP(const [_gold, Color(0xFFE2486B), _cream][i % 3]));
      }
    }
    // a lamp, and a plant by the door
    glow(canvas, const Offset(28, 262), 46, const Color(0xFFFFD27A), 1.3);
    c
      ..drawLine(const Offset(-6, 218), const Offset(28, 226), strokeP(_dark, 4))
      ..drawLine(const Offset(28, 226), const Offset(28, 240), strokeP(_dark, 2))
      ..drawPath(_poly(const [Offset(20, 240), Offset(36, 240), Offset(44, 256), Offset(38, 286), Offset(18, 286), Offset(12, 256)]), fillP(_gold))
      ..drawPath(_poly(const [Offset(22, 250), Offset(34, 250), Offset(38, 258), Offset(34, 278), Offset(22, 278), Offset(18, 258)]), fillP(const Color(0xFFFFEE9E)));
    for (var i = -4; i <= 4; i++) {
      final tip = Offset(362 + i * 11.0, 486 + i * i * 5.0);
      c.drawPath(
          Path()
            ..moveTo(358, 556)
            ..quadraticBezierTo(356 + i * 9.0, 520, tip.dx, tip.dy)
            ..quadraticBezierTo(366 + i * 8.0, 530, 364, 556)
            ..close(),
          fillP(i.isEven ? const Color(0xFF2F8A6A) : const Color(0xFF7CC26B)));
    }
    c.drawPath(_poly(const [Offset(336, 552), Offset(388, 552), Offset(380, 612), Offset(344, 612)]), fillP(const Color(0xFF3C6FD1)));
    // the mat
    c.drawPath(_poly(const [Offset(92, 606), Offset(298, 606), Offset(318, 664), Offset(72, 664)]), fillP(_red));
    canvas.drawPath(_poly(const [Offset(101, 612), Offset(289, 612), Offset(304, 657), Offset(86, 657)]), strokeP(_cream, 2));
  }

  /// The door itself, swinging inwards on its right side.
  void _leaf(Canvas canvas, double opened) {
    canvas
      ..save()
      ..clipPath(_arch(_doorBox))
      ..translate(_doorBox.right, _doorMid.dy)
      ..transform((Matrix4.identity()
            ..setEntry(3, 2, -0.0016)
            ..rotateY(opened * 1.46))
          .storage)
      ..translate(-_doorBox.right, -_doorMid.dy);
    _still(canvas, 'leaf', _doorBox.inflate(2), (k) {
      final c = crayon(k), r = _doorBox;
      k.clipPath(_arch(r));
      c.drawPath(_arch(r), fillP(const Color(0xFF9A5F3A)));
      k.drawPath(_arch(r), Paint()..color = const Color(0xFF9A5F3A).withValues(alpha: 0.45));
      // coloured glass up in the arch
      const mid = Offset(195, 262);
      const panes = [Color(0xFFF2A81D), Color(0xFFE2486B), Color(0xFF2FA7A0), Color(0xFF3C6FD1)];
      for (var i = 0; i < 7; i++) {
        final a = math.pi + i * math.pi / 7, b = a + math.pi / 7;
        for (final (n, r0, r1) in const [(0, 24.0, 52.0), (1, 52.0, 80.0)]) {
          final p = _poly([for (final (an, d) in [(a, r0), (a, r1), ((a + b) / 2, r1 + 4), (b, r1), (b, r0)]) mid + Offset.fromDirection(an, d)]);
          k.drawPath(p, Paint()..color = panes[(i + n * 2) % 4]);
          c.drawPath(p, strokeP(const Color(0xFF5B2F3E), 2.6));
        }
      }
      c.drawPath(Path()..addArc(Rect.fromCircle(center: mid, radius: 24), math.pi, math.pi)..close(), fillP(panes[0]));
      // two carved panels, a star in each
      for (final top in const [292.0, 440.0]) {
        final box = Rect.fromLTRB(110, top, 280, top + 128);
        c
          ..drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(8)), fillP(const Color(0xFFB4764A)))
          ..drawRRect(RRect.fromRectAndRadius(box.deflate(8), const Radius.circular(5)), strokeP(const Color(0xFF6B3F28), 1.6));
        for (final (turn, col) in const [(0.0, Color(0xFFD9A15F)), (math.pi / 4, Color(0xFFD9A15F))]) {
          c.drawPath(_poly([for (var i = 0; i < 4; i++) box.center + Offset.fromDirection(turn + i * math.pi / 2, 42)]), fillP(col));
        }
        c.drawCircle(box.center, 13, fillP(const Color(0xFF8A4F2E)));
      }
      c.drawRect(Rect.fromLTRB(r.left, r.bottom - 14, r.right, r.bottom), fillP(const Color(0xFF6B3F28)));
    });
    // the knocker
    var lift = 0.0;
    for (final at in const [_knock, _knock + 0.32]) {
      lift += math.sin(ez(t, at - 0.22, at, Curves.easeInOut) * math.pi) * 0.9;
    }
    final c = crayon(canvas), at = const Offset(122, 372);
    if (t < _knock) glow(canvas, at + const Offset(0, 16), 32 + 4 * math.sin(t * 5), const Color(0xFFFFF0A0), 1.7);
    c.drawCircle(at, 8, fillP(_gold));
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.scale(1 + lift * 0.06, 1 - lift * 0.4);
    c.drawCircle(const Offset(0, 18), 15, strokeP(_gold, 6));
    canvas.restore();
    if (opened > 0) canvas.drawRect(_doorBox, Paint()..color = const Color(0xFF3A2430).withValues(alpha: 0.3 * opened));
    canvas.restore();
  }

  void _knocks(Canvas canvas) {
    finger(canvas, const Offset(122, 388), t, _knock);
    for (final (i, at) in const [_knock, _knock + 0.32].indexed) {
      final u = (t - at) / 0.9;
      if (u <= 0 || u >= 1) continue;
      final o = Offset(66.0 - i * 20, 352.0 - i * 40 - u * 18);
      final p = words('طق!', 25 - i * 2.0, const Color(0xFF7A2F3A).withValues(alpha: 1 - u * u), width: 70);
      p.paint(canvas, o - Offset(35, p.height / 2));
      for (var k = 0; k < 3; k++) {
        final d = Offset.fromDirection(-2.5 + k * 0.4, 1);
        canvas.drawLine(const Offset(110, 372) + d * (14 + 10 * u), const Offset(110, 372) + d * (24 + 14 * u), strokeP(_red.withValues(alpha: 1 - u), 2.6));
      }
    }
  }

  /// Three pairs by the door. Taking yours says who you are.
  void _slippers(Canvas canvas) {
    final come = ez(t, 2.6, 3.2), gone = ez(t, _who + 0.7, _who + 1.2);
    final pairs = [
      ('راجل', const Offset(292, 634), 1.0, const Color(0xFF8A5B38), const Color(0xFF5E3A24), !her),
      ('ست', const Offset(195, 634), 0.9, const Color(0xFFD9788C), const Color(0xFFA8485F), her),
      ('طفل', const Offset(102, 638), 0.66, const Color(0xFFF2B93B), const Color(0xFF3C6FD1), false),
    ];
    for (final (name, at, k, col, strap, mine) in pairs) {
      final up = mine ? math.sin(ez(t, _who, _who + 0.6, Curves.linear) * math.pi) * 14 : 0.0;
      canvas.save();
      canvas.translate(at.dx, at.dy - up);
      if (mine && t > _who) glow(canvas, Offset.zero, 44, const Color(0xFFFFF0A0), 1.5 * (1 - gone));
      canvas.scale(k);
      final c = crayon(canvas);
      for (final s in const [-1.0, 1.0]) {
        canvas.save();
        canvas.translate(s * 14, 0);
        canvas.rotate(s * 0.12);
        c.drawPath(
            Path()
              ..moveTo(-9, 20)
              ..quadraticBezierTo(-10, 6, -11, -8)
              ..quadraticBezierTo(-9, -25, 1, -25)
              ..quadraticBezierTo(12, -23, 11, -7)
              ..quadraticBezierTo(9, 6, 9, 20)
              ..quadraticBezierTo(0, 29, -9, 20)
              ..close(),
            fillP(Color.lerp(col, Colors.white, 0.35)!));
        c.drawPath(
            Path()
              ..moveTo(-12, 1)
              ..quadraticBezierTo(-11, -16, 0, -17)
              ..quadraticBezierTo(12, -16, 12, 1)
              ..quadraticBezierTo(0, -6, -12, 1)
              ..close(),
            fillP(name == 'طفل' ? strap : col));
        if (name == 'ست') {
          c.drawCircle(const Offset(0, -10), 4.4, fillP(_cream));
          canvas.drawCircle(const Offset(0, -10), 1.8, Paint()..color = _gold);
        }
        canvas.restore();
      }
      canvas.restore();
      if (come > 0 && gone < 1) {
        _name(canvas, name, at + const Offset(0, -50), mine && t > _who ? 1 : 0, come * (1 - gone), _gold);
      }
      if (mine) finger(canvas, at, t, _who);
    }
  }

  // ------------------------------------------------------------ the room

  void _name(Canvas canvas, String name, Offset at, double on, double seen, Color patch) {
    if (seen <= 0) return;
    final p = words(name, 17, const Color(0xFF2A3350).withValues(alpha: seen), width: 200, tight: true), box = Rect.fromCenter(center: at, width: p.width + 24, height: 34);
    canvas.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(14)), Paint()..color = const Color(0xFFFFF8E6).withValues(alpha: 0.9 * seen));
    if (on > 0) {
      canvas.save();
      canvas.translate(box.left, box.top);
      SwashPainter(patch.withValues(alpha: 0.85 * seen), seed: name.length, done: on).paint(canvas, box.size);
      canvas.restore();
    }
    p.paint(canvas, at - Offset(p.width / 2, p.height / 2));
  }

  void _room(Canvas canvas, double dim) {
    canvas
      ..save()
      ..translate(_eyeAt.dx, _eyeAt.dy)
      ..scale(_zoom(t))
      ..translate(-_lookNow(t).dx, -_lookNow(t).dy);
    final box = Rect.fromLTWH(-110, -190, 580, 700), wide = Rect.fromLTWH(-roomSize.width, -roomSize.height, roomSize.width * 3, roomSize.height * 3);
    canvas.drawRect(wide.inflate(300), Paint()..color = const Color(0xFFE3D9BF));
    _still(canvas, 'beyond', wide, (k) {
      k.translate(-roomSize.width, -roomSize.height);
      RoomBeyond(around.light.stars).paint(k, roomSize * RoomBeyond.rooms);
    }, 1.8);
    _still(canvas, 'room', box, (k) {
      RoomPainter(around: around, hour: 15, minute: 50).paint(k, roomSize);
      k
        ..save()
        ..translate(-roomSize.width, -roomSize.height);
      RoomBeyond(around.light.stars).paint(k, roomSize * RoomBeyond.rooms);
      k.restore();
      // coins kept in a jar on the end of the desk
      final c = crayon(k), at = roomAt(3.6, 1.35, 2.55);
      c
        ..drawRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at + const Offset(8, -7), width: 15, height: 17), const Radius.circular(4)), fillP(const Color(0xFFCFE6E8)))
        ..drawRect(Rect.fromCenter(center: at + const Offset(8, -4), width: 11, height: 9), fillP(_gold))
        ..drawLine(at + const Offset(2, -16), at + const Offset(14, -16), strokeP(_green, 3));
    });
    RoomLifePainter(around: around, lanterns: List.filled(5, ez(t, 20.8, 21.4) > 0.5 && t < 60), frame: (t * 10).floor()).paint(canvas, roomSize);
    if (dim > 0) {
      canvas.saveLayer(box, Paint()..blendMode = BlendMode.multiply);
      canvas.drawRect(box, Paint()..color = Color.lerp(Colors.white, const Color(0xFF9A98C2), dim)!);
      for (final (_, _, at, r, due, _) in _cares) {
        if (due == null) continue;
        final u = ez(t, due, due + 0.7, Curves.easeOutCubic);
        if (u <= 0) continue;
        canvas.drawCircle(at, r * u * 1.15, Paint()..shader = ui.Gradient.radial(at, r * u * 1.15, [const Color(0xFFFFF6DC), const Color(0xFFFFF6DC), const Color(0x00FFF6DC)], [0, 0.55, 1]));
      }
      // the coach is never in the dark
      final me = _spotRoom + const Offset(0, -40);
      canvas.drawCircle(me, 62, Paint()..shader = ui.Gradient.radial(me, 62, [const Color(0xEEFFFFFF), const Color(0x99FFFFFF), const Color(0x00FFFFFF)], [0, 0.55, 1]));
      canvas.restore();
      for (final (_, _, at, r, due, _) in _cares) {
        if (due != null) glow(canvas, at, r, const Color(0xFFFFD98A), 0.7 * ez(t, due, due + 0.6) * dim);
      }
    }
    canvas.restore();
  }

  void _names(Canvas canvas) {
    final seen = ez(t, tCares + 0.8, tCares + 1.4) * (1 - ez(t, 26.6, 27.2));
    for (final (name, tag, _, _, due, patch) in _cares) {
      final off = due == null ? 1 - 0.6 * ez(t, 24.8, 25.4) : 1.0;
      var at = _onScreen(tag);
      final half = words(name, 17, _ink, width: 200, tight: true).width / 2 + 16;
      at = Offset(at.dx.clamp(half, 390 - half), at.dy);
      _name(canvas, name, at, due == null ? 0 : ez(t, due, due + 0.5), seen * off, patch);
      if (due == null) continue;
      finger(canvas, at, t, due);
      sparks(canvas, at, t, due + 0.1);
    }
  }

  /// The notebook, handed over to be named.
  void _coverInHand(Canvas canvas) {
    final up = ez(t, tRoom + 0.5, tRoom + 1.3, Curves.easeOutBack), away = ez(t, _named + 1.0, _named + 1.7, Curves.easeInCubic);
    if (up <= 0 || away >= 1) return;
    final k = (0.12 + 0.6 * up) * (1 - away) + 0.1 * away, from = _onScreen(_spotRoom, t) + Offset(0, -52 * _zoom(t));
    final at = Offset.lerp(from, const Offset(195, 512), (up * (1 - away)).clamp(0.0, 1.1))!;
    canvas.drawRect(const Rect.fromLTWH(0, 0, 390, 844), Paint()..color = const Color(0xFF3A2A3E).withValues(alpha: 0.12 * up.clamp(0, 1) * (1 - away)));
    canvas
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(-0.035 + 0.3 * away)
      ..scale(k)
      ..translate(-195, -422);
    final outline = RRect.fromRectAndRadius(const Rect.fromLTWH(6, 214, 378, 416), const Radius.circular(22));
    canvas
      ..drawRRect(outline.shift(const Offset(4, 12)), Paint()
        ..color = const Color(0x77281A24)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16))
      ..clipRRect(outline);
    _CoverPainter(ez(t, 12.3, 14.2, Curves.linear), her).paint(canvas, phone);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_InsidePainter old) => old.t != t;
}

/// The cover the app already opens with, with the name being written on it.
class _CoverPainter extends CustomPainter {
  final double written;
  final bool her, whole;
  const _CoverPainter(this.written, this.her, {this.whole = false});

  @override
  void paint(Canvas c, Size s) {
    c.drawRect(Offset.zero & s, Paint()..shader = const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF2B4A7A), Color(0xFF1E3352)]).createShader(Offset.zero & s));
    final top = whole ? 18.0 : 230.0, low = whole ? s.height - 18 : 612.0;
    final stitch = strokeP(const Color(0x99FBF4E4), 1.6);
    for (var y = top; y < low; y += 13) {
      c.drawLine(Offset(20, y), Offset(20, y + 7), stitch);
    }
    for (var x = 20.0; x < s.width - 40; x += 13) {
      c
        ..drawLine(Offset(x, top), Offset(x + 7, top), stitch)
        ..drawLine(Offset(x, low), Offset(x + 7, low), stitch);
    }
    c
      ..drawRect(Rect.fromLTRB(s.width - 26, 0, s.width, s.height), Paint()..color = const Color(0x33000000))
      ..drawRect(Rect.fromLTRB(44, 0, 53, s.height), Paint()..color = const Color(0xFFB9813A));
    final label = Rect.fromCenter(center: Offset(200, whole ? 400 : 420), width: 262, height: 226);
    c
      ..drawRRect(RRect.fromRectAndRadius(label.shift(const Offset(0, 6)), const Radius.circular(10)), Paint()
        ..color = const Color(0x55000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7))
      ..drawRRect(RRect.fromRectAndRadius(label, const Radius.circular(10)), Paint()..color = const Color(0xFFFBF4E4));
    final title = words('كُرّاستي', 50, const Color(0xFF1E3352), width: 240, font: 'Aref Ruqaa');
    title.paint(c, Offset(label.center.dx - 120, label.top + 22));
    c.drawLine(Offset(label.center.dx - 62, label.top + 112), Offset(label.center.dx + 62, label.top + 112), strokeP(const Color(0xFFE06262), 2.4));
    final name = words(her ? 'سارة' : 'مروان', 47, const Color(0xFF7A4B2E), width: 220, font: 'Aref Ruqaa');
    final at = Offset(label.center.dx - 110, label.top + 130), line = Rect.fromLTWH(at.dx, at.dy, 220, name.height);
    for (var x = label.left + 30; x < label.right - 30; x += 9) {
      c.drawLine(Offset(x, label.bottom - 26), Offset(x + 4, label.bottom - 26), strokeP(const Color(0x887A6B54), 1.4));
    }
    final wide = name.computeLineMetrics().first.width, right = line.center.dx + wide / 2 + 6, tip = right - (wide + 12) * written;
    if (written > 0) {
      c
        ..save()
        ..clipRect(Rect.fromLTRB(written >= 1 ? 0 : tip, line.top - 10, 390, line.bottom + 20));
      name.paint(c, at);
      c.restore();
    }
    if (written > 0 && written < 1) {
      final y = line.center.dy + 14 + math.sin(written * 34) * 7;
      final k = crayon(c);
      c
        ..save()
        ..translate(tip, y)
        ..rotate(0.62);
      k
        ..drawPath(_poly(const [Offset(-8, -20), Offset(8, -20), Offset(8, -112), Offset(-8, -112)]), fillP(const Color(0xFF3E8A74)))
        ..drawPath(_poly(const [Offset(0, 0), Offset(8, -20), Offset(-8, -20)]), fillP(const Color(0xFFF0D2A4)))
        ..drawPath(_poly(const [Offset(-8, -112), Offset(8, -112), Offset(8, -120), Offset(-8, -120)]), fillP(_gold));
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_CoverPainter old) => old.written != written;
}

// ------------------------------------------------------------- the window

/// The coach on the window seat, with the curtains, the clothes line and the
/// tea around it. The seat puts it 28 to the left and 128 down.
class _SeatPainter extends CustomPainter {
  final double t;
  final bool her;
  const _SeatPainter(this.t, this.her);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(28, -128);
    final hand = (t * 5).floor() % 3, c = crayon(canvas, hand);
    // drawn, until there is a city to see
    final open = ez(t, _curtain, _curtain + 1.5, Curves.easeInOutCubic);
    if (open < 1) {
      for (final s in const [1.0, -1.0]) {
        final edge = s > 0 ? 30.0 : 404.0, reach = (s > 0 ? 190.0 : 190.0) * (1 - open) + 10;
        final p = Path()..moveTo(edge, 78);
        for (var i = 0; i <= 12; i++) {
          p.lineTo(edge + s * (reach + math.sin(i * 0.9 + t * 1.3) * 3 * (1 - open)), 78 + i * 24.0);
        }
        p
          ..lineTo(edge, 366)
          ..close();
        c.drawPath(p, fillP(const Color(0xFFF3BFCB)));
        for (var i = 1; i < 6; i++) {
          final x = edge + s * reach * i / 6;
          c.drawLine(Offset(x, 80), Offset(x + math.sin(i + t) * 2, 362), strokeP(const Color(0xFFD98AA0), 1.6));
        }
      }
    }
    _line(canvas, c);
    coach(canvas, her, t, const Offset(114.5, 398.7), 285, sits: true);
    _tray(canvas, c);
    canvas.restore();
  }

  static const _peg = [50.0, 109.0, 168.0, 227.0, 286.0];

  void _line(Canvas canvas, CrayonCanvas c) {
    final down = ez(t, tClothes, tClothes + 0.8, Curves.easeOutBack) * (1 - ez(t, 42.8, 43.4));
    if (down <= 0) return;
    final y = 32 - 190 * (1 - down);
    double sag(double x) => 16 * math.sin((x - 10) / 330 * math.pi);
    final rope = Path()..moveTo(-10, y);
    for (var x = 0.0; x <= 400; x += 10) {
      rope.lineTo(x, y + sag(x));
    }
    c.drawPath(rope, strokeP(_dark, 2.2));
    const men = [(Color(0xFFF7F8FA), Color(0xFFC94F55)), (Color(0xFFD8CBB8), Color(0xFFF8F6F1)), (Color(0xFFD9A862), Color(0xFF8E2136)), (Color(0xFF28607F), Color(0xFF4A4A50)), (Color(0xFFF7F8FA), Color(0xFFFAFAFA))];
    const women = [(Color(0xFF2F3035), Color(0xFF6C6B71)), (Color(0xFFA23E40), Color(0xFFF7E9D2)), (Color(0xFF1F7553), Color(0xFFF3EADC)), (Color(0xFFABBF98), Color(0xFFF9EBC6)), (Color(0xFFF3E2C5), Color(0xFF34509A))];
    final on = _wear.lastIndexWhere((w) => t >= w.$1), worn = on < 0 ? 1 : _wear[on].$2;
    for (var i = 0; i < 5; i++) {
      final (cloth, head) = (her ? women : men)[i];
      final at = Offset(_peg[i], y + sag(_peg[i]));
      canvas
        ..save()
        ..translate(at.dx, at.dy)
        ..rotate(math.sin(t * 1.4 + i * 1.1) * 0.05);
      if (i == worn) glow(canvas, const Offset(0, 50), 56, const Color(0xFFFFF0A0), 1.6);
      final robe = _poly(const [Offset(-9, 2), Offset(9, 2), Offset(27, 22), Offset(20, 33), Offset(14, 27), Offset(21, 108), Offset(-21, 108), Offset(-14, 27), Offset(-20, 33), Offset(-27, 22)]);
      canvas.drawPath(robe, Paint()..color = Color.lerp(cloth, Colors.white, 0.1)!);
      c
        ..drawPath(robe, fillP(cloth))
        ..drawPath(robe, strokeP(Color.lerp(cloth, _ink, 0.6)!, 1.4))
        ..drawLine(const Offset(0, 6), const Offset(0, 30), strokeP(Color.lerp(cloth, _ink, 0.45)!, 1.5));
      // what goes on the head, folded over the rope
      c
        ..drawPath(
            Path()
              ..moveTo(-12, -5)
              ..quadraticBezierTo(0, -13, 12, -5)
              ..lineTo(11, 11)
              ..quadraticBezierTo(0, 16, -11, 11)
              ..close(),
            fillP(head))
        ..drawPath(
            Path()
              ..moveTo(-12, -5)
              ..quadraticBezierTo(0, -13, 12, -5)
              ..lineTo(11, 11)
              ..quadraticBezierTo(0, 16, -11, 11)
              ..close(),
            strokeP(Color.lerp(head, _ink, 0.6)!, 1.3));
      for (final x in const [-16.0, 16.0]) {
        c.drawRect(Rect.fromCenter(center: Offset(x, 2), width: 4, height: 12), fillP(_wood));
      }
      canvas.restore();
      for (final (due, who) in _wear) {
        if (who == i) finger(canvas, at + const Offset(0, 46), t, due);
      }
    }
    for (final (due, _) in _wear) {
      sparks(canvas, const Offset(114, 270), t, due, 100);
    }
  }

  void _tray(Canvas canvas, CrayonCanvas c) {
    final come = ez(t, tTea, tTea + 0.8, Curves.easeOutBack);
    if (come <= 0) return;
    canvas
      ..save()
      ..translate(262, 372 + 130 * (1 - come));
    c
      ..drawOval(Rect.fromCenter(center: const Offset(0, 10), width: 128, height: 40), fillP(const Color(0xFFC98F3A)))
      ..drawOval(Rect.fromCenter(center: const Offset(0, 6), width: 124, height: 36), fillP(const Color(0xFFF2CE76)));
    final shown = [for (var i = 0; i < 5; i++) i < 3 ? 1.0 : ez(t, 49.5 + (i - 3) * 0.22, 49.9 + (i - 3) * 0.22, Curves.easeOutBack)];
    const at = [Offset(-26, -5), Offset(26, -5), Offset(0, 0), Offset(-46, 8), Offset(46, 8)];
    for (final i in const [0, 1, 2, 3, 4]) {
      final k = shown[i];
      if (k <= 0) continue;
      canvas
        ..save()
        ..translate(at[i].dx, at[i].dy + (i == 2 ? 10 : 0) - 26 * (1 - k))
        ..scale(k.clamp(0.0, 1.2));
      Path glass(double top) => Path()
        ..moveTo(-9 * (top / 26), -top)
        ..quadraticBezierTo(-5, -12, -7, 0)
        ..lineTo(7, 0)
        ..quadraticBezierTo(5, -12, 9 * (top / 26), -top)
        ..close();
      canvas.drawPath(glass(28), Paint()..color = const Color(0xCCFFFDF6));
      canvas.drawPath(glass(22), Paint()..color = const Color(0xFFB4502A));
      c
        ..drawPath(glass(28), strokeP(const Color(0xFF8A5B38), 1.5))
        ..drawLine(const Offset(-5, -20), const Offset(5, -20), strokeP(const Color(0xFFE08A4A), 1.6));
      // a leaf of mint and its steam
      c.drawOval(const Rect.fromLTRB(-3, -26, 5, -20), fillP(const Color(0xFF6E9A5E)));
      final steam = Path();
      for (var j = 0; j <= 8; j++) {
        final o = Offset(math.sin(j * 0.8 + t * 2.4 + i) * 2.4, -32 - j * 2.6);
        j == 0 ? steam.moveTo(o.dx, o.dy) : steam.lineTo(o.dx, o.dy);
      }
      canvas.drawPath(steam, strokeP(const Color(0x99FFFFFF), 2));
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_SeatPainter old) => old.t != t;
}

/// The curtain passed on the way from the room to the window.
class _FoldPainter extends CustomPainter {
  const _FoldPainter();
  @override
  void paint(Canvas canvas, Size s) {
    final c = crayon(canvas);
    c.drawRect(Offset.zero & s, fillP(const Color(0xFFF3BFCB)));
    for (final x in const [14.0, 30.0, 45.0]) {
      c.drawLine(Offset(x, 0), Offset(x - 3, s.height), strokeP(const Color(0xFFD98AA0), 1.8));
    }
  }

  @override
  bool shouldRepaint(_FoldPainter old) => false;
}

// -------------------------------------------------------------- the paper

/// What the coach says, on a torn leaf, with the answers under it; and six
/// footsteps in its corner, for how far in it is.
class _NotePainter extends CustomPainter {
  final double t;
  final bool her;
  const _NotePainter(this.t, this.her);

  @override
  void paint(Canvas canvas, Size size) {
    final top = noteTop(t), p = Path()..moveTo(-4, top + 6);
    for (var x = 0.0; x <= 400; x += 10) {
      p.lineTo(x, top + 4 * math.sin(x * 0.045) + 1.8 * math.sin(x * 0.9));
    }
    p
      ..lineTo(400, 880)
      ..lineTo(-4, 880)
      ..close();
    canvas
      ..drawPath(p.shift(const Offset(0, -4)), Paint()
        ..color = const Color(0x55352A40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8))
      ..drawPath(p, fillP(const Color(0xFFFFF8E6)))
      ..drawPath(p, strokeP(const Color(0xFFD9BE94), 1.3));
    for (var y = top + 58; y < 860; y += 36) {
      canvas.drawLine(Offset(0, y), Offset(390, y + 1), strokeP(const Color(0x2A7E9CC0), 1));
    }
    _steps(canvas, top);

    final i = _says.lastIndexWhere((s) => t >= s.from), say = _says[i];
    final text = her ? say.her : say.text, shown = (ez(t, say.from, say.from + 0.25 + text.length * 0.022, Curves.linear) * text.length).round();
    final tp = TextPainter(
      text: TextSpan(style: const TextStyle(fontFamily: 'Aref Ruqaa', fontFamilyFallback: ['Marhey'], fontWeight: FontWeight.w700, fontSize: 25, height: 1.36), children: [
        TextSpan(text: text.substring(0, shown), style: const TextStyle(color: _coachInk)),
        TextSpan(text: text.substring(shown), style: const TextStyle(color: Color(0x00000000))),
      ]),
      textDirection: TextDirection.rtl,
    )..layout(minWidth: 342, maxWidth: 342);
    tp.paint(canvas, Offset(24, top + 27));
    var y = top + 27 + tp.height + 8;
    if (t > 31.9 && t < tClothes) {
      _prayers(canvas, y + 4);
      y += 98;
    }
    for (final row in const [0, 1]) {
      var x = 364.0;
      for (final w in _picks) {
        if (w.row != row || t < w.from || t >= w.to) continue;
        final seen = ez(t, w.from, w.from + 0.4), on = w.tap == null ? 0.0 : ez(t, w.tap!, w.tap! + 0.35) * (w.off == null ? 1 : 1 - ez(t, w.off!, w.off! + 0.2));
        final word = her ? _hers[w.word] ?? w.word : w.word;
        final q = words(word, 18, (w.quiet ? _pencil : const Color(0xFF2A3350)).withValues(alpha: seen), tight: true), wide = q.width + 18;
        final box = Rect.fromLTWH(x - wide, y, wide, 34);
        canvas.drawPath(
            Path()
              ..moveTo(box.right - 6, box.bottom - 1)
              ..quadraticBezierTo(box.center.dx, box.bottom + 1.5, box.left + 6, box.bottom),
            strokeP((w.quiet ? _pencil : const Color(0xFFE9A93C)).withValues(alpha: 0.6 * seen), 2.1));
        if (on > 0) {
          canvas
            ..save()
            ..translate(box.left, box.top);
          SwashPainter(const Color(0xFFE9A93C).withValues(alpha: 0.5), seed: word.length, done: on).paint(canvas, box.size);
          canvas.restore();
        }
        q.paint(canvas, Offset(box.left + 9, box.top + 4));
        if (w.tap != null) finger(canvas, box.center, t, w.tap!);
        x -= wide + 14;
      }
      y += 50;
    }
  }

  static const _hers = {'ادخل على طول': 'ادخلي على طول', 'زي ما إنت حلو': 'زي ما إنتِ حلوة', 'افتح الكُرّاسة': 'افتحي الكُرّاسة'};

  void _steps(Canvas canvas, double top) {
    final at = stepOf(t);
    for (var i = 0; i < 6; i++) {
      final o = Offset(24.0 + (5 - i) * 15, top + 17 + (i.isEven ? 2.5 : -2.5)), on = i <= at;
      canvas
        ..save()
        ..translate(o.dx, o.dy)
        ..rotate(-math.pi / 2)
        ..drawOval(const Rect.fromLTRB(-2.8, -4.5, 2.8, 2.5), Paint()..color = on ? _coachInk : const Color(0x44857866))
        ..drawOval(const Rect.fromLTRB(-2.1, 3.2, 2.1, 6.2), Paint()..color = on ? _coachInk : const Color(0x44857866))
        ..restore();
    }
  }

  void _prayers(Canvas canvas, double y) {
    final all = [('الفجر', _times.fajr), ('الظهر', _times.dhuhr), ('العصر', _times.asr), ('المغرب', _times.maghrib), ('العشاء', _times.isha)];
    for (final (i, (name, at)) in all.indexed) {
      final u = ez(t, 32.2 + i * 0.16, 32.7 + i * 0.16, Curves.easeOutBack), x = 338.0 - i * 71;
      if (u <= 0) continue;
      canvas
        ..save()
        ..translate(x, y)
        ..scale(u, u);
      final c = crayon(canvas);
      final body = _poly(const [Offset(-7, 10), Offset(7, 10), Offset(11, 20), Offset(6, 31), Offset(-6, 31), Offset(-11, 20)]);
      glow(canvas, const Offset(0, 20), 20, const Color(0xFFFFC84E), 1);
      c
        ..drawPath(body, fillP(const Color(0xFFE9A93C)))
        ..drawPath(
            Path()
              ..moveTo(-8, 10)
              ..quadraticBezierTo(0, -3, 8, 10),
            strokeP(const Color(0xFF6B4A36), 1.6))
        ..drawLine(const Offset(-8, 34), const Offset(8, 34), strokeP(const Color(0xFF6B4A36), 1.6));
      final n = words(name, 13, _pencil, width: 70, weight: FontWeight.w400), h = at.hour % 12 == 0 ? 12 : at.hour % 12;
      n.paint(canvas, const Offset(-35, 38));
      words('$h:${at.minute.toString().padLeft(2, '0')}', 15, const Color(0xFF2A3350), width: 70).paint(canvas, const Offset(-35, 55));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_NotePainter old) => old.t != t;
}

/// So that what the coach says in a dialect is the app's own line for it.
String appLine(Dialect d, bool her) => DialectProfile.of(d).moodAsk('ar', short: true, her: her);
