import 'package:flutter/material.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import 'motion.dart';
import '../journal/doodle_icons.dart';

/// A dashboard section drawn as a paper note taped onto the journal page.
///
/// Like the printed journal: a large animated illustration, the title in a
/// dark ink pill, and a round check that fills with progress and gets ticked
/// when the whole section is done.
class SectionCard extends StatelessWidget {
  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? emoji;
  final Widget? illustration;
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
    this.illustration,
    this.progress,
    this.trailing,
    this.index = 0,
    this.paper = PaperKind.plain,
    this.tint,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final done = (progress ?? 0) >= 1;
    return JournalNote(
      index: index,
      paper: paper,
      tint: tint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              if (illustration != null)
                illustration!
              else
                IconBadge(icon: icon, emoji: emoji, color: color, seed: index),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TitlePill(title: title, color: p.isKid ? color : p.ink, progress: progress, done: done, check: color),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsetsDirectional.only(top: 6, start: 6),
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
            ],
          ),
          const SizedBox(height: AppSpace.lg),
          child,
        ],
      ),
    );
  }
}

/// Dark pill with the section name and a round check at its end
/// (progress ring around it, ticked when complete) — as in the printed journal.
class TitlePill extends StatelessWidget {
  final String title;
  final Color color;
  final Color check;
  final double? progress;
  final bool done;

  const TitlePill({
    super.key,
    required this.title,
    required this.color,
    required this.check,
    this.progress,
    this.done = false,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final onPill = context.isDark && !p.isKid ? p.paper : Colors.white;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Container(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 3, 30, 5),
            decoration: BoxDecoration(
              color: context.isDark && !p.isKid ? p.ink : color,
              borderRadius: BorderRadius.circular(AppRadius.pill),
              boxShadow: [BoxShadow(color: p.shadow, blurRadius: 4, offset: const Offset(0, 2))],
            ),
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.titleLarge?.copyWith(color: onPill, height: 1.2),
            ),
          ),
        ),
        if (progress != null)
          Transform.translate(
            offset: Offset(Directionality.of(context) == TextDirection.rtl ? 22 : -22, 0),
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: p.card,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: p.shadow, blurRadius: 4)],
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SketchRing(
                    progress: progress!,
                    size: 44,
                    stroke: 3,
                    color: check,
                    track: p.border.withValues(alpha: 0.5),
                    seed: title.length,
                  ),
                  AnimatedSwitcher(
                    duration: AppMotion.medium,
                    transitionBuilder: (c, a) => ScaleTransition(scale: a, child: c),
                    child: done
                        ? SketchCheckbox(
                            key: const ValueKey(1),
                            checked: true,
                            color: check,
                            boxColor: Colors.transparent,
                            size: 26,
                          )
                        : Text(
                            '${((progress ?? 0) * 100).round()}%',
                            key: const ValueKey(0),
                            style: context.text.labelSmall?.copyWith(color: check, fontWeight: FontWeight.w800),
                          ),
                  ),
                ],
              ),
            ),
          ),
      ],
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
              ? EmojiGlyph(emoji!, size: (size * 0.46) * 1.1)
              : Doodle(icon, color: filled ? Colors.white : color, size: size * 0.5),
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
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 18, AppSpace.page, 14),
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
  final Widget? art;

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
    this.art,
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
                            child: art ??
                                (emoji != null
                                    ? EmojiGlyph(emoji!, size: (large ? 32 : 26) * 1.1)
                                    : Doodle(icon, size: large ? 30 : 24, color: color)),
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
              EmojiGlyph(emoji!, size: (20) * 1.1),
              const SizedBox(width: 6),
            ] else if (icon != null) ...[
              Doodle(icon, size: 20, color: color),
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

  /// Optional next step. An empty state that only explains itself leaves
  /// her to find the door; one button takes her through it.
  final String? actionLabel;
  final VoidCallback? onAction;

  const EmptyState({
    super.key,
    required this.title,
    required this.message,
    this.icon = Icons.edit_note_rounded,
    this.actionLabel,
    this.onAction,
  });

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
                  Doodle(icon, size: 44, color: NoteInk.mutedOnPaper),
                  const SizedBox(height: 8),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: context.text.headlineSmall?.copyWith(color: NoteInk.onPaper),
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
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onAction,
              style: FilledButton.styleFrom(minimumSize: const Size(48, 52)),
              child: Text(actionLabel!),
            ),
          ],
        ],
      ),
    );
  }
}
