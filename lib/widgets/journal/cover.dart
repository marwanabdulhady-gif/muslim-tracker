import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/app_palette.dart';
import '../ui/motion.dart';
import 'decor.dart';
import 'paper.dart';
import 'sketch.dart';

/// How the family sits on the leather cover.
enum CoverEmblem {
  /// A stitched leather pocket the family is tucked into.
  patch,

  /// Pressed into the leather, with the name in gold foil.
  pressed,
}

/// The notebook cover used by sign-in / sign-up: a real leather cover with its
/// spine, one thick thread around it, the family on it, and the page with the
/// form lying on top.
class JournalCover extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget form;
  final Widget? leading;

  /// Which of the two covers is drawn.
  static CoverEmblem emblem = CoverEmblem.patch;

  const JournalCover({super.key, required this.title, required this.subtitle, required this.form, this.leading});

  /// The cover's thread, the same everywhere on it.
  static const thread = Color(0xFFE8D4A8);

  /// How much of the pocket's bottom the page covers.
  static const _hem = 0.05;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final screen = MediaQuery.sizeOf(context);
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    // a fifth of the screen at most, smaller while typing, so the form stays up
    final art = (typing ? screen.height * 0.13 : screen.height * 0.22).clamp(96.0, 230.0);
    final pressed = emblem == CoverEmblem.pressed;
    // the spine runs down the right of the leather, whatever the language
    final spine = screen.width * 0.085 + 10;
    return Scaffold(
      backgroundColor: const Color(0xFF2A1A10),
      body: Stack(
        children: [
          const Positioned.fill(
            child: Image(image: AssetImage('assets/cover/leather.webp'), fit: BoxFit.cover, alignment: Alignment.centerRight, filterQuality: FilterQuality.medium),
          ),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.fromLTRB(15, 15, spine, 15),
              child: const RepaintBoundary(child: CustomPaint(painter: _Thread(thread))),
            ),
          ),
          Positioned(
            top: 0,
            left: 46,
            child: const _ClothRibbon(color: Color(0xFF8E2F2F), height: 118)
                .animate()
                .slideY(begin: -1, end: 0, duration: 700.ms, curve: Curves.easeOutBack),
          ),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(28, 20, 28 + spine - 15, 24),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (leading != null) Align(alignment: AlignmentDirectional.centerStart, child: leading!),
                      // pressed into the leather, a shade lighter above and darker below
                      Text(
                        subtitle,
                        textAlign: TextAlign.center,
                        style: context.text.titleMedium?.copyWith(
                          color: thread.withValues(alpha: 0.86),
                          shadows: const [
                            Shadow(color: Color(0x99000000), offset: Offset(0, 1.2), blurRadius: 1),
                            Shadow(color: Color(0x22FFFFFF), offset: Offset(0, -0.8)),
                          ],
                        ),
                      ).animate().fadeIn(delay: 200.ms),
                      const SizedBox(height: 10),
                      Semantics(
                        image: true,
                        label: title,
                        // the page below covers the bottom of the pocket or the pressing, as if it lies over it
                        child: SizedBox(
                          height: art * (1 - _hem),
                          child: OverflowBox(
                            alignment: Alignment.topCenter,
                            maxHeight: art,
                            child: Image.asset(pressed ? 'assets/cover/family_pressed.webp' : 'assets/cover/family_patch.webp',
                                height: art, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                          ),
                        ),
                      ).animate().fadeIn(duration: 500.ms),
                      // The page with the form, lying on the cover over the pages under it.
                      Transform.rotate(
                        angle: -0.008,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            for (final (dx, dy, shade) in const [(7.0, 9.0, 0.16), (3.5, 4.5, 0.08)])
                              Positioned.fill(
                                left: dx,
                                top: dy,
                                right: -dx,
                                bottom: -dy,
                                child: DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: Color.lerp(p.paper, const Color(0xFF6B5138), shade),
                                    borderRadius: BorderRadius.circular(5),
                                    border: Border.all(color: Colors.black.withValues(alpha: 0.12), width: 0.6),
                                    boxShadow: dx > 5 ? [BoxShadow(color: Colors.black.withValues(alpha: 0.5), blurRadius: 22, offset: const Offset(2, 14))] : null,
                                  ),
                                ),
                              ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(5),
                                boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.28), blurRadius: 3, offset: const Offset(0, 1.5))],
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(5),
                                child: PaperBackground(
                                  kind: PaperKind.ruled,
                                  margin: true,
                                  child: Padding(
                                    padding: const EdgeInsetsDirectional.fromSTEB(48, 26, 22, 22),
                                    child: form,
                                  ),
                                ),
                              ),
                            ),
                            PositionedDirectional(
                              top: -12,
                              start: -6,
                              child: WashiTape(color: p.tapes[0], angle: -0.5, width: 64),
                            ),
                            PositionedDirectional(
                              top: -12,
                              end: -6,
                              child: WashiTape(color: p.tapes[1], angle: 0.5, width: 64, pattern: 1),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: 350.ms, duration: 400.ms).slideY(begin: 0.08, curve: Curves.easeOutCubic),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One thick waxed thread around the cover: each stitch sits in its two
