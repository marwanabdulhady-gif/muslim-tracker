import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../../factories/section_factory.dart';
import '../../screens/section_screen.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../illustrations/base.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';

/// The whole day on one page: every section as a small taped note.
/// Tapping a note zooms into that section.
class OverviewGrid extends StatelessWidget {
  final List<SectionDef> sections;
  const OverviewGrid({super.key, required this.sections});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 0, AppSpace.page, 0),
      child: LayoutBuilder(builder: (context, c) {
        const gap = 14.0;
        final half = (c.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap + 4,
          children: [
            for (var i = 0; i < sections.length; i++)
              SizedBox(
                width: sections[i].wide ? c.maxWidth : half,
                child: OverviewTile(def: sections[i], index: i, all: sections)
                    .animate(delay: (55 * i).ms)
                    .fadeIn(duration: 320.ms)
                    .scaleXY(begin: 0.92, end: 1, duration: 380.ms, curve: Curves.easeOutBack),
              ),
          ],
        );
      }),
    );
  }
}

class OverviewTile extends StatelessWidget {
  final SectionDef def;
  final int index;
  final List<SectionDef> all;
  const OverviewTile({super.key, required this.def, required this.index, required this.all});

  void _open(BuildContext context) {
    HapticFeedback.lightImpact();
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? Rect.zero : box.localToGlobal(Offset.zero) & box.size;
    Navigator.of(context).push(ZoomRoute(
      origin: origin,
      builder: (_) => SectionScreen(initialId: def.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final done = (def.progress ?? 0) >= 1;
    final tilt = const [-0.012, 0.01, -0.006, 0.014, -0.01, 0.006][index % 6];
    final tape = p.tapes[index % p.tapes.length];

    return Semantics(
      button: true,
      label: '${def.title}: ${def.summary}',
      onTap: () => _open(context),
      child: GestureDetector(
        onTap: () => _open(context),
        child: Transform.rotate(
          angle: tilt,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                padding: const EdgeInsets.fromLTRB(10, 14, 10, 10),
                decoration: BoxDecoration(
                  color: done ? Color.alphaBlend(def.color.withValues(alpha: 0.08), p.card) : p.card,
                  borderRadius: BorderRadius.circular(3),
                  boxShadow: [BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(0, 4))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: def.painter != null
                              ? Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: Illustration(
                                    painter: def.painter!,
                                    color: def.color,
                                    size: def.wide ? 70 : 62,
                                    done: done,
                                    period: const Duration(seconds: 5),
                                  ),
                                )
                              : Align(
                                  alignment: AlignmentDirectional.centerStart,
                                  child: AnimatedEmoji(def.emoji ?? '📝', motion: EmojiMotion.float, size: 34, active: done),
                                ),
                        ),
                        if (def.progress != null)
                          SketchRing(
                            progress: def.progress!,
                            size: 40,
                            stroke: 2.6,
                            color: def.color,
                            track: p.border.withValues(alpha: 0.5),
                            seed: index + 11,
                            child: done
                                ? SketchCheckbox(checked: true, color: def.color, boxColor: Colors.transparent, size: 22)
                                : Text('${(def.progress! * 100).round()}%',
                                    style: context.text.labelSmall?.copyWith(color: def.color, fontWeight: FontWeight.w800)),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(def.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.15)),
                    Squiggle(color: def.color.withValues(alpha: 0.6), width: 50, height: 6, seed: index),
                    const SizedBox(height: 2),
                    Text(def.summary,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.3)),
                  ],
                ),
              ),
              PositionedDirectional(
                top: -9,
                start: index.isEven ? 14 : null,
                end: index.isEven ? null : 14,
                child: WashiTape(color: tape, width: 54, height: 18, angle: index.isEven ? -0.1 : 0.08, pattern: index % 3),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Zooms a page out of the tile it was opened from (and back into it).
class ZoomRoute<T> extends PageRouteBuilder<T> {
  final Rect origin;
  final WidgetBuilder builder;

  ZoomRoute({required this.origin, required this.builder})
      : super(
          transitionDuration: AppMotion.page,
          reverseTransitionDuration: const Duration(milliseconds: 420),
          opaque: false,
          barrierColor: Colors.black26,
          pageBuilder: (context, a, s) => builder(context),
        );

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) {
    final size = MediaQuery.sizeOf(context);
    final full = Offset.zero & size;
    final from = origin == Rect.zero ? full.deflate(size.shortestSide * 0.2) : origin;
    final curved = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return AnimatedBuilder(
      animation: curved,
      child: child,
      builder: (context, child) {
        final t = curved.value;
        final r = Rect.lerp(from, full, t)!;
        return Stack(
          children: [
            Positioned.fromRect(
              rect: r,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(18 * (1 - t)),
                child: FittedBox(
                  fit: BoxFit.cover,
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    width: size.width,
                    height: size.height,
                    child: Opacity(opacity: Curves.easeIn.transform((t * 1.6).clamp(0.0, 1.0)), child: child),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
