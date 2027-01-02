import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../logic/coach_look.dart';
import 'coach_pose.dart';

part 'coach_side.dart';

/// The coach as a person: natural proportions, clothes from home, ink lines
/// with flat paint and crisp folds, and no face. The body moves from its
/// joints ([CoachPose]). Drawn in a 100×100 box,
/// from the waist up or as a whole.

// ------------------------------------------------------------------- people

enum _Cut { thobe, galabeya, djellaba, waistcoat, jalabiya, abaya, embroidered, caftan, kurung, boubou, vest, kimono, hanbok, guayabera, italian }

enum _Wear { shemagh, turban, fez, cap, ghutra, bare, hijab, khimar, plaits }

class _Person {
  final _Cut cut;
  final Color cloth, second, trim; // the garment, what's under or over it, its embroidery
  final _Wear head;
  final Color headCloth;
  final int skin;
  const _Person(this.cut, this.cloth, this.second, this.trim, this.head, this.headCloth, this.skin);
}

/// The men: the first five are the ones ونس had from the start, kept in their
/// place so a saved look stays the same country; the atlas's eleven come after.
const _men = [
  _Person(_Cut.thobe, Color(0xFFF7F8FA), Color(0xFFF7F8FA), Color(0xFFD5DBE2), _Wear.shemagh, Color(0xFFC94F55), 2), // Saudi
  _Person(_Cut.galabeya, Color(0xFFD8CBB8), Color(0xFFD8CBB8), Color(0xFFB39C7E), _Wear.turban, Color(0xFFF8F6F1), 2), // Egypt
  _Person(_Cut.djellaba, Color(0xFFD9A862), Color(0xFFF6EBD5), Color(0xFFEBCB92), _Wear.fez, Color(0xFF8E2136), 2), // Morocco
  _Person(_Cut.waistcoat, Color(0xFF28607F), Color(0xFF4A4A50), Color(0xFF7D7D85), _Wear.cap, Color(0xFF4A4A50), 2), // Pakistan
  _Person(_Cut.jalabiya, Color(0xFFF7F8FA), Color(0xFFF3E6C4), Color(0xFFD9BE7C), _Wear.turban, Color(0xFFFAFAFA), 4), // Sudan
  _Person(_Cut.waistcoat, Color(0xFFF3EDE0), Color(0xFF3A3238), Color(0xFFC7A368), _Wear.turban, Color(0xFFF8F6F1), 1), // Syria
  _Person(_Cut.vest, Color(0xFFF7F8FA), Color(0xFF6E4A33), Color(0xFFC7A368), _Wear.cap, Color(0xFFF5F0E4), 2), // Iraq
  _Person(_Cut.jalabiya, Color(0xFFF4EAD3), Color(0xFFB8564B), Color(0xFFC7A368), _Wear.turban, Color(0xFFF8F6F1), 3), // Yemen
  _Person(_Cut.embroidered, Color(0xFFEFE3CE), Color(0xFFEFE3CE), Color(0xFF3A3238), _Wear.shemagh, Color(0xFF4A4A4E), 2), // Palestine
  _Person(_Cut.caftan, Color(0xFFA23E40), Color(0xFFA23E40), Color(0xFFD9BE7C), _Wear.fez, Color(0xFF8E2136), 1), // Tunisia
  _Person(_Cut.kimono, Color(0xFF34508C), Color(0xFFE8E4DA), Color(0xFFB99A5B), _Wear.bare, Color(0xFF35281F), 0), // Japan
  _Person(_Cut.hanbok, Color(0xFF7A9E9F), Color(0xFFF1ECE2), Color(0xFFB8564B), _Wear.bare, Color(0xFF35281F), 0), // Korea
  _Person(_Cut.vest, Color(0xFFF5EFDF), Color(0xFFA23E40), Color(0xFFD9BE7C), _Wear.fez, Color(0xFF8E2136), 1), // Turkey
  _Person(_Cut.italian, Color(0xFFF3EDE0), Color(0xFFF3EDE0), Color(0xFF8FA58A), _Wear.bare, Color(0xFF35281F), 1), // Italy
  _Person(_Cut.jalabiya, Color(0xFFF3E6C4), Color(0xFFA23E40), Color(0xFFD9BE7C), _Wear.turban, Color(0xFFFAFAFA), 3), // India
  _Person(_Cut.guayabera, Color(0xFFF7F3E8), Color(0xFFF7F3E8), Color(0xFFC96F4A), _Wear.bare, Color(0xFF35281F), 2), // Mexico
];

/// The women, in the same order, each covered in her country's own wrap.
const _women = [
  _Person(_Cut.abaya, Color(0xFF2F3035), Color(0xFF2B3A63), Color(0xFFB99A5B), _Wear.hijab, Color(0xFF6C6B71), 2), // Saudi
  _Person(_Cut.embroidered, Color(0xFFA23E40), Color(0xFFA23E40), Color(0xFFF0C9A6), _Wear.hijab, Color(0xFFF7E9D2), 2), // Egypt
  _Person(_Cut.caftan, Color(0xFF1F7553), Color(0xFF1F7553), Color(0xFFD8B35C), _Wear.hijab, Color(0xFFF3EADC), 2), // Morocco
  _Person(_Cut.kurung, Color(0xFFABBF98), Color(0xFFABBF98), Color(0xFF8BA47A), _Wear.hijab, Color(0xFFF9EBC6), 0), // Indonesia
  _Person(_Cut.boubou, Color(0xFFF3E2C5), Color(0xFF34508C), Color(0xFFC1923F), _Wear.hijab, Color(0xFF34509A), 4), // Nigeria
  _Person(_Cut.embroidered, Color(0xFFA98BA6), Color(0xFFA98BA6), Color(0xFFE8D9C4), _Wear.hijab, Color(0xFFE7C9C4), 1), // Syria
  _Person(_Cut.embroidered, Color(0xFF2F4066), Color(0xFF2F4066), Color(0xFF4FA3A5), _Wear.hijab, Color(0xFF34508C), 2), // Iraq
  _Person(_Cut.embroidered, Color(0xFF7A3B44), Color(0xFF7A3B44), Color(0xFFC7CDD6), _Wear.hijab, Color(0xFF6E2A35), 3), // Yemen
  _Person(_Cut.embroidered, Color(0xFF33323A), Color(0xFF33323A), Color(0xFFC4574B), _Wear.hijab, Color(0xFFF1ECE2), 2), // Palestine
  _Person(_Cut.embroidered, Color(0xFFF6F1E6), Color(0xFFF6F1E6), Color(0xFF5B7FA6), _Wear.hijab, Color(0xFFF8F6F1), 1), // Tunisia
  _Person(_Cut.kimono, Color(0xFF34508C), Color(0xFFF2E8DC), Color(0xFFD9797F), _Wear.hijab, Color(0xFFE8B4BC), 0), // Japan
  _Person(_Cut.hanbok, Color(0xFFE8B4A0), Color(0xFFA8C4A2), Color(0xFFD9797F), _Wear.hijab, Color(0xFFF4E3C0), 0), // Korea
  _Person(_Cut.caftan, Color(0xFF8E2136), Color(0xFF8E2136), Color(0xFFE8D9C4), _Wear.hijab, Color(0xFFB8564B), 1), // Turkey
  _Person(_Cut.embroidered, Color(0xFFB9B98A), Color(0xFFB9B98A), Color(0xFF7C9A5C), _Wear.hijab, Color(0xFFF3EDE0), 1), // Italy
  _Person(_Cut.caftan, Color(0xFF2F7E86), Color(0xFF2F7E86), Color(0xFFD9A441), _Wear.hijab, Color(0xFFD9A441), 3), // India
  _Person(_Cut.embroidered, Color(0xFF34509A), Color(0xFF34509A), Color(0xFFC96F4A), _Wear.hijab, Color(0xFF34509A), 2), // Mexico
];

const coachSkins = [
  Color(0xFFFCDCC4), Color(0xFFF3C19B), Color(0xFFDFA277), Color(0xFFC08457), Color(0xFF9C6240), Color(0xFF6F4129), //
];

/// Hair and beard. An elder's are grey unless the user picks another colour.
const coachHairs = [Color(0xFF35281F), Color(0xFF5E3F2A), Color(0xFF8C5A33), Color(0xFFA8492A), Color(0xFFA3A09C), Color(0xFFF1EEE8)];

const _wears = [_Wear.shemagh, _Wear.turban, _Wear.fez, _Wear.cap, _Wear.ghutra, _Wear.bare];

/// Colours to choose from for the clothes and for what's on the head.
const coachClothes = [
  Color(0xFFF7F8FA), Color(0xFFD8CBB8), Color(0xFF8FA58A), Color(0xFF28607F), //
  Color(0xFFD9A862), Color(0xFFA23E40), Color(0xFF7C6A9A), Color(0xFF4A4A50),
];
const coachHeads = [
  Color(0xFFF8F6F1), Color(0xFFF3E3C6), Color(0xFFC94F55), Color(0xFF8E2136), //
  Color(0xFF8DB08C), Color(0xFF34509A), Color(0xFFC79AA8), Color(0xFF55555C),
];

/// What a person wears before the user changes it: the headwear, as in
/// [CoachLook.head], and the colours.
({int head, Color headColor, Color clothes, int skin, int hair}) coachOwn(CoachLook look, {required bool her}) {
  final s = _Style(look.copyWith(clothes: -1, headColor: -1), her);
  return (head: her ? 0 : _wears.indexOf(_men[look.person].head), headColor: s.headCloth, clothes: s.cloth, skin: coachSkins.indexOf(s.skin), hair: coachHairs.indexOf(s.hair));
}

