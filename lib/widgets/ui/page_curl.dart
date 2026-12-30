import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';

/// A sheet of the notebook being turned towards the spine. [fold] goes from 0
/// (lying flat) to 1 (turned away). The free corner lifts first, and the back
/// of the paper shows as it folds over.
class PageCurl extends StatelessWidget {
  final double fold;
  final Widget child;
  const PageCurl({super.key, required this.fold, required this.child});

  @override
  Widget build(BuildContext context) {
    // The spine is where reading starts: right for Arabic, left for English.
    final spineRight = Directionality.of(context) == TextDirection.rtl;
    final p = context.palette;
    final flat = fold <= 0;
    // The tree keeps its shape, so the page keeps its state between turns.
    return CustomPaint(
      painter: flat ? null : _CastShadow(fold, spineRight),
      foregroundPainter: flat ? null : _CurlPainter(fold, spineRight, p.paper, p.border),
      child: ClipPath(
        clipper: flat ? null : _CurlClipper(fold, spineRight),
        clipBehavior: flat ? Clip.none : Clip.antiAlias,
        child: child,
      ),
    );
  }
}

/// Where the paper bends, for a page whose spine is on the left.
class _Bend {
  final Size size;
  final double top, bottom; // the bend at the top and bottom edges
  final double width; // how much of the back shows
  const _Bend._(this.size, this.top, this.bottom, this.width);

  factory _Bend(Size size, double fold) {
    final w = size.width;
    final x = w * (1 - fold) - w * 0.42 * fold;
    final lean = w * 0.3 * math.sin(math.pi * fold);
    return _Bend._(size, x + lean, x - lean * 0.5, math.min(w * 0.36, (w - x) * 0.62));
  }

  Path get lying => Path()
    ..moveTo(-2, -2)
    ..lineTo(top, -2)
    ..lineTo(bottom, size.height + 2)
    ..lineTo(-2, size.height + 2)
    ..close();

  /// The back of the sheet, bulging a little like real paper.
  Path get back {
    final h = size.height;
    final t = top - width * 0.75, b = bottom - width;
    return Path()
      ..moveTo(top, 0)
      ..lineTo(bottom, h)
      ..quadraticBezierTo(bottom - width * 0.5, h - 14, b, h - 26)
      ..quadraticBezierTo((t + b) / 2 - width * 0.12, h * 0.5, t, 0)
      ..close();
  }
}

void _fromSpine(Canvas canvas, Size size, bool spineRight, VoidCallback draw) {
  canvas.save();
  canvas.clipRect(Offset.zero & size);
  if (spineRight) {
    canvas.translate(size.width, 0);
    canvas.scale(-1, 1);
  }
  draw();
  canvas.restore();
}

class _CurlClipper extends CustomClipper<Path> {
  final double fold;
  final bool spineRight;
  _CurlClipper(this.fold, this.spineRight);

  @override
  Path getClip(Size size) {
    final path = _Bend(size, fold).lying;
    if (!spineRight) return path;
    return path.transform((Matrix4.identity()
          ..translateByDouble(size.width, 0, 0, 1)
          ..scaleByDouble(-1, 1, 1, 1))
        .storage);
  }

  @override
  bool shouldReclip(_CurlClipper old) => old.fold != fold || old.spineRight != spineRight;
}

/// The shade the lifted sheet throws on the page under it.
class _CastShadow extends CustomPainter {
  final double fold;
  final bool spineRight;
  _CastShadow(this.fold, this.spineRight);

  @override
  void paint(Canvas canvas, Size size) => _fromSpine(canvas, size, spineRight, () {
        final b = _Bend(size, fold);
        final reach = 46.0 * math.sin(math.pi * math.min(1, fold * 1.1)).abs() + 6;
        final x = math.max(b.top, b.bottom);
        canvas.drawPath(
          Path()
            ..moveTo(b.top - 2, 0)
            ..lineTo(b.top + reach, 0)
            ..lineTo(b.bottom + reach, size.height)
            ..lineTo(b.bottom - 2, size.height)
            ..close(),
          Paint()
            ..shader = LinearGradient(colors: [Colors.black.withValues(alpha: 0.26), Colors.transparent])
                .createShader(Rect.fromLTRB(math.min(b.top, b.bottom), 0, x + reach, size.height)),
        );
      });

  @override
  bool shouldRepaint(_CastShadow old) => old.fold != fold || old.spineRight != spineRight;
}

class _CurlPainter extends CustomPainter {
  final double fold;
  final bool spineRight;
  final Color paper, line;
  _CurlPainter(this.fold, this.spineRight, this.paper, this.line);

  @override
  void paint(Canvas canvas, Size size) => _fromSpine(canvas, size, spineRight, () {
        final b = _Bend(size, fold);
        final back = b.back;
        canvas.drawPath(
          back.shift(const Offset(-7, 3)),
          Paint()
            ..color = Colors.black.withValues(alpha: 0.2)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9),
        );
        canvas.drawPath(back, Paint()..color = Color.lerp(paper, Colors.white, 0.18)!);
        canvas.save();
        canvas.clipPath(back);
        // the ruling shows through, leaning with the fold
        final rule = Paint()
          ..color = line.withValues(alpha: 0.35)
          ..strokeWidth = 1;
        for (double y = 40; y < size.height + 60; y += 32) {
          canvas.drawLine(Offset(b.top + 40, y - 14), Offset(b.bottom - b.width - 20, y + 10), rule);
        }
        final box = back.getBounds();
        canvas.drawRect(
          box,
          Paint()
            ..shader = LinearGradient(
              colors: [
                Colors.black.withValues(alpha: 0.10),
                Colors.white.withValues(alpha: 0.10),
                Colors.black.withValues(alpha: 0.02),
                Colors.black.withValues(alpha: 0.24),
              ],
              stops: const [0, 0.35, 0.7, 1],
            ).createShader(box),
        );
        canvas.restore();
      });

  @override
  bool shouldRepaint(_CurlPainter old) => old.fold != fold || old.spineRight != spineRight || old.paper != paper;
}

/// Shows [pages] one at a time. Going forward turns the open page away; going
/// back lays the earlier page over again.
class NotebookPages extends StatefulWidget {
  final int index;
  final List<Widget> pages;
  const NotebookPages({super.key, required this.index, required this.pages});

  @override
  State<NotebookPages> createState() => _NotebookPagesState();
}

class _NotebookPagesState extends State<NotebookPages> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 680), value: 1)
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed && mounted) setState(() => _from = widget.index);
    });
  late int _from = widget.index;

  @override
  void didUpdateWidget(NotebookPages old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    _from = old.index;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _from = widget.index;
      _c.value = 1;
    } else {
      _c.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final to = widget.index;
    final under = math.max(_from, to), over = math.min(_from, to);
    final forward = to > _from;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final t = Curves.easeInOutCubic.transform(_c.value);
        return Stack(
          fit: StackFit.expand,
          children: [
            for (final i in {under, over})
              KeyedSubtree(
                key: ValueKey(i),
                child: IgnorePointer(
                  ignoring: i != to,
                  child:
                      PageCurl(fold: _from == to || i == under ? 0 : (forward ? t : 1 - t), child: RepaintBoundary(child: widget.pages[i])),
                ),
              ),
          ],
        );
      },
    );
  }
}
