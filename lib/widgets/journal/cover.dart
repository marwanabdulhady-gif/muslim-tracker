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

  /// How much of the art's bottom the page covers.
  static const _hem = 0.05;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final screen = MediaQuery.sizeOf(context);
    final typing = MediaQuery.viewInsetsOf(context).bottom > 0;
    // a fifth of the screen at most, smaller while typing, so the form stays up
    final art = (typing ? screen.height * 0.13 : screen.height * 0.22).clamp(96.0, 230.0);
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
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: context.text.titleMedium?.copyWith(color: Colors.white70),
                        ).animate().fadeIn(delay: 200.ms),
                        const SizedBox(height: 10),
                        // The family from the icon, under the blanket; the page below
                        // covers the blanket's hem, as if they sit behind it.
                        Semantics(
                          image: true,
                          label: title,
                          child: SizedBox(
                            height: art * (1 - _hem),
                            child: OverflowBox(
                              alignment: Alignment.topCenter,
                              maxHeight: art,
                              child: Image.asset('assets/logo/wanas_family.webp', height: art, fit: BoxFit.contain, filterQuality: FilterQuality.medium),
                            ),
                          ),
                        ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.08, end: 0, curve: Curves.easeOut),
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
                              start: -6,
                              child: WashiTape(color: p.tapes[0], angle: -0.5, width: 64),
                            ),
                            PositionedDirectional(
                              top: -12,
                              end: -6,
                              child: WashiTape(color: p.tapes[1], angle: 0.5, width: 64, pattern: 1),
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