/// Everything needed to paint one coach.
class _Style {
  final _Cut cut;
  final Color cloth, second, trim, headCloth, skin, hair;
  final _Wear head;
  final bool her;
  final CoachLook look;
  _Style._(this.cut, this.cloth, this.second, this.trim, this.head, this.headCloth, this.skin, this.hair, this.her, this.look);

  factory _Style(CoachLook look, bool her) {
    final p = (her ? _women : _men)[look.person];
    final wear = look.head < 0 ? p.head : (her ? switch (look.head) { 1 => _Wear.khimar, CoachLook.plaits => _Wear.plaits, _ => _Wear.hijab } : _wears[math.min(look.head, _wears.length - 1)]);
    final cloth = look.clothes < 0 ? p.cloth : coachClothes[look.clothes];
    // another headwear than the person's own comes in its usual colour
    final usual = wear == p.head || her
        ? p.headCloth
        : switch (wear) {
            _Wear.shemagh => const Color(0xFFC94F55),
            _Wear.fez => const Color(0xFF8E2136),
            _ => const Color(0xFFF8F6F1),
          };
    return _Style._(p.cut, cloth, p.second == p.cloth ? cloth : p.second, p.trim, wear,
        look.headColor < 0 ? usual : coachHeads[look.headColor], coachSkins[look.skin < 0 ? p.skin : look.skin],
        coachHairs[look.hair >= 0 ? look.hair : (look.age == CoachAge.elder ? 4 : 0)], her, look);
  }

  bool get kid => look.age == CoachAge.kid;
  CoachBeard get beard => her || kid ? CoachBeard.none : look.beard;

  /// The whole body, and the head on it: a big head makes anyone dearer.
  double get tall => switch (look.age) { CoachAge.kid => 0.84, CoachAge.elder => 0.97, _ => 1.0 } * (1 + look.height * 0.06);
  double get headSize => switch (look.age) { CoachAge.kid => 1.36, CoachAge.young => 1.2, _ => 1.16 } * (1 - look.height * 0.03);

  /// The cuts that end at the hip in trousers instead of a robe's hem.
  bool get trousers => switch (cut) { _Cut.waistcoat || _Cut.hanbok || _Cut.guayabera || _Cut.italian => true, _ => false };

  /// What the trousers are drawn in: the suit's own cloth, or what's under
  /// the hanbok's short jacket.
  Color get legColor => cut == _Cut.hanbok ? second : cloth;

  bool get wide => switch (cut) {
        _Cut.thobe || _Cut.waistcoat || _Cut.kurung || _Cut.hanbok || _Cut.guayabera || _Cut.italian => false,
        _ => true
      };
}

// ------------------------------------------------------------------- paint

const _ink = Color(0xFF2B2430);

/// The pencil line around a colour, and its shade.
Color _line(Color c) => Color.lerp(c, _ink, c.computeLuminance() > 0.7 ? 0.72 : 0.7)!;
Color _shade(Color c) => c.computeLuminance() <= 0.7
    ? Color.lerp(c, const Color(0xFF251A2C), 0.24)!
    : Color.lerp(c, c.r > c.b + 0.02 ? const Color(0xFFA07C58) : const Color(0xFF7D8FA6), 0.34)!;
Color _lit(Color c, [double by = 0.35]) => Color.lerp(c, Colors.white, by)!;

Paint _fill(Color c) => Paint()..color = c;
Paint _pen(Color c, [double w = 0.55]) => Paint()
  ..color = c
  ..style = PaintingStyle.stroke
  ..strokeWidth = w
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

/// [path] as a hand draws it. The unsteadiness follows the line itself, so it
/// travels with a moving arm instead of flickering.
Path _rough(Path path, [double amp = 0.32]) {
  final out = Path()..fillType = path.fillType;
  for (final m in path.computeMetrics()) {
    final n = math.max(3, (m.length / 2.6).ceil());
    final points = <Offset>[];
    for (var i = 0; i <= n; i++) {
      final u = i / n, at = m.getTangentForOffset(m.length * u);
      if (at == null) continue;
      // whole waves, so that a closed shape meets where it began
      final waves = math.max(1, (m.length / 13).round());
      final off = math.sin(u * waves * 2 * math.pi) * 0.7 + math.sin(u * (waves * 2 + 1) * 2 * math.pi + 1.3) * 0.5;
      points.add(at.position + Offset(-at.vector.dy, at.vector.dx) * off * amp);
    }
    out.addPolygon(points, m.isClosed);
  }
  return out;
}

/// The pencil going round twice: once firmly, once lightly beside it.
void _outline(Canvas canvas, Path rough, Color c, double w) {
  canvas.drawPath(rough, _pen(_line(c), w * 1.35));
  canvas.save();
  canvas.translate(0.45, -0.35);
  canvas.drawPath(rough, _pen(_line(c).withValues(alpha: 0.4), w * 0.75));
  canvas.restore();
}

/// Crayon strokes across [box], counted from its middle so that they move
/// with it.
void _crayon(Canvas canvas, Rect box, Color c, {double gap = 2.1, double width = 1.05, double slope = 0.8}) {
  final mid = box.center, reach = box.longestSide * 0.75 + 2, n = (reach / gap).ceil();
  final strokes = Path();
  for (var i = -n; i <= n; i++) {
    final x = mid.dx + i * gap + math.sin(i * 2.3) * 0.5, lean = reach * slope, tip = math.sin(i * 1.7) * 1.2;
    strokes
      ..moveTo(x - lean, mid.dy + reach)
      ..quadraticBezierTo(x + 0.7, mid.dy + tip, x + lean, mid.dy - reach);
  }
  canvas.drawPath(strokes, _pen(c, width));
}

/// Coloured in with crayon, darker along the far edge, inside a pencil line.
void _shape(Canvas canvas, Path path, Color c, {double shade = 1.6, double line = 0.6}) {
  final rough = _rough(path), box = path.getBounds();
  canvas.drawPath(rough, _fill(_lit(c, 0.2)));
  canvas.save();
  canvas.clipPath(rough);
  _crayon(canvas, box, c.computeLuminance() > 0.7 ? Color.lerp(c, _shade(c), 0.4)! : c);
  if (shade > 0) {
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(box.inflate(6))
      ..addPath(path, Offset(-shade * 1.7, -shade)));
    _crayon(canvas, box, _shade(c).withValues(alpha: 0.85), gap: 1.5, width: 0.85, slope: 0.5);
  }
  canvas.restore();
  if (line > 0) _outline(canvas, rough, c, line);
}

/// A fold in cloth: two quick pencil strokes.
void _fold(Canvas canvas, Color c, Offset a, Offset b, double w) {
  final n = Offset.fromDirection((b - a).direction + math.pi / 2, w), m = (a + b) / 2;
  final pen = _pen(_shade(_shade(c)).withValues(alpha: 0.75), 0.55);
  canvas.drawPath(Path()..moveTo(a.dx, a.dy)..quadraticBezierTo(m.dx + n.dx, m.dy + n.dy, b.dx + n.dx * 0.6, b.dy + n.dy * 0.6), pen);
  final from = Offset.lerp(a, b, 0.35)! - n * 0.3;
  canvas.drawPath(Path()..moveTo(from.dx, from.dy)..quadraticBezierTo(m.dx, m.dy, b.dx - n.dx * 0.8, b.dy - n.dy * 0.8), pen);
}

Path _curve(List<double> p) {
  final path = Path()..moveTo(p[0], p[1]);
  for (var i = 2; i + 3 < p.length; i += 4) {
    path.quadraticBezierTo(p[i], p[i + 1], p[i + 2], p[i + 3]);
  }
  return path;
}

// ------------------------------------------------------------------- limbs

class _Arm {
  final Offset s, e, w;
  final double a, b, k; // half widths at the shoulder, elbow and cuff
  _Arm(this.s, this.e, this.w, this.a, this.b, this.k);

  static Path _round(Offset at, double r) => Path()..addOval(Rect.fromCircle(center: at, radius: r));

  late final Offset along = (w - e) / math.max(0.01, (w - e).distance), across = Offset(-along.dy, along.dx);

  Path _limb(Offset from, Offset to, double r1, double r2) {
    final n = Offset.fromDirection((to - from).direction + math.pi / 2);
    return Path()
      ..moveTo(from.dx + n.dx * r1, from.dy + n.dy * r1)
      ..lineTo(to.dx + n.dx * r2, to.dy + n.dy * r2)
      ..lineTo(to.dx - n.dx * r2, to.dy - n.dy * r2)
      ..lineTo(from.dx - n.dx * r1, from.dy - n.dy * r1)
      ..close();
  }

  late final Path fore = Path.combine(PathOperation.union, _limb(e, w, b, k), _round(e, b));
  late final Path whole = Path.combine(PathOperation.union, Path.combine(PathOperation.union, _limb(s, e, a, b), _round(s, a)), fore);

  /// The part that may pass in front of what hangs from the neck.
  late final Path front = Path.combine(PathOperation.union, _limb(e, w + along * 0.5, b + 0.5, k + 0.5), _round(e, b + 0.5));

