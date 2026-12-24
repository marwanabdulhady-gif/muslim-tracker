import 'package:flutter/material.dart';

/// One day in the work-garden (حديقة الأعمال).
///
/// Inspired by Forest's visible growth, but **gentle by design** (Islamic
/// psychology doc): a missed day is an empty plot, not a dead tree —
/// self-compassion after a slip raises motivation (Breines & Chen 2012),
/// while punitive "plant death" feeds the what-the-hell effect.
enum GardenPlotState { full, light, empty, future }

class GardenPlotData {
  final DateTime day;
  final GardenPlotState state;
  const GardenPlotData(this.day, this.state);
}

/// 7×N grid of plots — one leaf/flower per good day, bud for partial,
/// soil for empty, faint outline for future.
class GardenPlot extends StatelessWidget {
  final List<GardenPlotData> plots;
  final int columns;
  final double cell;
  final bool rtl;

  const GardenPlot({
    super.key,
    required this.plots,
    this.columns = 7,
    this.cell = 28,
    this.rtl = true,
  });

  @override
  Widget build(BuildContext context) {
    final rows = <List<GardenPlotData>>[];
    for (var i = 0; i < plots.length; i += columns) {
      rows.add(plots.sublist(i, i + columns > plots.length ? plots.length : i + columns));
    }
    final scheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final row in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (final p in row) _cell(p, scheme),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _cell(GardenPlotData p, ColorScheme scheme) {
    final size = Size(cell, cell);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 3),
      child: Tooltip(
        message: _label(p),
        child: CustomPaint(
          size: size,
          painter: _PlotPainter(p.state, scheme),
        ),
      ),
    );
  }

  String _label(GardenPlotData p) {
    final d = p.day;
    final ymd = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    switch (p.state) {
      case GardenPlotState.full:
        return '$ymd · يوم كامل — غرست 🌳';
      case GardenPlotState.light:
        return '$ymd · يوم خفيف 🌱';
      case GardenPlotState.empty:
        // Never shame — empty soil, path continues (سنبلة / فسيلة texts).
        return '$ymd · أرض فاضية — مش يوم ضايع 🤍';
      case GardenPlotState.future:
        return '$ymd · لسه جاي';
    }
  }
}

class _PlotPainter extends CustomPainter {
  final GardenPlotState state;
  final ColorScheme scheme;
  _PlotPainter(this.state, this.scheme);

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final soil = Paint()..color = scheme.surfaceContainerHighest;
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = scheme.outlineVariant;

    // Soil bed always drawn (the garden metaphor).
    final bed = RRect.fromRectAndRadius(
      Rect.fromLTWH(1, size.height * 0.55, size.width - 2, size.height * 0.4),
      const Radius.circular(4),
    );
    canvas.drawRRect(bed, soil);
    canvas.drawRRect(bed, outline);

    switch (state) {
      case GardenPlotState.future:
        // Faint dashed outline only.
        break;
      case GardenPlotState.empty:
        // Bare soil — intentional, not failure.
        break;
      case GardenPlotState.light:
        _sprout(canvas, c, scheme.primary, size.width * 0.35);
        break;
      case GardenPlotState.full:
        _tree(canvas, c, scheme.primary, scheme.tertiary, size.width);
        break;
    }
  }

  void _sprout(Canvas canvas, Offset c, Color green, double h) {
    final stem = Paint()
      ..color = green
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(c.dx, c.dy + 4), Offset(c.dx, c.dy + 4 - h), stem);
    final leaf = Paint()..color = green;
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx - 4, c.dy + 2 - h * 0.6), width: 7, height: 4),
      leaf,
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(c.dx + 4, c.dy + 2 - h * 0.75), width: 7, height: 4),
      leaf,
    );
  }

  void _tree(Canvas canvas, Offset c, Color trunk, Color crown, double w) {
    final t = Paint()
      ..color = trunk
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(c.dx, c.dy + 5), Offset(c.dx, c.dy - 2), t);
    final crownPaint = Paint()..color = crown;
    canvas.drawCircle(Offset(c.dx, c.dy - 7), w * 0.28, crownPaint);
    canvas.drawCircle(Offset(c.dx - 5, c.dy - 4), w * 0.18, crownPaint);
    canvas.drawCircle(Offset(c.dx + 5, c.dy - 4), w * 0.18, crownPaint);
  }

  @override
  bool shouldRepaint(covariant _PlotPainter old) => old.state != state || old.scheme != scheme;
}

/// Build plot list from daily "good day" flags (progress ≥ 0.5 = full,
/// > 0 = light, else empty). Future days are marked [future].
List<GardenPlotData> buildGarden({
  required DateTime today,
  required Map<DateTime, double> progressByDay,
  int days = 28,
}) {
  final out = <GardenPlotData>[];
  final start = today.subtract(Duration(days: days - 1));
  for (var i = 0; i < days; i++) {
    final d = DateTime(start.year, start.month, start.day).add(Duration(days: i));
    if (d.isAfter(DateTime(today.year, today.month, today.day))) {
      out.add(GardenPlotData(d, GardenPlotState.future));
      continue;
    }
    final p = progressByDay[d] ?? 0;
    if (p >= 0.5) {
      out.add(GardenPlotData(d, GardenPlotState.full));
    } else if (p > 0) {
      out.add(GardenPlotData(d, GardenPlotState.light));
    } else {
      out.add(GardenPlotData(d, GardenPlotState.empty));
    }
  }
  return out;
}
