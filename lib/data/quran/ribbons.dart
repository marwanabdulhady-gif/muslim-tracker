import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// The mushaf's sewn ribbons: four, each in its own colour, each left on one
/// page to come back to. Where the reader stopped is kept on its own.
const ribbonColors = [Color(0xFF2E7D5B), Color(0xFFB23A3A), Color(0xFF2F5E9E), Color(0xFFC99A2E)];
const ribbonNames = ['ribbonGreen', 'ribbonRed', 'ribbonBlue', 'ribbonGold'];

/// Which page each ribbon is on, by its colour.
class RibbonsNotifier extends StateNotifier<Map<int, int>> {
  RibbonsNotifier() : super(_load());

  static Map<int, int> _load() {
    final kept = Hive.box('settings').get('mushafRibbons');
    if (kept is! Map) return const {};
    return {for (final e in kept.entries) if (int.tryParse('${e.key}') case final k? when k >= 0 && k < ribbonColors.length) k: e.value as int};
  }

  void _save() => Hive.box('settings').put('mushafRibbons', {for (final e in state.entries) '${e.key}': e.value});

  void place(int colour, int page) {
    state = {...state, colour: page};
    _save();
  }

  void lift(int colour) {
    state = {...state}..remove(colour);
    _save();
  }
}

final ribbonsProvider = StateNotifierProvider<RibbonsNotifier, Map<int, int>>((ref) => RibbonsNotifier());

/// A ribbon of cloth, sewn in at the top and cut in a V at its end, with its
/// stitches showing.
class RibbonPainter extends CustomPainter {
  final Color colour;
  const RibbonPainter(this.colour);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, notch = w * 0.55;
    final cloth = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, h)
      ..lineTo(w / 2, h - notch)
      ..lineTo(0, h)
      ..close();
    canvas.drawPath(cloth.shift(const Offset(1.2, 1.5)), Paint()..color = const Color(0x33000000));
    canvas.drawPath(cloth, Paint()..color = colour);
    // a soft sheen down one side, and the woven edges
    canvas.drawRect(Rect.fromLTWH(w * 0.18, 0, w * 0.16, h - notch * 0.6), Paint()..color = Colors.white.withValues(alpha: 0.14));
    final edge = Paint()
      ..color = Color.lerp(colour, Colors.black, 0.3)!
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9;
    canvas.drawPath(cloth, edge);
    // the stitches where it is sewn in, and down its middle
    final stitch = Paint()
      ..color = const Color(0xFFFFF3D6).withValues(alpha: 0.85)
      ..strokeWidth = 0.9
      ..strokeCap = StrokeCap.round;
    for (var x = w * 0.15; x < w * 0.9; x += w * 0.22) {
      canvas.drawLine(Offset(x, h * 0.04), Offset(x + w * 0.1, h * 0.04), stitch);
    }
    for (var y = h * 0.1; y < h - notch - 2; y += 5) {
      canvas.drawLine(Offset(w / 2, y), Offset(w / 2, y + 2.4), stitch);
    }
  }

  @override
  bool shouldRepaint(RibbonPainter old) => old.colour != colour;
}

extension RibbonOn on SizedBox {
  /// This box, filled with a ribbon in [colour].
  Widget withRibbon(Color colour) => SizedBox(width: width, height: height, child: CustomPaint(painter: RibbonPainter(colour)));
}
