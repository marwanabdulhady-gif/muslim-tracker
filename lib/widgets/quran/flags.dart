import 'dart:math' as math;

import 'package:flutter/material.dart';

/// A small cloth flag on a stick, drawn by hand, for the country a reader
/// chose to show. A country it can't draw shows its two letters instead.
class HandFlag extends StatelessWidget {
  final String country; // ISO code, like EG
  final double size; // the cloth's width
  final double wave; // 0 to 1, how the cloth moves
  final double? tall; // the pole's height; the cloth flies at its top
  const HandFlag(this.country, {super.key, this.size = 16, this.wave = 0, this.tall});

  @override
  Widget build(BuildContext context) => SizedBox(width: size + 3, height: tall ?? size * 1.45, child: CustomPaint(painter: _FlagPainter(country.toUpperCase(), wave)));
}

typedef _Bands = ({bool across, List<Color> colours});

const _red = Color(0xFFC8342C), _green = Color(0xFF1F7A45), _white = Color(0xFFF8F4EA), _black = Color(0xFF2A2522), _gold = Color(0xFFD9A62E), _blue = Color(0xFF26408B);

const Map<String, _Bands> _bands = {
  'EG': (across: true, colours: [_red, _white, _black]),
  'SA': (across: true, colours: [_green]),
  'ID': (across: true, colours: [_red, _white]),
  'TR': (across: true, colours: [_red]),
  'PK': (across: false, colours: [_white, _green, _green, _green]),
  'MA': (across: true, colours: [_red]),
  'NG': (across: false, colours: [_green, _white, _green]),
  'AE': (across: true, colours: [_green, _white, _black]),
  'JO': (across: true, colours: [_black, _white, _green]),
  'SD': (across: true, colours: [_red, _white, _black]),
  'IQ': (across: true, colours: [_red, _white, _black]),
  'KW': (across: true, colours: [_green, _white, _red]),
  'DZ': (across: false, colours: [_green, _white]),
  'BD': (across: true, colours: [_green]),
  'MY': (across: true, colours: [_red, _white, _red, _white, _red, _white]),
  'FR': (across: false, colours: [_blue, _white, _red]),
  'DE': (across: true, colours: [_black, _red, _gold]),
  'GB': (across: true, colours: [_blue]),
  'US': (across: true, colours: [_red, _white, _red, _white, _red, _white, _red]),
  'PS': (across: true, colours: [_black, _white, _green]),
  'YE': (across: true, colours: [_red, _white, _black]),
  'LY': (across: true, colours: [_red, _black, _black, _green]),
  'TN': (across: true, colours: [_red]),
  'QA': (across: false, colours: [_white, Color(0xFF8A1538), Color(0xFF8A1538), Color(0xFF8A1538)]),
};

class _FlagPainter extends CustomPainter {
  final String code;
  final double wave;
  const _FlagPainter(this.code, this.wave);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width - 3, h = w * 0.66;
    const ink = Color(0xFF3B2A22);
    // the stick
    canvas.drawLine(const Offset(1.2, 0), Offset(1.2, size.height), Paint()
      ..color = const Color(0xFF8A5B38)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round);
    // the cloth, with a gentle wave in it
    Path cloth(double x0, double x1) {
      final p = Path();
      double y(double x) => math.sin((x / w + wave) * math.pi * 2) * h * 0.06;
      p.moveTo(3 + x0, y(x0));
      for (var x = x0; x <= x1; x += 1) {
        p.lineTo(3 + x, y(x));
      }
      for (var x = x1; x >= x0; x -= 1) {
        p.lineTo(3 + x, h + y(x));
      }
      return p..close();
    }