/// holes, casts a small shadow, and pulls the leather in a little.
class _Thread extends CustomPainter {
  final Color color;
  const _Thread(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(18)));
    const stitch = 9.0, gap = 5.0;
    final pull = Paint()
      ..color = Colors.black.withValues(alpha: 0.22)
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    final shadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.55)
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    final body = Paint()
      ..color = color
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;
    final shine = Paint()
      ..color = Colors.white.withValues(alpha: 0.35)
      ..strokeWidth = 0.8
      ..strokeCap = StrokeCap.round;
    final hole = Paint()..color = const Color(0xFF1A0E07);
    for (final m in path.computeMetrics()) {
      for (double d = 0; d + stitch < m.length; d += stitch + gap) {
        final a = m.getTangentForOffset(d)!.position, b = m.getTangentForOffset(d + stitch)!.position;
        canvas.drawLine(a, b, pull);
        canvas.drawCircle(a, 1.5, hole);
        canvas.drawCircle(b, 1.5, hole);
        canvas.drawLine(a + const Offset(0.6, 1.3), b + const Offset(0.6, 1.3), shadow);
        final aa = Offset.lerp(a, b, 0.12)!, bb = Offset.lerp(a, b, 0.88)!;
        canvas.drawLine(aa, bb, body);
        canvas.drawLine(aa + const Offset(-0.3, -0.6), Offset.lerp(aa, bb, 0.6)! + const Offset(-0.3, -0.6), shine);
      }
    }
  }

  @override
  bool shouldRepaint(_Thread old) => old.color != color;
}

/// A cloth bookmark ribbon: woven, with weight, folding over the cover's top
/// edge and casting its shadow on the leather.
class _ClothRibbon extends StatelessWidget {
  final Color color;
  final double height;
  const _ClothRibbon({required this.color, this.height = 110});

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size(24, height), painter: _ClothRibbonPainter(color));
}

class _ClothRibbonPainter extends CustomPainter {
  final Color color;
  const _ClothRibbonPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w - 0.6, h)
      ..lineTo(w / 2, h - 10)
      ..lineTo(0.6, h)
      ..close();
    canvas.save();
    canvas.translate(3, 4);
    canvas.drawPath(path, Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5));
    canvas.restore();
    canvas.drawPath(
      path,
      Paint()
        ..shader = LinearGradient(
          colors: [Color.lerp(color, Colors.black, 0.35)!, color, Color.lerp(color, Colors.white, 0.18)!, color, Color.lerp(color, Colors.black, 0.3)!],
          stops: const [0, 0.25, 0.45, 0.7, 1],
        ).createShader(Offset.zero & size),
    );
    canvas.save();
    canvas.clipPath(path);
    // the weave: fine lines along the ribbon and a faint crosswise grain
    final warp = Paint()
      ..color = Colors.black.withValues(alpha: 0.12)
      ..strokeWidth = 0.6;
    for (double x = 1.5; x < w; x += 2.2) {
      canvas.drawLine(Offset(x, 0), Offset(x, h), warp);
    }
    final weft = Paint()
      ..color = Colors.white.withValues(alpha: 0.06)
      ..strokeWidth = 0.5;
    for (double y = 1; y < h; y += 1.8) {
      canvas.drawLine(Offset(0, y), Offset(w, y), weft);
    }
    // where it comes out from under the cover's edge
    canvas.drawRect(Rect.fromLTWH(0, 0, w, 10), Paint()
      ..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: 0.45), Colors.transparent])
          .createShader(Rect.fromLTWH(0, 0, w, 10)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_ClothRibbonPainter old) => old.color != color;
}

/// Ink-filled journal button with a loading state.
class InkButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  /// Drawn in ink on the page instead of filled, for the second way in.
  final bool quiet;

  const InkButton({super.key, required this.label, required this.onPressed, this.loading = false, this.quiet = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final text = quiet ? p.ink : p.paper;
    return Semantics(
      button: true,
      child: TapScale(
        onTap: loading ? null : onPressed,
        scale: 0.97,
        child: SketchBorder(
          color: p.ink,
          width: quiet ? 1.6 : 2,
          seed: quiet ? 41 : 88,
          fill: quiet ? p.paper : p.ink,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: text),
                  )
                : Text(label, style: (quiet ? context.text.titleLarge : context.text.headlineSmall)?.copyWith(color: text, height: 1.1)),
          ),
        ),
      ),
    );
  }
}

/// «أو» between two ways in, on a thin hand line.
class OrLine extends StatelessWidget {
  final String word;
  const OrLine(this.word, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget line() => Expanded(child: Container(height: 1, color: p.border));
    return ExcludeSemantics(
      child: Row(children: [
        line(),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: Text(word, style: context.text.bodyMedium?.copyWith(color: p.muted))),
        line(),
      ]),
    );
  }
}
