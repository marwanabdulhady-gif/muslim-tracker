import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/app_palette.dart';
import '../ui/islamic_pattern.dart';
import '../ui/motion.dart';
import 'decor.dart';
import 'paper.dart';
import 'sketch.dart';

/// The notebook cover used by sign-in / sign-up: a leather-like cover with
/// stitching, an embossed title stamp, and a paper page with the form.
class JournalCover extends StatelessWidget {
  final String title;
  final String subtitle;
  final Widget form;
  final Widget? leading;

  const JournalCover({super.key, required this.title, required this.subtitle, required this.form, this.leading});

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
                          child: InkStamp(center: '☾', ring: title, color: p.accent, size: 112, angle: -0.1)
                              .animate()
                              .scale(begin: const Offset(2, 2), duration: 600.ms, curve: Curves.easeOutBack)
                              .fadeIn(),
                        ),
                        const SizedBox(height: 18),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: context.text.displaySmall?.copyWith(color: const Color(0xFFF6E7C8)),
                        ).animate().fadeIn(delay: 200.ms),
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