    final whole = cloth(0, w);
    canvas.save();
    canvas.clipPath(whole);
    final b = _bands[code];
    if (b == null) {
      canvas.drawPath(whole, Paint()..color = _white);
      final t = TextPainter(text: TextSpan(text: code, style: TextStyle(fontSize: h * 0.55, color: ink, fontWeight: FontWeight.w700)), textDirection: TextDirection.ltr)..layout();
      t.paint(canvas, Offset(3 + (w - t.width) / 2, (h - t.height) / 2));
    } else {
      final n = b.colours.length;
      for (var i = 0; i < n; i++) {
        final r = b.across ? Rect.fromLTWH(0, h * i / n - 2, size.width + 4, h / n + 4) : Rect.fromLTWH(3 + w * i / n, -3, w / n + 0.5, h + 6);
        canvas.drawRect(r, Paint()..color = b.colours[i]);
      }
      _mark(canvas, w, h);
    }
    canvas.restore();
    canvas.drawPath(whole, Paint()
      ..color = ink.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8);
  }

  void _mark(Canvas canvas, double w, double h) {
    final mid = Offset(3 + w / 2, h / 2);
    void crescent(Offset at, double r, Color on, Color under) {
      canvas.drawCircle(at, r, Paint()..color = on);
      canvas.drawCircle(at + Offset(r * 0.38, 0), r * 0.8, Paint()..color = under);
    }

    void star(Offset at, double r, Color c) {
      final p = Path();
      for (var i = 0; i < 10; i++) {
        final a = -math.pi / 2 + i * math.pi / 5, rr = i.isEven ? r : r * 0.45;
        final q = at + Offset(math.cos(a) * rr, math.sin(a) * rr);
        i == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
      }
      canvas.drawPath(p..close(), Paint()..color = c);
    }

    switch (code) {
      case 'EG':
        canvas.drawCircle(mid, h * 0.12, Paint()..color = _gold);
      case 'SA':
        // a line of writing and a sword, in white
        final wht = Paint()
          ..color = _white
          ..strokeWidth = h * 0.08
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(3 + w * 0.22, h * 0.4), Offset(3 + w * 0.78, h * 0.4), wht);
        canvas.drawLine(Offset(3 + w * 0.28, h * 0.66), Offset(3 + w * 0.72, h * 0.66), wht..strokeWidth = h * 0.05);
      case 'TR' || 'TN':
        crescent(mid - Offset(w * 0.06, 0), h * 0.26, _white, _red);
        star(mid + Offset(w * 0.16, 0), h * 0.12, _white);
      case 'PK':
        crescent(Offset(3 + w * 0.6, h / 2), h * 0.24, _white, _green);
        star(Offset(3 + w * 0.72, h * 0.38), h * 0.09, _white);
      case 'DZ':
        crescent(mid, h * 0.25, _red, _white);
        star(mid + Offset(w * 0.1, 0), h * 0.1, _red);
      case 'MA':
        star(mid, h * 0.24, _green);
      case 'BD':
        canvas.drawCircle(Offset(3 + w * 0.45, h / 2), h * 0.26, Paint()..color = _red);
      case 'MY':
        canvas.drawRect(Rect.fromLTWH(3, 0, w * 0.5, h * 0.55), Paint()..color = _blue);
        crescent(Offset(3 + w * 0.2, h * 0.27), h * 0.17, _gold, _blue);
      case 'US':
        canvas.drawRect(Rect.fromLTWH(3, 0, w * 0.45, h * 0.55), Paint()..color = _blue);
      case 'GB':
        final diag = Paint()
          ..color = _white
          ..strokeWidth = h * 0.2;
        canvas.drawLine(const Offset(3, 0), Offset(3 + w, h), diag);
        canvas.drawLine(Offset(3, h), Offset(3 + w, 0), diag);
        diag
          ..color = _red
          ..strokeWidth = h * 0.07;
        canvas.drawLine(const Offset(3, 0), Offset(3 + w, h), diag);
        canvas.drawLine(Offset(3, h), Offset(3 + w, 0), diag);
        final wide = Paint()
          ..color = _white
          ..strokeWidth = h * 0.3;
        canvas.drawLine(Offset(3, h / 2), Offset(3 + w, h / 2), wide);
        canvas.drawLine(Offset(3 + w / 2, 0), Offset(3 + w / 2, h), wide);
        final red = Paint()
          ..color = _red
          ..strokeWidth = h * 0.16;
        canvas.drawLine(Offset(3, h / 2), Offset(3 + w, h / 2), red);
        canvas.drawLine(Offset(3 + w / 2, 0), Offset(3 + w / 2, h), red);
      case 'AE' || 'JO' || 'PS' || 'SD' || 'KW':
        canvas.drawPath(Path()..addPolygon([const Offset(3, 0), Offset(3 + w * 0.3, h / 2), Offset(3, h)], true), Paint()..color = _red);
        if (code == 'JO') star(Offset(3 + w * 0.1, h / 2), h * 0.08, _white);
      case 'IQ' || 'YE':
        if (code == 'IQ') canvas.drawLine(Offset(3 + w * 0.32, h / 2), Offset(3 + w * 0.68, h / 2), Paint()..color = _green..strokeWidth = h * 0.08);
      case 'LY':
        crescent(mid, h * 0.15, _white, _black);
      case 'QA' || 'NG' || 'FR' || 'DE' || 'ID':
        break;
    }
  }

  @override
  bool shouldRepaint(_FlagPainter old) => old.code != code || old.wave != wave;
}
