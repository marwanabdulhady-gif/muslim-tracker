import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'base.dart';
import 'pack_icons.dart' show onLight, placed, plate;

/// Crayon colours of the books; a surah always has the same one.
const bookColors = [Color(0xFF3F8F6B), Color(0xFFD9822F), Color(0xFF5B86BD), Color(0xFFC75D6B), Color(0xFF7C6BB0), Color(0xFFD49A3A), Color(0xFF4F9C95)];

Color bookColor(int surah) => bookColors[surah % bookColors.length];

/// Surahs known by heart: three books standing, the last one leaning.
void booksPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  (canvas, c) = onLight(canvas, c);
  plate(canvas, c);
  void book(double w, double h, Color fill) {
    final r = RRect.fromRectAndRadius(Rect.fromLTRB(0, -h, w, 0), const Radius.circular(2.6));
    canvas.drawRRect(r, fillP(fill));
    canvas.drawRRect(r, strokeP(c.ink, 2.4));
    for (final y in [h - 8, h - 12, 10.0]) {
      canvas.drawLine(Offset(3, -y), Offset(w - 3, -y), strokeP(const Color(0xFFF2D58A), 2));
    }
    _rosette(canvas, Offset(w / 2, -h / 2), math.min(w, 14) * 0.3, const Color(0xFFF2D58A));
  }

  placed(canvas, const Offset(20, 82), 0, () => book(17, 54, bookColors[0]));
  placed(canvas, const Offset(38, 82), 0, () => book(15, 46, bookColors[1]));
  placed(canvas, Offset(60, 82), -0.2 + 0.05 * wave(t, 1) + 0.2 * done, () => book(17, 52, bookColors[2]));
  final plank = RRect.fromRectAndRadius(const Rect.fromLTRB(12, 82, 90, 89), const Radius.circular(2));
  canvas.drawRRect(plank, fillP(const Color(0xFFB98350)));
  canvas.drawRRect(plank, strokeP(c.ink, 2.2));
  doneSparkles(canvas, done, c.accent);
}

void _rosette(Canvas canvas, Offset at, double r, Color color) {
  for (var i = 0; i < 2; i++) {
    placed(canvas, at, i * math.pi / 4, () => canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: r * 2, height: r * 2), fillP(color)));
  }
}

/// The spine of one surah's book. The firmer it is, the richer its colour.
class SpinePainter extends CustomPainter {
  final Color color;
  final double strength, learned; // both 0 to 1
  const SpinePainter(this.color, this.strength, this.learned);

  @override
  void paint(Canvas canvas, Size size) {
    const ink = Color(0xFF1F2A44), cream = Color(0xFFFFF6E6);
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(4));
    canvas.drawRRect(r, fillP(cream));
    canvas.save();
    canvas.clipRRect(r);
    // coloured from the foot up, as far as it's learned
    final top = size.height * (1 - learned), fill = Color.lerp(cream, color, 0.34 + 0.56 * strength)!;
    canvas.drawRect(Rect.fromLTRB(0, top, size.width, size.height), fillP(fill));
    final wax = strokeP(Color.lerp(fill, color, 0.55)!.withValues(alpha: 0.5), 1.6);
    for (var y = top - size.width; y < size.height; y += 6) {
      canvas.drawLine(Offset(0, math.max(top, y + size.width * 0.7)), Offset(size.width, math.max(top, y)), wax);
    }
    canvas.restore();
    final gold = strokeP(const Color(0xFFD9A83E), 2.2);
    for (final y in [7.0, 11.0, size.height - 11, size.height - 7]) {
      canvas.drawLine(Offset(4, y), Offset(size.width - 4, y), gold);
    }
    canvas.drawRRect(r, strokeP(ink, 2));
  }

  @override
  bool shouldRepaint(SpinePainter old) => old.color != color || old.strength != strength || old.learned != learned;
}

/// The surah being learned, a mark for each verse: filled once it's known,
/// ringed in gold when it's today's.
class VersesPainter extends CustomPainter {
  final int verses;
  final double Function(int verse) strength; // below 0: not known yet
  final (int, int)? today;
  final Color color, ink;
  final TextStyle number;
  final TextDirection way;
  const VersesPainter({required this.verses, required this.strength, required this.today, required this.color, required this.ink, required this.number, required this.way});

  static double cell(int verses) => verses <= 60 ? 38 : (verses <= 130 ? 26 : 18);

  static double heightFor(int verses, double width) => (verses / (width / cell(verses)).floor()).ceil() * cell(verses);

  @override
  void paint(Canvas canvas, Size size) {
    final c = cell(verses), across = (size.width / c).floor(), start = (size.width - across * c) / 2;
    for (var v = 1; v <= verses; v++) {
      final col = (v - 1) % across, x = start + (col + 0.5) * c;
      final at = Offset(way == TextDirection.rtl ? size.width - x : x, ((v - 1) ~/ across + 0.5) * c), r = c * 0.36;
      final firm = strength(v), now = today != null && v >= today!.$1 && v <= today!.$2;
      final petals = Path();
      for (var i = 0; i <= 48; i++) {
        final a = i / 48 * math.pi * 2, far = r * (1 + 0.09 * math.cos(a * 8));
        final p = at + Offset(math.cos(a), math.sin(a)) * far;
        i == 0 ? petals.moveTo(p.dx, p.dy) : petals.lineTo(p.dx, p.dy);
      }
      final fill = firm >= 0 ? Color.lerp(const Color(0xFFFFF6E6), color, 0.45 + 0.5 * firm)! : (now ? const Color(0xFFFBE3A6) : null);
      if (fill != null) canvas.drawPath(petals, fillP(fill));
      canvas.drawPath(petals, strokeP(now ? const Color(0xFFD49A3A) : ink.withValues(alpha: firm >= 0 ? 0.75 : 0.28), now ? 2.8 : (c > 20 ? 1.6 : 1.1)));
      if (c < 26) continue;
      final text = TextPainter(
        text: TextSpan(text: '$v', style: number.copyWith(fontSize: c * 0.34, height: 1, color: fill == null ? ink.withValues(alpha: 0.55) : const Color(0xFF1F2A44))),
        textDirection: TextDirection.ltr,
      )..layout();
      text.paint(canvas, at - Offset(text.width / 2, text.height / 2));
      text.dispose();
    }
  }

  @override
  bool shouldRepaint(VersesPainter old) => true;
}
