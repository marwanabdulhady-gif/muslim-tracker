import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/qibla.dart';
import '../../providers/preferences_provider.dart';
import '../../theme/app_palette.dart';

/// «القبلة من هنا» — bearing and distance to the Kaaba from the chosen
/// city, with a needle drawn at that bearing from north.
///
/// Surveyed from the open-source Islamic companion repos (Huda, Salatuk —
/// both MIT): they all answer "which way is the qibla", and this app
/// already knows the coordinates but never answered it. No compass
/// sensor and no new dependency: the needle is relative to true north,
/// and the line under it says so plainly instead of pretending to be a
/// live compass.
class QiblaCard extends ConsumerWidget {
  const QiblaCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final city = ref.watch(cityProvider);
    final bearing = Qibla.bearingDegrees(city.lat, city.lng);
    final km = Qibla.distanceKm(city.lat, city.lng);

    return Row(
      children: [
        SizedBox(
          width: 84,
          height: 84,
          child: CustomPaint(
            painter: _NeedlePainter(bearing: bearing, ink: p.pen, muted: p.muted),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.fmt('qiblaFrom', {'city': city.name(l10n.locale.languageCode)}),
                style: context.text.titleMedium?.copyWith(color: p.ink),
              ),
              const SizedBox(height: 2),
              Text(
                '${bearing.round()}° ${l10n.get(Qibla.cardinalKey(bearing))} · ${km.round()} ${l10n.get('qiblaKm')}',
                style: context.text.bodyMedium?.copyWith(color: p.muted),
              ),
              const SizedBox(height: 2),
              Text(
                l10n.get('qiblaNote'),
                style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NeedlePainter extends CustomPainter {
  final double bearing;
  final Color ink;
  final Color muted;
  const _NeedlePainter({required this.bearing, required this.ink, required this.muted});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2 - 4;
    final ring = Paint()
      ..color = muted.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    canvas.drawCircle(center, r, ring);
    // North tick.
    canvas.drawLine(
      Offset(center.dx, center.dy - r),
      Offset(center.dx, center.dy - r + 7),
      Paint()
        ..color = muted
        ..strokeWidth = 2,
    );
    final angle = (bearing - 90) * math.pi / 180;
    final tip = Offset(center.dx + r * 0.82 * math.cos(angle), center.dy + r * 0.82 * math.sin(angle));
    canvas.drawLine(
      center,
      tip,
      Paint()
        ..color = ink
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(tip, 3.4, Paint()..color = ink);
    canvas.drawCircle(center, 2.6, Paint()..color = muted);
  }

  @override
  bool shouldRepaint(_NeedlePainter old) =>
      old.bearing != bearing || old.ink != ink || old.muted != muted;
}
