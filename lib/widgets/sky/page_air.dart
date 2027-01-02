import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ambience.dart';
import '../../providers/library_room_provider.dart' show hallOpenProvider;
import '../../theme/app_palette.dart';
import '../illustrations/flipbook.dart';
import 'window_light.dart';

/// The air over an open page: the window's light, and what the day lets float
/// by. It drifts aside from a finger. Never thick enough to read through.
class PageAir extends ConsumerWidget {
  const PageAir({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final around = ref.watch(ambienceProvider);
    return Stack(fit: StackFit.expand, children: [
      // no window's light falls on the house seen from outside
      if (ref.watch(hallOpenProvider) != 'house') const WindowLight(),
      if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false))
        _Drifting(drift: around.drift, plenty: around.plenty, pace: around.pace, dark: context.isDark),
    ]);
  }
}

/// A page with [PageAir] over it.
class Airy extends StatelessWidget {
  final Widget child;
  const Airy({super.key, required this.child});

  @override
  Widget build(BuildContext context) => Stack(children: [Positioned.fill(child: child), const Positioned.fill(child: PageAir())]);
}

class _Drifting extends StatefulWidget {
  final Drift drift;
  final double plenty, pace;
  final bool dark;
  const _Drifting({required this.drift, required this.plenty, required this.pace, required this.dark});

  @override
  State<_Drifting> createState() => _DriftingState();
}

class _DriftingState extends State<_Drifting> with FlipbookState {
  Offset? _finger;
  int _touchedAt = 0;

  @override
  bool get smooth => true;

  void _touch(PointerEvent e) {
    if (e is PointerHoverEvent) return;
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    _finger = box.globalToLocal(e.position);
    _touchedAt = page.value;
  }

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_touch);
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_touch);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: RepaintBoundary(
          child: FlipPaint(
            page: page,
            painter: () => DriftPainter(
              widget.drift,
              page.value / 30 * widget.pace,
              count: (14 * widget.plenty).round(),
              dark: widget.dark,
              finger: _finger,
              push: (1 - (page.value - _touchedAt) / 40).clamp(0.0, 1.0),
            ),
          ),
        ),
      );
}

class DriftPainter extends CustomPainter {
  final Drift drift;
  final double t; // seconds
  final int count;
  final bool dark;
  final Offset? finger;
  final double push; // 1 as the finger lands, 0 once it's forgotten
  DriftPainter(this.drift, this.t, {this.count = 10, this.dark = false, this.finger, this.push = 0});

  static const _bits = [Color(0xFFE58A6F), Color(0xFFF2C75C), Color(0xFF6FAE9A), Color(0xFF8FA6DB), Color(0xFFE79BB0)];
  static const _leaves = [Color(0xFFD9944A), Color(0xFFC9773F), Color(0xFFD8B45A)];
  static const _petals = [Color(0xFFF0A8A4), Color(0xFFF3BFC9), Color(0xFFF7CFB8)];

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(11), w = size.width, h = size.height;
    final falls = drift == Drift.confetti || drift == Drift.petals || drift == Drift.leaves;
    for (var i = 0; i < count; i++) {
      final a = r.nextDouble(), b = r.nextDouble(), z = 0.7 + r.nextDouble() * 0.6, own = r.nextDouble() * 9;
      // most keep to the sides, where there's nothing to read
      final x = (i % 3 == 0 ? a : (a < 0.5 ? a * 0.36 : 1 - (1 - a) * 0.36)) * w;
      final speed = switch (drift) { Drift.confetti => 34.0, Drift.petals || Drift.leaves => 26.0, Drift.motes => -7.0, _ => -5.0 } * z;
      final tall = h + 60, y = (b * tall + t * speed) % tall - 30;
      var at = Offset(x + math.sin(t * (falls ? 0.9 : 0.5) + own) * (falls ? 18 : 12), y);
      if (finger != null && push > 0) {
        final away = at - finger!, d = away.distance;
        if (d < 110) at += (d < 1 ? const Offset(0, -1) : away / d) * (110 - d) * 0.7 * Curves.easeOut.transform(push);
      }
      final edge = math.sin((((at.dy + 30) / tall).clamp(0.0, 1.0)) * math.pi); // comes and goes softly
      final glow = 0.5 + 0.5 * math.sin(t * 1.6 + own * 3);
      final show = math.min(1.0, edge * 2);
      switch (drift) {
        case Drift.motes:
          canvas.drawCircle(at, 1.7 * z, Paint()..color = const Color(0xFFD9A13E).withValues(alpha: (0.18 + 0.34 * glow) * show));
        case Drift.fireflies:
          final c = const Color(0xFFFFD479);
          canvas
            ..drawCircle(at, 7 * z, Paint()..color = c.withValues(alpha: 0.13 * glow * show))
            ..drawCircle(at, 1.8 * z, Paint()..color = (dark ? c : const Color(0xFFDC9A2B)).withValues(alpha: (0.15 + 0.6 * glow) * show));
        case Drift.stars:
          final p = Path();
          for (var k = 0; k < 8; k++) {
            final q = at + Offset.fromDirection(k * math.pi / 4 - math.pi / 2, (k.isEven ? 5.2 : 1.6) * z * (0.75 + 0.25 * glow));
            k == 0 ? p.moveTo(q.dx, q.dy) : p.lineTo(q.dx, q.dy);
          }
          canvas.drawPath(p..close(), Paint()..color = (dark ? const Color(0xFFFFDF8E) : const Color(0xFFDFA437)).withValues(alpha: (0.2 + 0.5 * glow) * show));
        case Drift.confetti:
          canvas.save();
          canvas.translate(at.dx, at.dy);
          canvas.rotate(t * 1.3 + own);
          canvas.scale(1, math.cos(t * 2.2 + own)); // turning over as it falls
          canvas.drawRect(Rect.fromCenter(center: Offset.zero, width: 8 * z, height: 5 * z), Paint()..color = _bits[i % _bits.length].withValues(alpha: 0.75 * show));
          canvas.restore();
        case Drift.petals || Drift.leaves:
          canvas.save();
          canvas.translate(at.dx, at.dy);
          canvas.rotate(math.sin(t * 0.8 + own) * 0.9 + own);
          final q = 6.5 * z;
          canvas.drawPath(
            Path()
              ..moveTo(0, -q)
              ..quadraticBezierTo(q * 0.95, -q * 0.1, 0, q)
              ..quadraticBezierTo(-q * 0.95, -q * 0.1, 0, -q)
              ..close(),
            Paint()..color = (drift == Drift.leaves ? _leaves : _petals)[i % 3].withValues(alpha: (dark ? 0.5 : 0.7) * show),
          );
          canvas.restore();
      }
    }
  }

  @override
  bool shouldRepaint(DriftPainter old) => old.t != t || old.drift != drift || old.dark != dark || old.count != count || old.push != push;
}