  void paint(Canvas canvas, _Style style) {
    final c = style.cloth;
    _shape(canvas, whole, c, line: 0);
    canvas.save();
    canvas.clipPath(whole);
    final inner = (s + w) / 2 - e;
    if (inner.distance > 4) {
      final i = inner / inner.distance;
      _fold(canvas, c, e - i * 2.5 + along * 1.5, e + i * (b + 1.5) + along * 4.5, 0.8);
      _fold(canvas, c, e - i * 2, e + i * (b + 2.5), 0.7);
    }
    if (style.wide) {
      // an embroidered cuff
      final m = w - along * 2.6;
      canvas.drawLine(m + across * (k + 1), m - across * (k + 1), _pen(style.trim, 1.5));
      canvas.drawLine(w - along * 0.9 + across * k, w - along * 0.9 - across * k, _pen(style.trim, 0.5));
    } else {
      final m = w - along * 3.4;
      canvas.drawLine(m + across * (k + 1), m - across * (k + 1), _pen(_line(c), 0.45));
    }
    canvas.restore();
    // no line where the sleeve grows out of the shoulder
    canvas.save();
    canvas.clipPath(Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(const Rect.fromLTRB(-60, -60, 160, 160))
      ..addOval(Rect.fromCircle(center: s + Offset(s.dx < 50 ? 4.4 : -4.4, 0.6), radius: a + 1.8)));
    _outline(canvas, _rough(whole), c, 0.6);
    canvas.restore();
  }
}

/// A hand from the wrist at [w], fingers towards [dir]. [side] is 1 when the
/// thumb is on the clockwise side.
void _hand(Canvas canvas, Offset w, double dir, Hand shape, Color skin, double side, [double size = 1.14]) {
  canvas.save();
  canvas.translate(w.dx, w.dy);
  canvas.rotate(dir);
  canvas.scale(size, side * size);
  Path finger(double x, double y, double angle, double len, double r) =>
      (Path()..addRRect(RRect.fromLTRBAndCorners(-r, -r, len, r, topLeft: Radius.circular(r), bottomLeft: Radius.circular(r), topRight: Radius.circular(r * 0.95), bottomRight: Radius.circular(r * 0.95))))
          .transform((Matrix4.identity()
                ..translateByDouble(x, y, 0, 1)
                ..rotateZ(angle))
              .storage);
  Path wrist(double r) => Path()..addRect(Rect.fromLTRB(-4, -r, 3, r));
  final ink = _pen(_line(skin), 0.7), crease = _pen(_line(skin).withValues(alpha: 0.55), 0.4);
  // each finger keeps its own line; the palm then covers their roots
  void build(List<Path> fingers, Path palm, {List<Path> over = const []}) {
    for (final f in fingers) {
      canvas.drawPath(f, _fill(skin));
      canvas.drawPath(f, ink);
    }
    canvas.drawPath(palm, ink);
    canvas.drawPath(palm, _fill(skin));
    for (final f in fingers) {
      canvas.save();
      canvas.clipPath(palm);
      canvas.drawPath(f, _fill(skin));
      canvas.restore();
    }
    canvas.save();
    canvas.clipPath(palm);
    canvas.drawPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(palm.getBounds().inflate(3))
          ..addPath(palm, const Offset(0.2, -0.9)),
        _fill(_shade(skin).withValues(alpha: 0.5)));
    canvas.restore();
    for (final f in over) {
      canvas.drawPath(f, _fill(skin));
      canvas.drawPath(f, ink);
    }
  }

  switch (shape) {
    case Hand.open:
      final palm = Path.combine(PathOperation.union, wrist(2.5), Path()..addRRect(RRect.fromLTRBR(0.2, -3.9, 8, 3.7, const Radius.circular(2.6))));
      build([
        finger(3, 2.6, 0.92, 6.4, 1.25),
        finger(7, -2.9, -0.36, 5.3, 1.0),
        finger(7.4, -1.1, -0.13, 6.9, 1.1),
        finger(7.5, 0.8, 0.05, 7.4, 1.12),
        finger(7, 2.6, 0.24, 6.6, 1.1),
      ], palm);
      canvas.drawPath(_curve([2.4, 2.9, 5.2, 1.8, 4.6, -1.6]), crease);
      canvas.drawPath(_curve([3.6, -2.4, 6.2, -1.6, 6.8, 1.6]), crease);
    case Hand.rest:
      final palm = Path()
        ..moveTo(-4, -2.4)
        ..cubicTo(1, -2.8, 3, -4, 7, -3.4)
        ..lineTo(7.4, 3)
        ..cubicTo(4, 3.6, 1, 2.6, -4, 2.4)
        ..close();
      build([
        finger(6.4, 2.2, 0.16, 5.2, 0.95),
        finger(6.6, 0.8, 0.08, 6.2, 1.02),
        finger(6.6, -0.8, 0.02, 6.4, 1.05),
        finger(6.2, -2.4, -0.02, 5.8, 1.05),
      ], palm, over: [finger(2.6, 1.9, 0.3, 5.2, 1.1)]);
    case Hand.grip:
      final palm = Path.combine(PathOperation.union, wrist(2.4), Path()..addRRect(RRect.fromLTRBR(0, -3.7, 6.6, 3.5, const Radius.circular(2.8))));
      build([
        finger(5, -2.7, 0.1, 3.0, 1.0),
        finger(5.2, -0.9, 0.05, 3.4, 1.05),
        finger(5.2, 0.9, 0, 3.5, 1.05),
        finger(5, 2.6, -0.05, 3.1, 1.0),
      ], palm, over: [finger(2.4, 2.4, -0.25, 4.6, 1.15)]);
    case Hand.thumb:
      final palm = Path.combine(PathOperation.union, wrist(2.4), Path()..addRRect(RRect.fromLTRBR(0, -4, 7.6, 3.4, const Radius.circular(2.6))));
      build([
        for (var i = 0; i < 4; i++) finger(1.4 + i * 1.75, 1.2, math.pi / 2 + math.pi, 4.6, 0.95),
      ], palm, over: [finger(5, 1.6, 0.12, 8.2, 1.35)]);
      for (var i = 0; i < 3; i++) {
        canvas.drawLine(Offset(0.6 + i * 1.9, -3.6), Offset(0.6 + i * 1.9, -0.6), crease);
      }
    case Hand.point:
      final palm = Path.combine(PathOperation.union, wrist(2.4), Path()..addRRect(RRect.fromLTRBR(0, -3.7, 6.6, 3.5, const Radius.circular(2.8))));
      build([
        finger(5, -2.6, 0.1, 2.6, 1.0),
        finger(5.2, -0.9, 0.05, 2.9, 1.05),
        finger(5.2, 0.8, 0, 3.1, 1.05),
        finger(5, 2.4, 0.03, 8.4, 1.1),
      ], palm, over: [finger(2.2, 1.6, -0.35, 4.4, 1.1)]);
  }
  canvas.restore();
}

// ------------------------------------------------------------------- head

const _c = Offset(50, 35);

