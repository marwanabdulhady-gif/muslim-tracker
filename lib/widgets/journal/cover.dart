import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/app_palette.dart';
import '../ui/islamic_pattern.dart';
import 'decor.dart';
import 'paper.dart';
import 'sketch.dart';

/// The notebook cover used by sign-in / sign-up: a leather-like cover with
/// stitching, the ونس illustration taped on like a photo, and a paper
/// page with the form.
class JournalCover extends StatelessWidget {
  final String subtitle;
  final Widget form;
  final Widget? leading;

  const JournalCover({super.key, required this.subtitle, required this.form, this.leading});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.heroGradient.first,
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: p.heroGradient,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Stack(
          children: [
            const Positioned.fill(child: IslamicPattern(opacity: 0.06, tile: 64)),
            // stitched border
            Positioned.fill(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: CustomPaint(painter: _StitchedFrame(Colors.white.withValues(alpha: 0.35))),
              ),
            ),
            PositionedDirectional(
              top: 0,
              end: 40,
              child: RibbonBookmark(color: p.margin, height: 120)
                  .animate()
                  .slideY(begin: -1, end: 0, duration: 700.ms, curve: Curves.easeOutBack),
            ),
            SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 420),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (leading != null) Align(alignment: AlignmentDirectional.centerStart, child: leading!),
                        Center(
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Transform.rotate(
                                angle: -0.015,
                                child: SketchBorder(
                                  color: p.ink,
                                  width: 2,
                                  seed: 91,
                                  fill: p.paper,
                                  child: Image.asset(
                                    'assets/logo/wanas-blanket.png',
                                    width: 220,
                                    height: 220,
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              PositionedDirectional(
                                top: -10,
                                start: 24,
                                child: WashiTape(color: p.tapes[0], angle: -0.12),
                              ),
                              PositionedDirectional(
                                top: -10,
                                end: 24,
                                child: WashiTape(color: p.tapes[1], angle: 0.1, pattern: 1),
                              ),
                            ],
                          )
                              .animate()
                              .scale(begin: const Offset(2, 2), duration: 600.ms, curve: Curves.easeOutBack)
                              .fadeIn(),
                        ),
                        const SizedBox(height: 14),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: context.text.titleMedium?.copyWith(color: Colors.white70),
                        ).animate().fadeIn(delay: 300.ms),
                        const SizedBox(height: 26),
                        // The page with the form, taped in.
                        Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Transform.rotate(
                              angle: -0.012,
                              child: Container(
                                decoration: BoxDecoration(
                                  boxShadow: [
                                    BoxShadow(color: Colors.black.withValues(alpha: 0.3), blurRadius: 18, offset: const Offset(0, 10)),
                                  ],
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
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
                            ),
                            PositionedDirectional(
                              top: -12,
                              start: 30,
                              child: WashiTape(color: p.tapes[0], angle: -0.1),
                            ),
                            PositionedDirectional(
                              top: -12,
                              end: 30,
                              child: WashiTape(color: p.tapes[1], angle: 0.08, pattern: 1),
                            ),
                          ],
                        ).animate().fadeIn(delay: 350.ms, duration: 400.ms).slideY(begin: 0.08, curve: Curves.easeOutCubic),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StitchedFrame extends CustomPainter {
  final Color color;
  _StitchedFrame(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(14));
    final path = Path()..addRRect(r);
    final pen = Sketch.pen(color, width: 1.4);
    for (final m in path.computeMetrics()) {
      for (double d = 0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, d + 6), pen);
      }
    }
  }

  @override
  bool shouldRepaint(_StitchedFrame old) => false;
}

/// Ink-filled journal button with a loading state.
class InkButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  const InkButton({super.key, required this.label, required this.onPressed, this.loading = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return GestureDetector(
      onTap: loading ? null : onPressed,
      child: SketchBorder(
        color: p.ink,
        width: 2,
        seed: 88,
        fill: p.ink,
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: loading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: p.paper),
                )
              : Text(label, style: context.text.headlineSmall?.copyWith(color: p.paper, height: 1.1)),
        ),
      ),
    );
  }
}
