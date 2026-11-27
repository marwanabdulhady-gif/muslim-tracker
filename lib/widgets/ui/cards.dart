import 'package:flutter/material.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import 'motion.dart';

/// A dashboard section drawn as a paper note taped onto the journal page:
/// handwritten title with a squiggle underline, a pen-loop progress ring,
/// then the content.
class SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? emoji;
  final Color color;
  final double? progress;
  final Widget? trailing;
  final Widget child;
  final int index;
  final PaperKind paper;
  final Color? tint;

  const SectionCard({
    super.key,
    required this.title,
    required this.color,
    required this.child,
    this.subtitle,
    this.icon,
    this.emoji,
    this.progress,
    this.trailing,
    this.index = 0,
    this.paper = PaperKind.plain,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return JournalNote(
      index: index,
      paper: paper,
      tint: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconBadge(icon: icon, emoji: emoji, color: color, seed: index),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.headlineSmall?.copyWith(color: p.ink, height: 1.15)),
                    Squiggle(color: color.withValues(alpha: 0.7), width: 70, seed: index),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          subtitle!,
                          style: context.text.bodySmall?.copyWith(color: p.muted),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) trailing!,
              if (progress != null)
                SketchRing(
                  progress: progress!,
                  size: 50,
                  stroke: 2.6,
                  color: color,
                  track: p.border.withValues(alpha: 0.6),
                  seed: index + 3,
                  child: Text(
                    '${(progress! * 100).round()}%',
                    style: context.text.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w800),
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          child,
        ],
      ),
    );
  }
}

/// An ink doodle: icon or emoji inside a hand-drawn circle.
class IconBadge extends StatelessWidget {
  final IconData? icon;
  final String? emoji;
  final Color color;
  final double size;
  final bool filled;
  final int seed;

  const IconBadge({
    super.key,
    this.icon,
    this.emoji,
    required this.color,
    this.size = 42,
    this.filled = false,
    this.seed = 0,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _DoodleCirclePainter(color, filled, seed),
        child: Center(
          child: emoji != null
              ? Text(emoji!, style: TextStyle(fontSize: size * 0.46))
              : Icon(icon, color: filled ? Colors.white : color, size: size * 0.5),
        ),
      ),
    );
  }
}

class _DoodleCirclePainter extends CustomPainter {
  final Color color;
  final bool filled;
  final int seed;
  _DoodleCirclePainter(this.color, this.filled, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 2;
    final path = Sketch.circle(c, r, seed + 40, overshoot: 0.1);
    if (filled) canvas.drawPath(path, Paint()..color = color);
    canvas.drawPath(path, Sketch.pen(color.withValues(alpha: 0.85), width: 1.6));
  }

  @override
  bool shouldRepaint(_DoodleCirclePainter old) => old.color != color || old.filled != filled;
}

/// Journal-style group heading: highlighted handwritten word between dashes.
class GroupLabel extends StatelessWidget {
  final String text;
  const GroupLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 18, AppSpace.page, 14),
      child: Row(
        children: [
          Highlight(
            color: p.highlighter,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(text, style: context.text.headlineSmall?.copyWith(color: p.ink)),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: CustomPaint(
              size: const Size(double.infinity, 2),
              painter: _DashPainter(p.border),
            ),
          ),
        ],
      ),
    );
  }
}

