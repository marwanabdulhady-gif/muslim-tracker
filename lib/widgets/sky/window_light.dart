import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/day_light.dart';
import '../../providers/theme_mode_provider.dart';
import '../../theme/app_palette.dart';

/// Light from a window lying across the open page. It crosses the page as the
/// sun moves; after dark there's the glow of a lamp instead. Never strong
/// enough to get in the way of reading.
class WindowLight extends ConsumerWidget {
  const WindowLight({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(paperLookProvider) != PaperLook.day) return const SizedBox.shrink();
    final light = ref.watch(dayLightProvider);
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(size: Size.infinite, painter: _WindowPainter(light, context.isDark)),
      ),
    );
  }
}

class _WindowPainter extends CustomPainter {
  final DayLight light;
  final bool dark;
  _WindowPainter(this.light, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final sun = light.sun;
    if (sun == null) {
      final c = Offset(size.width * 0.5, size.height * 0.1);
      final glow = const Color(0xFFFFC46B).withValues(alpha: dark ? 0.1 : 0.12);
      canvas.drawRect(
        rect,
        Paint()
          ..shader = RadialGradient(colors: [glow, glow.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: c, radius: size.height * 0.62)),
      );
      return;
    }
    // Four panes, leaning away from the sun: long at the ends of the day,
    // short at noon.
    final side = sun - 0.5; // -0.5 morning … 0.5 before Maghrib
    final lean = side * size.width * 1.1;
    final top = size.height * 0.3, tall = size.height * (0.4 + side.abs() * 0.35);
    final wide = size.width * 0.72, left = size.width * (0.14 - side * 0.5) - lean / 2;
    final panes = Path();
    const bar = 0.035;
    for (var c = 0; c < 2; c++) {
      for (var r = 0; r < 2; r++) {
        Offset at(double x, double y) => Offset(left + wide * x + lean * y, top + tall * y);
        final x0 = c * (0.5 + bar / 2), x1 = x0 + 0.5 - bar / 2;
        final y0 = r * (0.5 + bar / 2), y1 = y0 + 0.5 - bar / 2;
        panes.addPolygon([at(x0, y0), at(x1, y0), at(x1, y1), at(x0, y1)], true);
      }
    }
    final edge = (side.abs() * 2).clamp(0.0, 1.0);
    // Shade around the panes, softest at noon, then the light itself.
    // The shade is drawn with the panes left out of it: cut out of a layer by a
    // blurred shape instead, some phones clear the whole box around it.
    canvas.drawPath(
      Path.from(panes)
        ..fillType = PathFillType.evenOdd
        ..addRect(rect.inflate(40)),
      Paint()
        ..color = const Color(0xFF5B6A94).withValues(alpha: 0.035 + 0.02 * edge)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
    canvas.drawPath(
      panes,
      Paint()
        ..color = Color.lerp(const Color(0xFFFFF3B8), const Color(0xFFFFC070), edge)!.withValues(alpha: 0.1 + 0.05 * edge)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
    );
  }

  @override
  bool shouldRepaint(_WindowPainter old) => old.light != light || old.dark != dark;
}