void _faceAndBeard(Canvas canvas, CoachPose p, _Style s) {
  final x = p.turn * 2.6, y = p.nod * 1.0;
  final face = Path()
    ..moveTo(_c.dx - 9.8, _c.dy - 7)
    ..cubicTo(_c.dx - 10.9, _c.dy + 3, _c.dx - 10.2, _c.dy + 8.8, _c.dx - 4.8 + x * 0.35, _c.dy + 11.8)
    ..quadraticBezierTo(_c.dx + x * 0.45, _c.dy + 14, _c.dx + 4.8 + x * 0.35, _c.dy + 11.8)
    ..cubicTo(_c.dx + 10.2, _c.dy + 8.8, _c.dx + 10.9, _c.dy + 3, _c.dx + 9.8, _c.dy - 7)
    ..cubicTo(_c.dx + 9, _c.dy - 15, _c.dx - 9, _c.dy - 15, _c.dx - 9.8, _c.dy - 7)
    ..close();
  canvas.drawPath(face, _fill(_lit(s.skin, 0.12)));
  canvas.save();
  canvas.clipPath(face);
  _crayon(canvas, Rect.fromCircle(center: _c, radius: 13), s.skin.withValues(alpha: 0.55), gap: 2.4, width: 1.1);
  // the shadow of what's on the head
  canvas.drawPath(
      Path()
        ..addRect(Rect.fromLTRB(_c.dx - 12, _c.dy - 18, _c.dx + 12, _c.dy - 7.4 + y * 0.4))
        ..addOval(Rect.fromLTRB(_c.dx - 12, _c.dy - 11, _c.dx + 12, _c.dy - 4.8 + y * 0.4)),
      _fill(_shade(s.skin).withValues(alpha: 0.75)));
  final m = _c + Offset(x, y);
  // warm cheeks, a few strokes each
  final blush = _pen(const Color(0xFFEE5F58).withValues(alpha: 0.5), 0.95);
  for (final side in const [-1.0, 1.0]) {
    final at = m + Offset(side * 6.1, 2.2);
    for (var i = -1; i <= 1; i++) {
      canvas.drawLine(at + Offset(i * 1.45 - 0.7, 1.3), at + Offset(i * 1.45 + 0.7, -1.3), blush);
    }
  }
  if (s.look.age == CoachAge.elder) {
    final line = _pen(_line(s.skin).withValues(alpha: 0.4), 0.4);
    canvas.drawPath(_curve([m.dx - 4, m.dy - 5, m.dx, m.dy - 5.9, m.dx + 4, m.dy - 5]), line);
    canvas.drawPath(_curve([m.dx - 3, m.dy - 3.6, m.dx, m.dy - 4.3, m.dx + 3, m.dy - 3.6]), line);
  }
  final hair = s.hair, dark = Color.lerp(hair, _ink, hair.computeLuminance() > 0.3 ? 0.35 : 0.0)!, light = _lit(hair, 0.25);
  if (s.beard == CoachBeard.light) {
    canvas.drawPath(
        Path()
          ..moveTo(_c.dx - 12, _c.dy - 2)
          ..lineTo(_c.dx - 9.4 + x * 0.3, _c.dy)
          ..cubicTo(m.dx - 8.4, m.dy + 6, m.dx - 5.6, m.dy + 8.9, m.dx, m.dy + 9.2)
          ..cubicTo(m.dx + 5.6, m.dy + 8.9, m.dx + 8.4, m.dy + 6, _c.dx + 9.4 + x * 0.3, _c.dy)
          ..lineTo(_c.dx + 12, _c.dy - 2)
          ..lineTo(_c.dx + 13, _c.dy + 18)
          ..lineTo(_c.dx - 13, _c.dy + 18)
          ..close(),
        _fill(hair.withValues(alpha: 0.88)));
    canvas.drawPath(_curve([m.dx - 3.3, m.dy + 5, m.dx, m.dy + 3.7, m.dx + 3.3, m.dy + 5]), _pen(hair, 2.3)); // thick enough not to look like a mouth
  } else if (s.beard != CoachBeard.none) {
    final beard = Path()
      ..fillType = PathFillType.evenOdd
      ..moveTo(_c.dx - 12, _c.dy - 5)
      ..lineTo(_c.dx - 9.2 + x * 0.3, _c.dy - 3.4)
      ..cubicTo(_c.dx - 8.8 + x * 0.4, _c.dy + 1.6, m.dx - 7.4, m.dy + 4.6, m.dx - 5, m.dy + 4.6)
      ..cubicTo(m.dx - 3.6, m.dy + 4.4, m.dx - 1.6, m.dy + 2.7, m.dx, m.dy + 3.4)
      ..cubicTo(m.dx + 1.6, m.dy + 2.7, m.dx + 3.6, m.dy + 4.4, m.dx + 5, m.dy + 4.6)
      ..cubicTo(m.dx + 7.4, m.dy + 4.6, _c.dx + 8.8 + x * 0.4, _c.dy + 1.6, _c.dx + 9.2 + x * 0.3, _c.dy - 3.4)
      ..lineTo(_c.dx + 12, _c.dy - 5)
      ..lineTo(_c.dx + 13, _c.dy + 18)
      ..lineTo(_c.dx - 13, _c.dy + 18)
      ..close()
      ..addPath(
          Path()
            ..moveTo(-4, 6)
            ..quadraticBezierTo(0, 4.2, 4, 6)
            ..quadraticBezierTo(4.7, 9, 2.5, 9.3)
            ..quadraticBezierTo(1.6, 7.5, 0, 7.5)
            ..quadraticBezierTo(-1.6, 7.5, -2.5, 9.3)
            ..quadraticBezierTo(-4.7, 9, -4, 6)
            ..close(),
          m);
    canvas.drawPath(beard, _fill(hair));
    canvas.save();
    canvas.clipPath(beard);
    _crayon(canvas, Rect.fromCircle(center: m + const Offset(0, 7), radius: 11), light, gap: 1.9, width: 0.5, slope: 0.25);
    canvas.restore();
  }
  canvas.restore();
  _outline(canvas, _rough(face, 0.22), s.beard == CoachBeard.none ? s.skin : Color.lerp(s.skin, dark, 0.4)!, 0.6);
  if (s.beard == CoachBeard.long) {
    // hangs below the chin and follows the head a little late
    final sway = p.lean * 50 + p.turn * 0.6;
    _shape(
        canvas,
        Path()
          ..moveTo(_c.dx - 8.8, _c.dy + 7)
          ..quadraticBezierTo(_c.dx - 8 + sway * 0.4, _c.dy + 17, _c.dx + sway, _c.dy + 23)
          ..quadraticBezierTo(_c.dx + 8 + sway * 0.4, _c.dy + 17, _c.dx + 8.8, _c.dy + 7)
          ..quadraticBezierTo(m.dx + 4, m.dy + 10.4, m.dx, m.dy + 10)
          ..quadraticBezierTo(m.dx - 4, m.dy + 10.4, _c.dx - 8.8, _c.dy + 7)
          ..close(),
        hair,
        shade: 1);
  }
  if (s.look.glasses) {
    final g = _pen(const Color(0xFF3B3431), 0.75);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawOval(Rect.fromCenter(center: m + Offset(side * 4.5, -1.8), width: 7.2, height: 6.2), g);
    }
    canvas.drawPath(_curve([m.dx - 0.9, m.dy - 2.2, m.dx, m.dy - 3, m.dx + 0.9, m.dy - 2.2]), g);
    canvas.drawLine(m + const Offset(-8.1, -2.2), _c + const Offset(-9.9, -2.8), g);
    canvas.drawLine(m + const Offset(8.1, -2.2), _c + const Offset(9.9, -2.8), g);
  }
}

void _manHead(Canvas canvas, CoachPose p, _Style s) {
  final x = p.turn * 1.4;
  final cloth = s.headCloth;
  final draped = s.head == _Wear.shemagh || s.head == _Wear.ghutra;
  if (!draped) {
    for (final side in const [-1.0, 1.0]) {
      _shape(canvas, Path()..addOval(Rect.fromCenter(center: _c + Offset(side * 10.2 - p.turn * 1.4, 0.4), width: 3.6, height: 6)), s.skin, shade: 0.5, line: 0.5);
    }
    // short hair down the sides
    canvas.drawPath(
        Path()
          ..moveTo(_c.dx - 10.5, _c.dy - 1.5)
          ..cubicTo(_c.dx - 12.4, _c.dy - 19, _c.dx + 12.4, _c.dy - 19, _c.dx + 10.5, _c.dy - 1.5)
          ..close(),
        _fill(s.hair));
  }
  _faceAndBeard(canvas, p, s);
  if (!draped) {
    canvas.save();
    canvas.translate(x * 0.25, 0);
    for (final side in const [-1.0, 1.0]) {
      canvas.drawPath(
          Path()
            ..moveTo(_c.dx + side * 10.4, _c.dy - 9)
            ..lineTo(_c.dx + side * (8.3 - side * x * 0.5), _c.dy - 9)
            ..quadraticBezierTo(_c.dx + side * 9, _c.dy - 4, _c.dx + side * 9.4, _c.dy - 1.8)
            ..lineTo(_c.dx + side * 10.2, _c.dy - 1.8)
            ..close(),
          _fill(s.hair));
    }
    canvas.restore();
  }
  switch (s.head) {
    case _Wear.turban:
      final wrap = Path()
        ..moveTo(38, 28.6)
        ..cubicTo(35, 22, 37.4, 13.6, 50, 13)
        ..cubicTo(62.6, 13.6, 65, 22, 62, 28.6)
        ..quadraticBezierTo(50 + x, 21.6, 38, 28.6)
        ..close();
      _shape(canvas, wrap, cloth, shade: 1.3);
      canvas.save();
      canvas.clipPath(wrap);
      final ink = _pen(_line(cloth).withValues(alpha: 0.85), 0.5);
      // bands crossing over the brow
      _fold(canvas, cloth, Offset(40, 27), Offset(57 + x, 18.4), 0.6);
      _fold(canvas, cloth, Offset(61, 26), Offset(46 + x, 20.4), 0.6);
      canvas.drawPath(_curve([36.6, 25, 47 + x, 24.6, 60, 14.6]), ink);
      canvas.drawPath(_curve([36, 21.4, 46 + x, 21, 56, 12.8]), ink);
      canvas.drawPath(_curve([64, 25.4, 57 + x, 24.4, 51 + x, 21.6]), ink);
      canvas.drawPath(_curve([64.6, 21.8, 59 + x, 20.6, 55 + x, 18.2]), ink);
      canvas.drawPath(_curve([38, 17.6, 45, 17.4, 50, 13]), ink);
      canvas.restore();
    case _Wear.fez:
      final fez = Path()
        ..moveTo(39.6, 27)
        ..lineTo(41, 14.2)
        ..quadraticBezierTo(50, 12, 59, 14.2)
        ..lineTo(60.4, 27)
        ..quadraticBezierTo(50 + x, 23.4, 39.6, 27)
        ..close();
      _shape(canvas, fez, cloth, shade: 1.5);
      canvas.drawPath(_curve([41, 14.2, 50, 16.4, 59, 14.2]), _pen(_line(cloth), 0.45));
      final sway = p.lean * 60 + p.tilt * 20;
      canvas.drawPath(_curve([50, 13.4, 57, 13.6, 59.6 - sway * 0.2, 19]), _pen(const Color(0xFF2C2023), 0.8));
      _fold(canvas, const Color(0xFF2C2023), Offset(59.6 - sway * 0.2, 18.6), Offset(60 - sway, 25.5), 1.1);
    case _Wear.cap:
      final cap = Path()
        ..moveTo(39.3, 27.6)
        ..lineTo(40, 18)
        ..cubicTo(43, 13.8, 57, 13.8, 60, 18)
        ..lineTo(60.7, 27.6)
        ..quadraticBezierTo(50 + x, 23.8, 39.3, 27.6)
        ..close();
      _shape(canvas, cap, cloth, shade: 1.4);
      canvas.save();
      canvas.clipPath(cap);
      final stitch = _pen(cloth.computeLuminance() > 0.5 ? _shade(cloth) : _lit(cloth, 0.3), 0.5);
      canvas.drawPath(_curve([39.6, 24.6, 50 + x, 20.8, 60.4, 24.6]), stitch);
      canvas.drawPath(_curve([39.8, 19.4, 50 + x, 15.6, 60.2, 19.4]), stitch);
      for (var i = -5; i <= 5; i++) {
        final at = Offset(50 + i * 1.95 + x * 0.5, 20.4 + i * i * 0.075);
        canvas.drawPath(_curve([at.dx - 0.9, at.dy + 1.7, at.dx, at.dy - 1.8, at.dx + 0.9, at.dy + 1.7]), stitch);
      }
      canvas.restore();
    case _Wear.bare || _Wear.plaits:
      final hair = Path()
        ..moveTo(39.4, 31)
        ..cubicTo(36.6, 17, 44, 14, 52, 14.6)
        ..cubicTo(61, 14.4, 63, 21, 60.6, 31)
        ..cubicTo(60, 27.6, 59, 25.6, 56.6 + x, 24.6)
        ..quadraticBezierTo(49 + x, 26, 44 + x, 23.6)
        ..cubicTo(41.2, 25, 40, 28, 39.4, 31)
        ..close();
      _shape(canvas, hair, s.hair, shade: 0.8);
      canvas.drawPath(_curve([44 + x, 21.6, 49, 17.4, 55, 17.6]), _pen(_lit(s.hair, 0.3), 0.6));
      canvas.drawPath(_curve([47 + x, 23, 53, 20, 58, 21]), _pen(_lit(s.hair, 0.3), 0.5));
      if (s.head == _Wear.plaits) _plaits(canvas, s);
    case _Wear.shemagh || _Wear.ghutra:
      final cover = Path()
        ..moveTo(31, 63)
        ..cubicTo(35, 50, 34.6, 15, 50, 14)
        ..cubicTo(65.4, 15, 65, 50, 69, 63)
        ..quadraticBezierTo(63, 63, 59.6, 50)
        ..quadraticBezierTo(61, 40, 59.8, 30)
        ..quadraticBezierTo(54, 25.4, 50 + x, 27.4)
        ..quadraticBezierTo(46, 25.4, 40.2, 30)
        ..quadraticBezierTo(39, 40, 40.4, 50)
        ..quadraticBezierTo(37, 63, 31, 63)
        ..close();
      _checked(canvas, cover, s);
      // the cord
      for (final y in const [21.2, 23.6]) {
        canvas.drawPath(_curve([38.4, y + 1.6, 50 + x * 0.4, y - 2.6, 61.6, y + 1.6]), _pen(const Color(0xFF1E1D20), 2.1));
      }
      canvas.drawPath(_curve([39.4, 21.2, 50 + x * 0.4, 17.4, 60.6, 21.2]), _pen(const Color(0xFF55545A), 0.4));
    case _Wear.hijab || _Wear.khimar:
      break;
  }
}

