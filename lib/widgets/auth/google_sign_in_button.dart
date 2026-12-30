import 'package:flutter/material.dart';

import '../../theme/app_palette.dart';
import '../journal/sketch.dart';

/// The white "sign in with Google" button used on the sign-in and sign-up
/// pages. Drawn with the same sketched border as [InkButton] so it sits
/// comfortably on the journal page, but kept white with Google's
/// multicoloured «G» so it reads as Google at a glance.
class GoogleSignInButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  const GoogleSignInButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.loading = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: loading ? null : onPressed,
        child: SketchBorder(
          color: p.ink,
          width: 2,
          seed: 87,
          fill: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Center(
            child: loading
                ? SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: p.ink),
                  )
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const GoogleGLogo(size: 22),
                      const SizedBox(width: 10),
                      Text(label, style: context.text.headlineSmall?.copyWith(color: const Color(0xFF1F1F1F), height: 1.1)),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// «or» between the email form and the Google button: a faded line, the
/// word, another line.
class AuthDivider extends StatelessWidget {
  final String text;

  const AuthDivider({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      children: [
        Expanded(child: Divider(color: p.muted.withValues(alpha: 0.5), thickness: 1)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(text, style: context.text.bodyMedium?.copyWith(color: p.muted)),
        ),
        Expanded(child: Divider(color: p.muted.withValues(alpha: 0.5), thickness: 1)),
      ],
    );
  }
}

/// Google's multicoloured «G», drawn from four arcs and the blue bar —
/// the official marks, without shipping an SVG asset.
class GoogleGLogo extends StatelessWidget {
  final double size;

  const GoogleGLogo({super.key, this.size = 22});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(size),
        painter: _GoogleGPainter(),
      ),
    );
  }
}

class _GoogleGPainter extends CustomPainter {
  // Colours of the official Google «G».
  static const _blue = Color(0xFF4285F4);
  static const _red = Color(0xFFEA4335);
  static const _yellow = Color(0xFFFBBC05);
  static const _green = Color(0xFF34A853);

  @override
  void paint(Canvas canvas, Size size) {
    final strokeWidth = size.width * 0.18;
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.36;
    final rect = Rect.fromCircle(center: center, radius: radius);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;

    double deg(double d) => d * 3.141592653589793 / 180;

    // Clockwise from 3 o'clock. The ring stays open on the right, where the
    // blue bar sits: blue above it, red across the top, yellow down the
    // lower left, green along the bottom.
    arcPaint.color = _blue;
    canvas.drawArc(rect, deg(-75), deg(37), false, arcPaint);
    arcPaint.color = _red;
    canvas.drawArc(rect, deg(198), deg(87), false, arcPaint);
    arcPaint.color = _yellow;
    canvas.drawArc(rect, deg(138), deg(60), false, arcPaint);
    arcPaint.color = _green;
    canvas.drawArc(rect, deg(48), deg(90), false, arcPaint);

    final bar = Paint()..color = _blue;
    canvas.drawRect(
      Rect.fromLTRB(
        center.dx,
        center.dy - strokeWidth / 2,
        center.dx + radius + strokeWidth / 2,
        center.dy + strokeWidth / 2,
      ),
      bar,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
