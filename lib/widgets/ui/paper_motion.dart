import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/sketch.dart';

bool _still(BuildContext context) => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

/// Drops [child] onto the page like a slip of paper the first time it is seen:
/// straight away (staggered by [index]) if it starts on screen, or when the
/// user scrolls down to it.
class PaperIn extends StatefulWidget {
  final Widget child;
  final int index;
  const PaperIn({super.key, required this.child, this.index = 0});

  @override
  State<PaperIn> createState() => _PaperInState();
}

class _PaperInState extends State<PaperIn> with SingleTickerProviderStateMixin {
  static const _drop = Duration(milliseconds: 460);

  late final AnimationController _c = AnimationController(vsync: this, duration: _drop);
  late CurvedAnimation _t = CurvedAnimation(parent: _c, curve: Curves.easeOutCubic);
  ScrollPosition? _scroll;
  bool _placed = false;
  final _landings = ValueNotifier(0);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_placed) return;
    if (_still(context)) {
      _placed = true;
      _c.value = 1;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _place());
  }

  bool get _onScreen {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return true;
    return box.localToGlobal(Offset.zero).dy < MediaQuery.sizeOf(context).height;
  }

  void _place() {
    if (!mounted || _placed) return;
    _placed = true;
    if (_onScreen) {
      final wait = AppMotion.stagger * widget.index.clamp(0, 6);
      final total = _drop + wait;
      _t.dispose();
      setState(() {
        _t = CurvedAnimation(
          parent: _c,
          curve: Interval(wait.inMicroseconds / total.inMicroseconds, 1, curve: Curves.easeOutCubic),
        );
      });
      _c
        ..duration = total
        ..forward();
      return;
    }
    // Below the fold: stays fully drawn, and drops in as it scrolls into view.
    _c.value = 1;
    _scroll = Scrollable.maybeOf(context)?.position?..addListener(_onScroll);
  }

  void _onScroll() {
    if (!mounted || !_onScreen) return;
    _stopListening();
    _landings.value++;
    _c.forward(from: 0);
  }

  void _stopListening() {
    _scroll?.removeListener(_onScroll);
    _scroll = null;
  }

  @override
  void dispose() {
    _stopListening();
    _landings.dispose();
    _t.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tilt = widget.index.isEven ? 0.025 : -0.025;
    return FadeTransition(
      opacity: _t,
      child: AnimatedBuilder(
        animation: _t,
        child: _Landing(notifier: _landings, child: widget.child),
        builder: (context, child) {
          final left = 1 - _t.value;
          return Transform.translate(
            offset: Offset(0, 26 * left),
            child: Transform.rotate(angle: tilt * left, child: child),
          );
        },
      ),
    );
  }
}

class _Landing extends InheritedNotifier<ValueNotifier<int>> {
  const _Landing({required ValueNotifier<int> super.notifier, required super.child});
}

/// Draws something onto the page: [builder] gets 0 (blank paper) to 1
/// (finished). Inside a [PaperIn] it waits until that slip has landed.
class DrawIn extends StatefulWidget {
  final Duration duration;
  final Widget Function(BuildContext context, double t) builder;
  const DrawIn({super.key, required this.builder, this.duration = const Duration(milliseconds: 1100)});

  @override
  State<DrawIn> createState() => _DrawInState();
}

class _DrawInState extends State<DrawIn> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: widget.duration);
  int? _landed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final landed = context.dependOnInheritedWidgetOfExactType<_Landing>()?.notifier?.value ?? 0;
    if (landed == _landed) return;
    _landed = landed;
    _still(context) ? _c.value = 1 : _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        // the first quarter is the paper landing
        builder: (context, _) => widget.builder(context, Curves.easeInOut.transform(((_c.value - 0.25) / 0.75).clamp(0.0, 1.0))),
      );
}

/// Writes [child] onto the page in the reading direction, with a gold pen at
/// the edge of the ink. Give it a new key to write it again.
class InkWrite extends StatelessWidget {
  final Widget child;
  final Duration duration;
  const InkWrite({super.key, required this.child, this.duration = const Duration(milliseconds: 850)});

  @override
  Widget build(BuildContext context) {
    if (_still(context)) return child;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final gold = context.palette.accent;
    final ink = context.palette.ink;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      curve: Curves.easeInOutSine,
      child: child,
      builder: (context, t, child) {
        final done = t >= 1;
        return CustomPaint(
          foregroundPainter: done ? null : _PenPainter(t, rtl, gold, ink),
          child: ClipRect(
            clipper: done ? null : _InkClipper(t, rtl),
            clipBehavior: done ? Clip.none : Clip.hardEdge,
            child: child,
          ),
        );
      },
    );
  }
}

class _InkClipper extends CustomClipper<Rect> {
  final double t;
  final bool rtl;
  _InkClipper(this.t, this.rtl);

  // Taller than the text: Ruqaa letters reach past their line box.
  @override
  Rect getClip(Size size) => rtl
      ? Rect.fromLTRB(size.width * (1 - t), -20, size.width + 20, size.height + 20)
      : Rect.fromLTRB(-20, -20, size.width * t, size.height + 20);

  @override
  bool shouldReclip(_InkClipper old) => old.t != t || old.rtl != rtl;
}

class _PenPainter extends CustomPainter {
  final double t;
  final bool rtl;
  final Color gold, ink;
  _PenPainter(this.t, this.rtl, this.gold, this.ink);

  @override
  void paint(Canvas canvas, Size size) {
    final x = rtl ? size.width * (1 - t) : size.width * t;
    final bob = (t * 9) % 1; // the hand moves up and down while writing
    final y = size.height * (0.72 - 0.16 * (bob < 0.5 ? bob * 2 : 2 - bob * 2));
    Sketch.goldPen(canvas, Offset(x, y), gold, ink);
  }

  @override
  bool shouldRepaint(_PenPainter old) => old.t != t;
}