/// A girl's two plaits, each tied with a bow of her dress's trim.
void _plaits(Canvas canvas, _Style s) {
  for (final side in const [-1.0, 1.0]) {
    double q(double u) => 50 + side * u;
    final plait = Path()
      ..moveTo(q(9.6), 25)
      ..cubicTo(q(15.5), 27, q(17), 35, q(15.4), 46)
      ..quadraticBezierTo(q(14), 49.5, q(12.2), 46)
      ..cubicTo(q(10.6), 39, q(12), 34, q(9.4), 31)
      ..close();
    _shape(canvas, plait, s.hair, shade: 0.8);
    for (final y in const [33.0, 38.0]) {
      canvas.drawPath(_curve([q(15.6), y, q(13.6), y + 2, q(11.8), y]), _pen(_lit(s.hair, 0.3), 0.5));
    }
    final tie = Rect.fromCenter(center: Offset(q(13.9), 43.4), width: 5.4, height: 2.8);
    canvas
      ..drawOval(tie, _fill(s.trim))
      ..drawOval(tie, _pen(_line(s.trim), 0.4));
  }
}

/// The red check of a shemagh, or a plain white ghutra.
void _checked(Canvas canvas, Path path, _Style s) {
  final plain = s.head == _Wear.ghutra;
  final base = plain ? s.headCloth : const Color(0xFFFDF6F2);
  _shape(canvas, path, base, shade: 1.6, line: 0);
  if (!plain) {
    canvas.save();
    canvas.clipPath(path);
    final r = path.getBounds();
    final thread = _pen(s.headCloth.withValues(alpha: 0.75), 0.55);
    for (var d = r.left - r.height; d < r.right; d += 1.9) {
      canvas.drawLine(Offset(d, r.top), Offset(d + r.height, r.bottom), thread);
      canvas.drawLine(Offset(d + r.height, r.top), Offset(d, r.bottom), thread);
    }
    canvas.restore();
  }
  _outline(canvas, _rough(path), plain ? base : s.headCloth, 0.6);
}

/// The scarf around her face.
void _womanHead(Canvas canvas, CoachPose p, _Style s) {
  final c = s.headCloth, x = p.turn * 1.6;
  final dome = Path()
    ..moveTo(38.2, 47)
    ..cubicTo(33.8, 36, 34, 13.4, 50, 13)
    ..cubicTo(66, 13.4, 66.2, 36, 61.8, 47)
    ..quadraticBezierTo(57, 55.6, 50, 56)
    ..quadraticBezierTo(43, 55.6, 38.2, 47)
    ..close();
  _shape(canvas, dome, c, shade: 1.8);
  // under-scarf
  final open = Path()
    ..moveTo(50 + x, 19.6)
    ..cubicTo(58 + x, 21, 60.4 + x * 0.6, 29, 59.6 + x * 0.3, 36)
    ..cubicTo(58.6, 43.6, 55, 49.6, 50 + x * 0.6, 50)
    ..cubicTo(45, 49.6, 41.4, 43.6, 40.4 + x * 0.3, 36)
    ..cubicTo(39.6 + x * 0.6, 29, 42 + x, 21, 50 + x, 19.6)
    ..close();
  canvas.drawPath(open, _fill(_shade(_shade(c))));
  canvas.save();
  canvas.clipPath(open);
  _faceAndBeard(canvas, p, s);
  canvas.drawPath(_curve([39 + x, 30, 50 + x, 17.4, 61 + x, 30]), _pen(_shade(c), 3));
  canvas.restore();
  _outline(canvas, _rough(open, 0.22), c, 0.55);
  final ink = _pen(_line(c).withValues(alpha: 0.7), 0.45);
  _fold(canvas, c, const Offset(43, 16.8), const Offset(37.4, 35), 0.8);
  _fold(canvas, c, const Offset(60, 20), const Offset(62.4, 40), 0.7);
  canvas.drawPath(_curve([45, 16.4, 38.4, 21, 38.2, 38]), ink);
  canvas.drawPath(_curve([57, 17.4, 62.8, 24, 61.6, 44]), ink);
}

/// What wraps the neck and falls over the shoulders.
void _womanWrap(Canvas canvas, CoachPose p, _Style s, double up) {
  final c = s.headCloth, ink = _pen(_line(c).withValues(alpha: 0.75), 0.45);
  if (s.head == _Wear.khimar) {
    final cape = Path()
      ..moveTo(38, 47)
      ..cubicTo(34, 58, 23, 62 - up, 21.4, 86)
      ..quadraticBezierTo(50, 97, 78.6, 86)
      ..cubicTo(77, 62 - up, 66, 58, 62, 47)
      ..close();
    _shape(canvas, cape, c, shade: 2);
    for (final (a, b) in const [(Offset(42, 60), Offset(33, 86)), (Offset(50, 62), Offset(51, 89)), (Offset(58, 60), Offset(67, 86))]) {
      _fold(canvas, c, a, b, 1.1);
    }
    return;
  }
  // the loose end swings after the body
  final swing = -p.lean * 70 - p.turn * 0.8;
  final tail = Path()
    ..moveTo(55, 66)
    ..lineTo(68, 61)
    ..cubicTo(70, 74, 69 + swing * 0.5, 84, 71.4 + swing, 96)
    ..quadraticBezierTo(67 + swing, 96.6, 65.6 + swing, 99)
    ..quadraticBezierTo(62.4 + swing, 97.4, 59.4 + swing, 98.4)
    ..cubicTo(59.6 + swing * 0.5, 86, 57.4, 76, 55, 66)
    ..close();
  _shape(canvas, tail, c, shade: 1.4);
  canvas.drawPath(_curve([60.4, 68, 63.4 + swing * 0.4, 82, 63 + swing, 97]), ink);
  canvas.drawPath(_curve([65, 67, 67 + swing * 0.4, 82, 67.4 + swing, 95]), ink);

  final cowl = Path()
    ..moveTo(38.4, 45.4)
    ..cubicTo(37.4, 53, 29.4, 54.6 - up, 25.4, 60 - up)
    ..cubicTo(33, 68.4 - up, 42, 73 - up, 51, 72.6 - up)
    ..cubicTo(61, 71 - up, 70, 65.6 - up, 75.4, 59.4 - up)
    ..cubicTo(71, 54.4 - up, 62.6, 53, 61.6, 45.4)
    ..cubicTo(58, 50, 54, 51.4, 50, 51.4)
    ..cubicTo(46, 51.4, 42, 50, 38.4, 45.4)
    ..close();
  _shape(canvas, cowl, c, shade: 1.8);
  canvas.save();
  canvas.clipPath(cowl);
  _fold(canvas, c, const Offset(38, 52), Offset(56, 64 - up), 0.9);
  _fold(canvas, c, const Offset(33, 57), Offset(54, 70 - up), 0.9);
  _fold(canvas, c, const Offset(63, 52), Offset(47, 59 - up), 0.8);
  canvas.drawPath(_curve([37.6, 48.6, 46, 57.6, 60, 56]), ink);
  canvas.drawPath(_curve([35.4, 53, 46, 63.6, 64, 59 - up]), ink);
  canvas.drawPath(_curve([31, 57 - up, 44, 69, 68, 61.6 - up]), ink);
  canvas.restore();
}