class _DashPainter extends CustomPainter {
  final Color color;
  _DashPainter(this.color);
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Sketch.pen(color, width: 1.4);
    for (double x = 0; x < size.width; x += 10) {
      canvas.drawLine(Offset(x, 1), Offset(x + 5, 1), paint);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

/// A sticker-like tile: dashed pencil outline when empty, colored in with
/// marker and a pen tick when done.
class CheckTile extends StatelessWidget {
  final String label;
  final String? emoji;
  final IconData? icon;
  final Color color;
  final bool checked;
  final VoidCallback onTap;
  final String? caption;
  final bool large;
  final int seed;

  const CheckTile({
    super.key,
    required this.label,
    required this.color,
    required this.checked,
    required this.onTap,
    this.emoji,
    this.icon,
    this.caption,
    this.large = false,
    this.seed = 0,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      checked: checked,
      label: label,
      child: TapScale(
        onTap: onTap,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: checked ? 1 : 0),
          duration: AppMotion.medium,
          curve: AppMotion.emphasized,
          builder: (context, t, _) => CustomPaint(
            painter: _StickerPainter(t, color, p.border, seed + label.length),
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: large ? 14 : 10),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Transform.rotate(
                          angle: t * (seed.isEven ? -0.12 : 0.12),
                          child: Transform.scale(
                            scale: 1 + 0.12 * t,
                            child: emoji != null
                                ? Text(emoji!, style: TextStyle(fontSize: large ? 32 : 26))
                                : Icon(icon, size: large ? 30 : 24, color: color),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          label,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.15),
                        ),
                        if (caption != null)
                          Text(caption!, style: context.text.labelSmall?.copyWith(color: p.muted)),
                      ],
                    ),
                  ),
                  PositionedDirectional(
                    top: -4,
                    end: -2,
                    child: SketchCheckbox(checked: checked, color: color, boxColor: Colors.transparent, size: 24),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StickerPainter extends CustomPainter {
  final double t;
  final Color color, border;
  final int seed;
  _StickerPainter(this.t, this.color, this.border, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(3);
    if (t > 0) {
      // marker fill sweeps in
      canvas.save();
      canvas.clipRect(Rect.fromLTWH(0, 0, size.width * t, size.height));
      canvas.drawPath(Sketch.rect(r, seed, amp: 1), Paint()..color = color.withValues(alpha: 0.22));
      canvas.restore();
    }
    final path = Sketch.rect(r, seed, amp: 1.1);
    final pen = Sketch.pen(Color.lerp(border, color, t)!, width: 1.4 + t * 0.6);
    if (t < 0.5) {
      for (final m in path.computeMetrics()) {
        for (double d = 0; d < m.length; d += 9) {
          canvas.drawPath(m.extractPath(d, d + 5), pen);
        }
      }
    } else {
      canvas.drawPath(path, pen);
    }
  }

  @override
  bool shouldRepaint(_StickerPainter old) => old.t != t || old.color != color;
}

/// One line on the ruled page: pen checkbox + handwritten label,
/// highlighted with marker when done.
class CheckRow extends StatelessWidget {
  final String label;
  final String? subtitle;
  final IconData? icon;
  final String? emoji;
  final Color color;
  final bool checked;
  final VoidCallback onTap;

  const CheckRow({
    super.key,
    required this.label,
    required this.color,
    required this.checked,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.emoji,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TapScale(
      onTap: onTap,
      scale: 0.98,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            SketchCheckbox(checked: checked, color: color, boxColor: p.ink.withValues(alpha: 0.7), size: 28),
            const SizedBox(width: 10),
            if (emoji != null) ...[
              Text(emoji!, style: const TextStyle(fontSize: 20)),
              const SizedBox(width: 6),
            ] else if (icon != null) ...[
              Icon(icon, size: 20, color: color),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Highlight(
                      color: color.withValues(alpha: 0.25),
                      on: checked,
                      child: Text(label, style: context.text.titleMedium?.copyWith(color: p.ink)),
                    ),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: context.text.bodySmall?.copyWith(color: p.muted)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Kept for callers: a pen checkbox.
class AnimatedCheck extends StatelessWidget {
  final bool checked;
  final Color color;
  final double size;
  const AnimatedCheck({super.key, required this.checked, required this.color, this.size = 28});

  @override
  Widget build(BuildContext context) =>
      SketchCheckbox(checked: checked, color: color, boxColor: context.palette.ink.withValues(alpha: 0.7), size: size);
}

/// Empty page: a sticky note with a doodle and a kind message.
class EmptyState extends StatelessWidget {
  final String title;
  final String message;
  final IconData icon;

  const EmptyState({super.key, required this.title, required this.message, this.icon = Icons.edit_note_rounded});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          StickyNote(
            angle: -0.04,
            child: SizedBox(
              width: 220,
              child: Column(
                children: [
                  Icon(icon, size: 44, color: const Color(0xFF6B5A2E)),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: context.text.headlineSmall?.copyWith(color: const Color(0xFF3B3320)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 22),
          Text(
            message,
            textAlign: TextAlign.center,
            style: context.text.bodyLarge?.copyWith(color: p.muted),
          ),
        ],
      ),
    );
  }
}
