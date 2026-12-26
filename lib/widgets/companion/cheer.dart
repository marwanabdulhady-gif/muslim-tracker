import 'dart:async';

import 'package:flutter/material.dart';

import '../../logic/companion.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/coach_scenes.dart';
import '../illustrations/figures.dart';
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import 'coach_moment.dart';

/// A small celebration: the coach drops in at the top of the page with one
/// line, and leaves by itself. One at a time, over any page.
class CoachCheer {
  static OverlayEntry? _up;

  static void show(BuildContext context, String line, {CoachMood doing = CoachMood.cheer, bool confetti = true}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;
    _up?.remove();
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _Cheer(
        line: line,
        doing: doing,
        onDone: () {
          if (_up != entry) return;
          entry.remove();
          _up = null;
        },
      ),
    );
    _up = entry;
    overlay.insert(entry);
    if (confetti) Celebration.burst(context, count: 26);
  }
}

/// Shows the coach's line for something just [finished].
void cheerFor(BuildContext context, Finished finished, {required String lang, required bool her, required String name}) {
  final today = DateTime.now();
  CoachCheer.show(
      context,
      cheerLine(finished, today).named(name).of(lang, her: her),
      doing: switch (finished) {
        Finished.prayers => pickDaily(const [CoachMood.happy, CoachMood.flower], today),
        Finished.quran => pickDaily(const [CoachMood.hug, CoachMood.gift], today),
        Finished.task => pickDaily(const [CoachMood.clap, CoachMood.jump, CoachMood.thumb], today),
        Finished.water => pickDaily(const [CoachMood.proud, CoachMood.strong, CoachMood.pour], today),
      },
      confetti: finished != Finished.prayers, // the fifth prayer brings its own
  );
}

class _Cheer extends StatefulWidget {
  final String line;
  final CoachMood doing;
  final VoidCallback onDone;
  const _Cheer({required this.line, required this.doing, required this.onDone});

  @override
  State<_Cheer> createState() => _CheerState();
}

class _CheerState extends State<_Cheer> with SingleTickerProviderStateMixin {
  late final _in = AnimationController(vsync: this, duration: AppMotion.medium)..forward();
  late final Timer _leave = Timer(const Duration(milliseconds: 3200), _go);

  @override
  void initState() {
    super.initState();
    _leave; // starts counting
  }

  void _go() {
    if (mounted) _in.reverse().whenComplete(widget.onDone);
  }

  @override
  void dispose() {
    _leave.cancel();
    _in.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final a = CurvedAnimation(parent: _in, curve: Curves.easeOutBack, reverseCurve: Curves.easeIn);
    return Align(
      alignment: Alignment.topCenter,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: SlideTransition(
            position: Tween(begin: const Offset(0, -1.3), end: Offset.zero).animate(a),
            child: Material(
              type: MaterialType.transparency,
              child: Semantics(
                liveRegion: true,
                child: GestureDetector(
                  onTap: _go,
                  child: DecoratedBox(
                    decoration: BoxDecoration(boxShadow: [BoxShadow(color: p.shadow, blurRadius: 16, offset: const Offset(0, 5))]),
                    child: SketchBorder(
                      color: p.pen,
                      width: 2,
                      seed: 77,
                      fill: p.card,
                      padding: const EdgeInsets.fromLTRB(12, 8, 16, 8),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CoachPicture(CoachScene.proud, size: 104, doing: widget.doing),
                          const SizedBox(width: 12),
                          Flexible(child: InkText(widget.line, style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.35))),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