// ------------------------------------------------------------------- body

void _garment(Canvas canvas, _Style s, Path body, double up, double end) {
  final far = end - 106;
  final c = s.cloth, ink = _pen(_line(c), 0.5), trim = _pen(s.trim, 0.8);
  canvas.save();
  canvas.clipPath(body);
  // folds falling from the chest
  _fold(canvas, c, const Offset(34, 76), Offset(36 - far * 0.06, end - 2), 1.4);
  _fold(canvas, c, const Offset(41, 88), Offset(42.6 - far * 0.05, end), 1.1);
  _fold(canvas, c, const Offset(66, 76), Offset(63.6 + far * 0.06, end - 2), 1.4);
  _fold(canvas, c, const Offset(58, 90), Offset(57 + far * 0.05, end), 1.1);
  canvas.translate(0, -up);
  switch (s.cut) {
    case _Cut.thobe || _Cut.jalabiya:
      canvas.drawPath(Path()..moveTo(48.2, 56)..lineTo(48.2, 84)..lineTo(50, 86.6)..lineTo(51.8, 84)..lineTo(51.8, 56), ink);
      if (s.cut == _Cut.jalabiya) canvas.drawPath(_curve([42, 53, 50, 63, 58, 53]), _pen(_line(c), 0.5));
    case _Cut.galabeya:
      canvas.drawPath(Path()..moveTo(47.4, 57)..lineTo(47.4, 76)..lineTo(50, 80)..lineTo(52.6, 76)..lineTo(52.6, 57), _pen(s.trim, 1.7));
      canvas.drawPath(Path()..moveTo(47.4, 57)..lineTo(47.4, 76)..lineTo(50, 80)..lineTo(52.6, 76)..lineTo(52.6, 57), _pen(_lit(s.trim, 0.45), 0.4));
      canvas.drawPath(_curve([42.4, 53, 50, 64, 57.6, 53]), _pen(s.trim, 1.9));
      canvas.drawLine(const Offset(50, 58), const Offset(50, 72), ink);
    case _Cut.djellaba:
      canvas.drawPath(Path()..moveTo(48, 60)..lineTo(48, end)..moveTo(52, 60)..lineTo(52, end), trim);
      canvas.drawLine(const Offset(50, 60), Offset(50, end), ink);
      for (var y = 63.0; y < end - 6; y += 2.4) {
        canvas.drawCircle(Offset(50, y), 0.55, _fill(s.trim));
      }
    case _Cut.waistcoat:
      break;
    case _Cut.abaya:
      canvas.drawPath(
          Path()
            ..moveTo(44, 56)
            ..lineTo(42 - far * 0.04, end)
            ..lineTo(58 + far * 0.04, end)
            ..lineTo(56, 56)
            ..close(),
          _fill(s.second));
      _fold(canvas, s.second, const Offset(50, 76), Offset(49, end), 1.2);
      for (final side in const [-1.0, 1.0]) {
        canvas.drawLine(Offset(50 + side * 6.8, 56), Offset(50 + side * (8.8 + far * 0.04), end), trim);
        for (var y = 72.0; y < end - 4; y += 2.6) {
          canvas.drawCircle(Offset(50 + side * (8.9 + (y - 56) * 0.04), y), 0.45, _fill(s.trim));
        }
      }
    case _Cut.embroidered:
      canvas.drawPath(Path()..moveTo(42, 62)..lineTo(42, 84)..lineTo(50, 94)..lineTo(58, 84)..lineTo(58, 62), trim);
      canvas.drawPath(Path()..moveTo(47.6, 62)..lineTo(47.6, 82)..lineTo(50, 86)..lineTo(52.4, 82)..lineTo(52.4, 62), _pen(s.trim, 0.6));
      for (var y = 74.0; y < 88; y += 3.6) {
        for (final side in const [-1.0, 1.0]) {
          if (y < 84) _diamond(canvas, Offset(50 + side * 5, y), 1.4, s.trim);
        }
      }
      _diamond(canvas, const Offset(50, 89.6), 1.6, s.trim);
    case _Cut.caftan:
      canvas.drawRect(Rect.fromLTRB(47, 60, 53, end), _fill(s.trim));
      canvas.drawLine(const Offset(50, 60), Offset(50, end), _pen(_line(s.trim), 0.6));
      for (var y = 72.0; y < end - 2; y += 2.6) {
        canvas.drawCircle(Offset(50, y), 0.75, _fill(_line(s.trim)));
        for (final side in const [-1.0, 1.0]) {
          canvas.drawPath(_curve([50 + side * 3, y - 1, 50 + side * 5.6, y, 50 + side * 3, y + 1]), _pen(s.trim, 0.6));
        }
      }
    case _Cut.kurung:
      final thread = _pen(s.trim, 0.55);
      for (var y = 75.0; y < 94; y += 5) {
        for (final side in const [-1.0, 1.0]) {
          canvas.drawPath(_curve([50, y + 3, 50 + side * 4, y + 2.6, 50 + side * 3, y - 0.6, 50 + side * 1, y - 0.4, 50 + side * 1.6, y + 1.2]), thread);
        }
      }
      canvas.drawLine(const Offset(50, 70), const Offset(50, 92), thread);
    case _Cut.vest:
      break; // the robe stays plain; the jacket goes over it
    case _Cut.kimono:
      // the collar crossing over, and the obi around the middle
      canvas.drawPath(_curve([44, 56, 49, 64, 49, 76]), _pen(_line(s.second), 1.9));
      canvas.drawPath(_curve([56, 56, 51, 64, 51, 76]), _pen(_line(s.second), 1.9));
      canvas.drawRect(Rect.fromLTRB(42.4, 76, 57.6, 82), _fill(s.trim));
      canvas.drawPath(Path()..addRect(Rect.fromLTRB(42.4, 76, 57.6, 82)), _pen(_line(s.trim), 0.6));
      canvas.drawPath(_curve([42.4, 79, 50, 80.6, 57.6, 79]), _pen(_shade(s.trim), 0.5));
    case _Cut.hanbok:
      canvas.drawRect(Rect.fromLTRB(41, 66, 59, 72), _fill(Color.lerp(s.cloth, _ink, 0.14)!));
      canvas.drawPath(Path()..addRect(Rect.fromLTRB(41, 66, 59, 72)), _pen(_line(s.cloth), 0.5));
      canvas.drawPath(_curve([50, 72, 49.4, 76, 50.6, 78]), _pen(s.trim, 1.4));
      canvas.drawCircle(const Offset(50, 79.6), 1.5, _fill(s.trim));
    case _Cut.guayabera:
      for (final side in const [-1.0, 1.0]) {
        for (final x in const [4.5, 8.5]) {
          canvas.drawLine(Offset(50 + side * x, 58), Offset(50 + side * x, end - 4), _pen(Color.lerp(c, _ink, 0.16)!, 0.7));
        }
      }
      canvas.drawLine(Offset(50, 58), Offset(50, 74), _pen(Color.lerp(c, _ink, 0.16)!, 0.6));
      for (var y = 62.0; y < 74; y += 3) {
        canvas.drawCircle(Offset(50, y), 0.6, _fill(s.trim));
      }
    case _Cut.italian:
      canvas.drawLine(Offset(50, 58), Offset(50, 80), _pen(Color.lerp(c, _ink, 0.2)!, 0.7));
      for (var y = 63.0; y < 80; y += 4.2) {
        canvas.drawCircle(Offset(50, y), 0.75, _fill(s.trim));
      }
    case _Cut.boubou:
      canvas.drawPath(Path()..moveTo(39, 58)..lineTo(41, 84)..quadraticBezierTo(50, 101, 59, 84)..lineTo(61, 58)..close(), _fill(s.second));
      canvas.drawPath(Path()..moveTo(39, 58)..lineTo(41, 84)..quadraticBezierTo(50, 101, 59, 84)..lineTo(61, 58), _pen(s.trim, 1.1));
      canvas.drawPath(Path()..moveTo(45, 58)..lineTo(46, 82)..quadraticBezierTo(50, 90, 54, 82)..lineTo(55, 58)..close(), _fill(s.cloth));
      for (var y = 74.0; y < 86; y += 3.6) {
        _diamond(canvas, Offset(50, y), 1.5, s.second);
        _diamond(canvas, Offset(43.6, y), 1, s.trim);
        _diamond(canvas, Offset(56.4, y), 1, s.trim);
      }
  }
  canvas.restore();
}

void _diamond(Canvas canvas, Offset at, double r, Color c) =>
    canvas.drawPath(Path()..addPolygon([at + Offset(0, -r), at + Offset(r, 0), at + Offset(0, r), at + Offset(-r, 0)], true), _fill(c));

