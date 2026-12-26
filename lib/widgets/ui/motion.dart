import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_tokens.dart';

/// Counts up (or down) to [value] whenever it changes.
class AnimatedCount extends StatelessWidget {
  final int value;
  final TextStyle? style;
  final Duration duration;

  const AnimatedCount({super.key, required this.value, this.style, this.duration = AppMotion.ring});

  @override
  Widget build(BuildContext context) {
    // The spoken value is always the final one: a screen reader must not
    // hear the count-up's intermediate numbers. Under reduced motion
    // there is no count-up at all.
    return Semantics(
      label: '$value',
      child: ExcludeSemantics(
        child: AppMotion.reduced(context)
            ? Text('$value', style: style)
            : TweenAnimationBuilder<double>(
                tween: Tween(end: value.toDouble()),
                duration: duration,
                curve: AppMotion.emphasized,
                builder: (context, v, _) => Text('${v.round()}', style: style),
              ),
      ),
    );
  }
}

/// Shrinks slightly while pressed and gives a light haptic tap.
class TapScale extends StatefulWidget {
  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double scale;
  final bool haptic;
  final String? semanticLabel;
  final String? semanticHint;
  final bool? semanticSelected;
  /// Minimum hit target (dp) around a smaller visual, per the 48dp
  /// accessibility standard; the visual itself does not grow.
  final double? minTarget;

  const TapScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.scale = 0.95,
    this.haptic = true,
    this.semanticLabel,
    this.semanticHint,
    this.semanticSelected,
    this.minTarget,
  });

  @override
  State<TapScale> createState() => _TapScaleState();
}

class _TapScaleState extends State<TapScale> {
  bool _down = false;

  void _set(bool v) {
    if (_down != v) setState(() => _down = v);
  }

  @override
  Widget build(BuildContext context) {
    final child = _gesture(context);
    if (widget.semanticLabel == null) return child;
    return Semantics(
      button: true,
      selected: widget.semanticSelected,
      label: widget.semanticLabel,
      hint: widget.semanticHint,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      child: ExcludeSemantics(child: child),
    );
  }

  Widget _gesture(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (widget.onTap == null && widget.onLongPress == null) ? null : (_) => _set(true),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: widget.onTap == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.lightImpact();
              widget.onTap!();
            },
      onLongPress: widget.onLongPress == null
          ? null
          : () {
              if (widget.haptic) HapticFeedback.mediumImpact();
              widget.onLongPress!();
            },
      child: AnimatedScale(
        // Press-shrink is motion too: under reduced motion the haptic and
        // the tap still land, the shrink does not happen.
        scale: _down && !AppMotion.reduced(context) ? widget.scale : 1,
        duration: AppMotion.perhaps(context, AppMotion.fast),
        curve: Curves.easeOut,
        child: widget.minTarget == null
            ? widget.child
            : ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: widget.minTarget!,
                  minHeight: widget.minTarget!,
                ),
                child: Center(child: widget.child),
              ),
      ),
    );
  }
}

/// Confetti-style burst drawn over the whole screen for a moment.
class Celebration {
  static void burst(BuildContext context, {List<Color>? colors, int count = 70}) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    if (AppMotion.reduced(context)) return;
    HapticFeedback.mediumImpact();
    late OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Burst(
        colors: colors ??
            const [
              CategoryColors.gold,
              Color(0xFF34D399),
              Color(0xFF60A5FA),
              Color(0xFFF472B6),
              Color(0xFFFBBF24),
            ],
        count: count,
        onDone: () => entry.remove(),
      ),
    );
    overlay.insert(entry);
  }
}

class _Burst extends StatefulWidget {
  final List<Color> colors;
  final int count;
  final VoidCallback onDone;
  const _Burst({required this.colors, required this.count, required this.onDone});

  @override
  State<_Burst> createState() => _BurstState();
}

class _BurstState extends State<_Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rnd = math.Random();
    _particles = List.generate(widget.count, (i) {
      final angle = -math.pi / 2 + (rnd.nextDouble() - 0.5) * math.pi * 1.1;
      final speed = 0.55 + rnd.nextDouble() * 0.7;
      return _Particle(
        angle: angle,
        speed: speed,
        color: widget.colors[i % widget.colors.length],
        size: 5 + rnd.nextDouble() * 6,
        spin: (rnd.nextDouble() - 0.5) * 12,
        isCircle: rnd.nextBool(),
      );
    });
    _c.forward().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => CustomPaint(
          size: Size.infinite,
          painter: _BurstPainter(_particles, _c.value),
        ),
      ),
    );
  }
}

class _Particle {
  final double angle, speed, size, spin;
  final Color color;
  final bool isCircle;
  _Particle({
    required this.angle,
    required this.speed,
    required this.color,
    required this.size,
    required this.spin,
    required this.isCircle,
  });
}

class _BurstPainter extends CustomPainter {
  final List<_Particle> ps;
  final double t;
  _BurstPainter(this.ps, this.t);

  @override
  void paint(Canvas canvas, Size size) {
    final origin = Offset(size.width / 2, size.height * 0.42);
    final reach = size.shortestSide * 0.85;
    final fade = t < 0.7 ? 1.0 : (1 - (t - 0.7) / 0.3);
    for (final p in ps) {
      final dist = reach * p.speed * Curves.easeOutCubic.transform(t);
      final gravity = size.height * 0.45 * t * t;
      final pos = origin + Offset(math.cos(p.angle) * dist, math.sin(p.angle) * dist + gravity);
      final paint = Paint()..color = p.color.withValues(alpha: fade.clamp(0.0, 1.0));
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(p.spin * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size / 2, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset.zero, width: p.size, height: p.size * 0.5),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.t != t;
}

/// The spinner that appears inside a button while its work is running.
///
/// The app had three of these, hand-written each time, at 18dp, 20dp and 22dp,
/// with the stroke written out by hand each time too. Same object, same job,
/// three sizes — which is how a UI stops feeling like one thing without anyone
/// being able to say why.
///
/// The colour defaults to whatever the button's own foreground is, so a
/// spinner inside a filled pen-coloured button is paper-coloured and one inside
/// a plain button is pen-coloured, without either call site having to know.
class ButtonSpinner extends StatelessWidget {
  final Color? color;
  final double size;
  const ButtonSpinner({super.key, this.color, this.size = 20});

  @override
  Widget build(BuildContext context) => SizedBox(
        width: size,
        height: size,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: color ?? DefaultTextStyle.of(context).style.color,
        ),
      );
}
