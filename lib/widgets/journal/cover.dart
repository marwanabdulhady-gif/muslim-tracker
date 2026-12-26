import 'package:flutter/material.dart';
import '../ui/motion.dart';
import '../../theme/app_tokens.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../theme/app_palette.dart';
import '../ui/islamic_pattern.dart';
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
    final r = RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(AppRadius.md));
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
    return Semantics(
      button: true,
      enabled: !loading && onPressed != null,
      label: label,
      onTap: loading ? null : onPressed,
      child: ExcludeSemantics(
        // 48dp floor in both states: the label measured 43dp tall at 1.0
        // text and the spinner 46dp — under the app's touch standard.
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: GestureDetector(
            onTap: loading ? null : onPressed,
            child: SketchBorder(
              color: p.ink,
              width: 2,
              seed: 88,
              fill: p.ink,
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: loading
                    ? ButtonSpinner(color: p.paper, size: 22)
                    : Text(label, style: context.text.headlineSmall?.copyWith(color: p.paper, height: 1.1)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Persistent inline form error for the auth screens.
///
/// A SnackBar disappears on a timer and sits far from the fields, so a slow
/// reader — or a screen reader — can miss why sign-in failed. This note
/// stays put above the button until the next attempt, and announces itself
/// as a live region when it appears.
class AuthErrorNote extends StatelessWidget {
  final String message;
  const AuthErrorNote({super.key, required this.message});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: p.margin.withValues(alpha: 0.10),
          border: Border.all(color: p.margin.withValues(alpha: 0.55)),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('⚠', style: context.text.titleMedium?.copyWith(color: p.margin)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                message,
                style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