/// Collars, hoods, waistcoats and shawls: over the sleeves, under the head.
void _over(Canvas canvas, CoachPose p, _Style s, double up, double waist) {
  canvas.save();
  canvas.translate(0, -up);
  final c = s.cloth;
  switch (s.cut) {
    case _Cut.thobe:
      _collar(canvas, c);
    case _Cut.djellaba:
      _shape(canvas, Path()..addPolygon(const [Offset(43, 50), Offset(50, 61), Offset(57, 50)], true), s.second, shade: 0, line: 0.45);
      _collar(canvas, s.second);
      for (final side in const [-1.0, 1.0]) {
        final hood = Path()
          ..moveTo(50 + side * 7, 49.6)
          ..cubicTo(50 + side * 12, 50, 50 + side * 18, 53, 50 + side * 19.4, 57)
          ..cubicTo(50 + side * 14, 61, 50 + side * 6, 62, 50, 67)
          ..cubicTo(50 + side * 2, 61, 50 + side * 6, 57, 50 + side * 7, 49.6)
          ..close();
        _shape(canvas, hood, c, shade: side > 0 ? 1.4 : 0.8);
        canvas.drawPath(_curve([50 + side * 9, 51.6, 50 + side * 8, 58, 50 + side * 1.6, 63.6]), _pen(_line(c), 0.45));
      }
    case _Cut.waistcoat:
      _collar(canvas, c);
      canvas.drawLine(const Offset(50, 58), const Offset(50, 80), _pen(_line(c), 0.45));
      for (final side in const [-1.0, 1.0]) {
        final half = Path()
          ..moveTo(50 + side * 6.6, 51.4)
          ..cubicTo(50 + side * 12, 55, 50 + side * 18, 56, 50 + side * 21, 58.4)
          ..cubicTo(50 + side * 18.4, 66, 50 + side * 19.4, 76, 50 + side * 21.8, 84)
          ..lineTo(50 + side * 22, waist)
          ..lineTo(50 + side * 5.4, waist)
          ..lineTo(50 + side * 5, 64)
          ..close();
        _shape(canvas, half, s.second, shade: side > 0 ? 1.8 : 0.9);
        _fold(canvas, s.second, Offset(50 + side * 14, 84), Offset(50 + side * 13, waist - 2), 1);
      }
      for (var y = 67.0; y < 98; y += 6.4) {
        canvas.drawCircle(Offset(42.6, y), 0.95, _fill(s.trim));
        canvas.drawCircle(Offset(42.6, y), 0.95, _pen(_line(s.second), 0.35));
      }
      canvas.drawLine(const Offset(59.6, 71.6), const Offset(65.4, 70.6), _pen(_line(s.second), 0.8));
    case _Cut.jalabiya:
      final swing = -p.lean * 60;
      final shawl = Path()
        ..moveTo(57.6, 53)
        ..quadraticBezierTo(64, 53.6, 68, 57.6)
        ..cubicTo(69.6, 70, 68.6 + swing * 0.5, 84, 69.6 + swing, 95)
        ..lineTo(58 + swing, 96)
        ..cubicTo(58.6 + swing * 0.5, 82, 57.4, 66, 57.6, 53)
        ..close();
      _shape(canvas, shawl, s.second, shade: 1.3);
      canvas.drawPath(_curve([61.4, 55, 62.6, 74, 61.8 + swing, 95]), _pen(_line(s.second), 0.4));
      canvas.drawPath(_curve([65, 57, 66, 76, 65.8 + swing, 95]), _pen(_line(s.second), 0.4));
      canvas.drawLine(Offset(58.2 + swing, 91.6), Offset(69.4 + swing, 90.8), _pen(s.trim, 1.2));
    case _Cut.vest:
      // the jacket over the robe, closed with one row of buttons
      for (final side in const [-1.0, 1.0]) {
        final half = Path()
          ..moveTo(50 + side * 5.4, 51.4)
          ..cubicTo(50 + side * 12, 55, 50 + side * 16.6, 57, 50 + side * 17.8, 60)
          ..cubicTo(50 + side * 16.4, 68, 50 + side * 16.8, 78, 50 + side * 18, 86)
          ..lineTo(50 + side * 5.4, 88.6)
          ..lineTo(50 + side * 5.4, 64)
          ..close();
        _shape(canvas, half, s.second, shade: side > 0 ? 1.8 : 0.9);
        _fold(canvas, s.second, Offset(50 + side * 12, 74), Offset(50 + side * 11, 88), 1);
      }
      canvas.drawLine(const Offset(50, 62), const Offset(50, 88), _pen(_line(s.second), 0.5));
      for (var y = 66.0; y < 88; y += 5.5) {
        canvas.drawCircle(Offset(50, y), 0.85, _fill(s.trim));
      }
      canvas.drawPath(_curve([44.6, 51.6, 50, 58.6, 55.4, 51.6]), _pen(_line(s.second), 0.6));
    case _Cut.kimono:
      // the haori, hanging open over the crossing collar and the obi
      final swing = -p.lean * 50;
      for (final side in const [-1.0, 1.0]) {
        final half = Path()
          ..moveTo(50 + side * 8, 52)
          ..cubicTo(50 + side * 13.4, 55.4, 50 + side * 17.4, 57, 50 + side * 19, 60)
          ..cubicTo(50 + side * 17.8, 70, 50 + side * 18.2, 78, 50 + side * 19, 86 + swing * 0.2)
          ..lineTo(50 + side * 8.6, 87 + swing * 0.2)
          ..close();
        _shape(canvas, half, s.second, shade: side > 0 ? 1.6 : 0.9);
        canvas.drawPath(_curve([50 + side * 14, 58, 50 + side * 14.4, 72, 50 + side * 15, 86]), _pen(_line(s.second), 0.4));
      }
    case _Cut.hanbok:
      // the jeogori: a short jacket tied with the otgoreum
      for (final side in const [-1.0, 1.0]) {
        final half = Path()
          ..moveTo(50 + side * 5, 51)
          ..cubicTo(50 + side * 11, 53.4, 50 + side * 16, 54.6, 50 + side * 19, 56)
          ..cubicTo(50 + side * 18.4, 62, 50 + side * 18, 67, 50 + side * 17.6, 71)
          ..lineTo(50 + side * 6.4, 70)
          ..lineTo(50 + side * 5.4, 62)
          ..close();
        _shape(canvas, half, s.cloth, shade: side > 0 ? 1.7 : 0.9);
      }
      canvas.drawPath(_curve([45, 51.6, 49.4, 60, 48.8, 70]), _pen(_line(s.second), 1.5));
      canvas.drawPath(_curve([55, 51.6, 50.6, 60, 51.2, 70]), _pen(_line(s.second), 1.5));
      canvas.drawPath(_curve([48.6, 68, 50, 76, 51.6, 68]), _pen(s.trim, 1.5));
      canvas.drawLine(const Offset(50, 76), const Offset(52.6, 80), _pen(s.trim, 1.5));
      canvas.drawCircle(const Offset(53.4, 81.4), 1.4, _fill(s.trim));
    case _:
      break;
  }
  if (s.head == _Wear.shemagh || s.head == _Wear.ghutra) {
    // one end thrown over the shoulder in front
    final swing = -p.lean * 70 - p.turn * 0.8;
    final end = Path()
      ..moveTo(60, 50)
      ..cubicTo(66, 54, 72, 58, 74.6, 63)
      ..cubicTo(73, 74, 70 + swing * 0.5, 84, 65.4 + swing, 92)
      ..cubicTo(62.6 + swing * 0.5, 80, 59, 66, 60, 50)
      ..close();
    _checked(canvas, end, s);
  }
  canvas.restore();
}

void _collar(Canvas canvas, Color c) => _shape(
    canvas,
    Path()
      ..moveTo(43, 49.4)
      ..quadraticBezierTo(50, 56.6, 57, 49.4)
      ..lineTo(57.8, 53.4)
      ..quadraticBezierTo(50.6, 60.6, 50.4, 60)
      ..lineTo(49.6, 60)
      ..quadraticBezierTo(49, 60.4, 42.2, 53.4)
      ..close(),
    c,
    shade: 0.7,
    line: 0.5);

/// Where the feet stand, and the floor under someone sitting.
const _floor = 150.0, _seat = 116.0;

const _leather = Color(0xFF8A5A3B);

/// A shoe seen from the front, turned out a little.
void _shoe(Canvas canvas, Offset at, double side, Color c, Color leg) {
  canvas.drawPath(Path()..addRect(Rect.fromLTRB(at.dx - 3.4, at.dy - 14, at.dx + 3.4, at.dy - 3)), _fill(leg));
  final shoe = Path()
    ..moveTo(at.dx - 4.4, at.dy - 4.4)
    ..quadraticBezierTo(at.dx, at.dy - 7.6, at.dx + 4.4, at.dy - 4.4)
    ..cubicTo(at.dx + 5.6 + side * 2.4, at.dy - 2.4, at.dx + 5 + side * 2.4, at.dy + 0.6, at.dx + side * 1.6, at.dy + 0.8)
    ..cubicTo(at.dx - 5 + side * 2.4, at.dy + 0.6, at.dx - 5.6 + side * 2.4, at.dy - 2.4, at.dx - 4.4, at.dy - 4.4)
    ..close();
  _shape(canvas, shoe, c, shade: 0.8, line: 0.55);
  canvas.drawPath(_curve([at.dx - 3.6, at.dy - 3.6, at.dx + side * 0.8, at.dy - 1.6, at.dx + 3.8, at.dy - 3.6]), _pen(_line(c), 0.5));
}

/// Sitting on a chair: its back behind, the robe over the knees, the feet down
/// on the floor, and the seat under it all.
void _onChair(Canvas canvas, _Style s, bool ownChair) {
  const wood = Color(0xFFB07A4A);
  if (ownChair) {
    final back = RRect.fromRectAndCorners(const Rect.fromLTRB(17, 34, 83, 112), topLeft: const Radius.circular(14), topRight: const Radius.circular(14));
    _shape(canvas, Path()..addRRect(back), wood, shade: 1.2, line: 0.7);
    for (final x in const [27.0, 73.0]) {
      _shape(canvas, Path()..addRect(Rect.fromLTRB(x - 2.2, 118, x + 2.2, 148)), _shade(wood), shade: 0.6, line: 0.6);
    }
  }
  final c = s.cut == _Cut.waistcoat ? _shade(s.cloth) : s.cloth;
  for (final side in const [-1.0, 1.0]) {
    _shoe(canvas, Offset(50 + side * 10, 147), side, _leather, s.skin);
    final shin = Path()
      ..moveTo(50 + side * 2, 116)
      ..lineTo(50 + side * 22, 116)
      ..quadraticBezierTo(50 + side * 20, 128, 50 + side * 16.5, 139)
      ..quadraticBezierTo(50 + side * 10, 141, 50 + side * 3.5, 139)
      ..close();
    _shape(canvas, shin, c, shade: side > 0 ? 1.6 : 1.1);
  }
  if (ownChair) {
    final seat = RRect.fromRectAndRadius(const Rect.fromLTRB(20, 111, 80, 119), const Radius.circular(3));
    _shape(canvas, Path()..addRRect(seat), wood, shade: 0.9, line: 0.7);
  }
  // the knees, the robe pulled over them
  final lap = Path()
    ..moveTo(26, 106)
    ..quadraticBezierTo(24, 117, 30, 119)
    ..lineTo(70, 119)
    ..quadraticBezierTo(76, 117, 74, 106)
    ..close();
  _shape(canvas, lap, c, shade: 1.3);
  _fold(canvas, c, const Offset(50, 108), const Offset(50, 118.4), 0.9);
}

/// Legs crossed on the floor, under the robe.
void _lap(Canvas canvas, _Style s) {
  final c = s.trousers ? _shade(s.legColor) : s.cloth;
  for (final side in const [1.0, -1.0]) {
    final toe = Path()..addOval(Rect.fromCenter(center: Offset(50 - side * 15, 113.4), width: 15, height: 6.4));
    _shape(canvas, toe, _leather, shade: 0.7, line: 0.5);
    final leg = Path()
      ..moveTo(50 + side * 21, 90)
      ..cubicTo(50 + side * 32, 93, 50 + side * 43, 103, 50 + side * 39, 111)
      ..cubicTo(50 + side * 34, 117, 50 + side * 12, 115.6, 50 - side * 10, 113.6)
      ..cubicTo(50 - side * 13, 108, 50 - side * 6, 101, 50 + side * 2, 99)
      ..close();
    _shape(canvas, leg, c, shade: side > 0 ? 1.8 : 1.2);
    _fold(canvas, c, Offset(50 + side * 33, 101), Offset(50 + side * 14, 110.6), 1);
    _fold(canvas, c, Offset(50 + side * 24, 97), Offset(50 + side * 8, 105.6), 0.8);
  }
}

/// Draws the coach in [p]: from the waist up, or [full], standing or sitting on
/// the floor at 95.
void paintCoach(Canvas canvas, CoachPose p, CoachLook look, {required bool her, bool full = false, bool ownChair = true}) {
  final s = _Style(look, her);
  if (full && p.side != null) return _paintSide(canvas, p, p.side!, s);
  final up = p.breath * 0.7;
  final broad = look.build + (s.kid ? -1.2 : 0.0);
  final sx = (her ? 17.6 : 20.4) + broad * 1.8; // half the shoulders
  final sy = (her ? 64.2 : 64) - up;

  canvas.save();
  final stands = full && !p.sits;
  if (full) {
    final off = (1 - p.hop * 0.05).clamp(0.5, 1.0);
    canvas.drawOval(Rect.fromCenter(center: Offset(50, p.chair ? 113 : 95), width: (p.sits ? 54 : 34) * off, height: 5 * off), _fill(const Color(0xFF3A2E3C).withValues(alpha: 0.16)));
    canvas.translate(50, 95 - p.hop * 0.59);
    canvas.scale(0.59);
    canvas.rotate(p.lean);
    canvas.scale(s.tall);
    canvas.translate(-50, p.sits ? -_seat : -_floor);
  } else {
    canvas.translate(50, 107 - p.hop);
    canvas.rotate(p.lean);
    canvas.scale(s.tall);
    canvas.translate(-50, -104);
  }

  if (full && p.chair) _onChair(canvas, s, ownChair);

  final trousers = s.trousers;
  final hem = trousers ? 126.0 : (her ? 144.5 : 141.5);
  final feet = [const Offset(41.5, _floor) + p.leftFoot, const Offset(58.5, _floor) + p.rightFoot];
  if (stands) {
    final leg = trousers ? s.legColor : (her ? _shade(s.cloth) : const Color(0xFFF1ECE2));
    for (final (i, side) in const [(0, -1.0), (1, 1.0)]) {
      if (trousers) {
        final f = feet[i];
        _shoe(canvas, f, side, _leather, s.skin);
        _shape(
            canvas,
            Path()
              ..moveTo(50 + side * 1, 112)
              ..lineTo(50 + side * 21, 112)
              ..quadraticBezierTo(f.dx + side * 11, (112 + f.dy) / 2, f.dx + side * 5.4, f.dy - 7)
              ..lineTo(f.dx - side * 5, f.dy - 7)
              ..close(),
            leg,
            shade: 1.2);
      } else {
        _shoe(canvas, feet[i], side, her ? _shade(s.headCloth) : _leather, leg);
      }
    }
  }

  final plaits = s.head == _Wear.plaits;
  if (!her || plaits) {
    final neck = Path()
      ..moveTo(44.2, 40)
      ..lineTo(43.8, 54)
      ..quadraticBezierTo(50, 62.6, 56.2, 54)
      ..lineTo(55.8, 40)
      ..close();
    canvas.drawPath(neck, _fill(_shade(s.skin)));
    canvas.drawPath(neck, _pen(_line(s.skin), 0.5));
  }

  final t = sx + (her ? 5.4 : 6.2) + broad * 0.6, belly = look.build * 2.6;
  final half = t - 3.6 + belly; // the hips
  final body = Path()
    ..moveTo(43, 52.6 - up)
    ..cubicTo(38, 55.6 - up, 50 - sx - 2, 55.6 - up, 50 - t + 0.6, 61.6 - up)
    ..cubicTo(50 - t + 0.8 - belly * 0.4, 74, 50 - t + 3.2 - belly * 1.6, 88, 50 - (stands ? half : t - 0.4 + belly), 106);
  if (stands) {
    // the hem swings with the feet
    final flare = (s.wide ? 5.5 : 2.5) + (her ? 1.5 : 0), l = feet[0], r = feet[1];
    final from = Offset(math.min(50 - half - flare * 0.4, l.dx - 7 - flare), hem + (l.dy - _floor) * 0.55);
    final to = Offset(math.max(50 + half + flare * 0.4, r.dx + 7 + flare), hem + (r.dy - _floor) * 0.55);
    final low = math.max(from.dy, to.dy) + 1.6;
    body
      ..quadraticBezierTo(50 - half - 0.6, 124, from.dx, from.dy)
      ..quadraticBezierTo((from.dx + 50) / 2, low + 0.8, 50 + p.lean * 40, low - 0.6)
      ..quadraticBezierTo((to.dx + 50) / 2, low + 0.8, to.dx, to.dy)
      ..quadraticBezierTo(50 + half + 0.6, 124, 50 + half, 106);
  } else {
    body.lineTo(50 + t - 0.4 + belly, 106);
  }
  body
    ..cubicTo(50 + t - 3.2 + belly * 1.6, 88, 50 + t - 0.8 + belly * 0.4, 74, 50 + t - 0.6, 61.6 - up)
    ..cubicTo(50 + sx + 2, 55.6 - up, 62, 55.6 - up, 57, 52.6 - up)
    ..quadraticBezierTo(50, 62 - up, 43, 52.6 - up)
    ..close();
  _shape(canvas, body, s.cloth, shade: 2);
  _garment(canvas, s, body, up, stands ? hem + 3 : 106);
  if (full && p.sits && !p.chair) _lap(canvas, s);

  _Arm arm(bool right) {
    final from = Offset(50 + (right ? sx : -sx), sy);
    final w = right ? p.right : p.left;
    final e = (right ? p.rightElbow : p.leftElbow) ?? elbowFor(from, w, right ? -1 : 1);
    final thick = broad * 0.7;
    return _Arm(from, e, w, (her ? 6.2 : 7) + thick, (s.wide ? 6 : 5.5) + thick, (s.wide ? 5.4 : 3.9) + thick * 0.4);
  }

  final first = arm(!p.rightOver), second = arm(p.rightOver);
  first.paint(canvas, s);
  second.paint(canvas, s);
  _over(canvas, p, s, up, full ? (p.sits ? 98 : 103) : 108);
  if (her && !plaits) _womanWrap(canvas, p, s, up);

  canvas.save();
  canvas.translate(0, -up + p.nod * 0.6);
  canvas.translate(50, 52);
  canvas.rotate(p.tilt);
  final big = s.headSize * (full ? 1.12 : 1); // dearer still on a small body
  canvas.scale(big * (1 + look.build * 0.05), big);
  canvas.translate(-50, look.age == CoachAge.elder ? -51.2 : -52);
  her && !plaits ? _womanHead(canvas, p, s) : _manHead(canvas, p, s);
  canvas.restore();

  // forearms and hands come before whatever hangs from the neck
  void front(bool right, _Arm a) {
    _hand(canvas, a.w, right ? p.rightHand : p.leftHand, right ? p.rightShape : p.leftShape, s.skin, right ? -1 : 1);
    canvas.save();
    canvas.clipPath(a.front);
    a.paint(canvas, s);
    canvas.restore();
  }

  if (p.held.behind) paintHeld(canvas, p);
  front(!p.rightOver, first);
  final last = p.held == Held.laptop; // the lid stands in front of both hands
  if (!p.held.behind && !last) paintHeld(canvas, p);
  front(p.rightOver, second);
  if (last) paintHeld(canvas, p);
  canvas.restore();
}
