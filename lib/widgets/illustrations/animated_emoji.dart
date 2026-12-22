import 'dart:math' as math;
import 'package:flutter/material.dart';

import '../journal/doodle_icons.dart';

enum EmojiMotion { still, bounce, wiggle, float, spin, pulse, sleep, write, steam, ring }

/// A drawing that moves like a flip book: a few frames a second, each traced
/// by a slightly different hand. It is pencil until [active], which colours it
/// in.
class AnimatedEmoji extends StatefulWidget {
  final String emoji;
  final EmojiMotion motion;
  final double size;
  final bool active;
  final Color? color;

  const AnimatedEmoji(this.emoji, {super.key, this.motion = EmojiMotion.bounce, this.size = 28, this.active = false, this.color});

  @override
  State<AnimatedEmoji> createState() => _AnimatedEmojiState();
}

class _AnimatedEmojiState extends State<AnimatedEmoji> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: 1600 + widget.emoji.hashCode % 900),
  )
    ..addListener(_turn)
    ..repeat();

  /// Frames of the loop; the drawing only changes this many times.
  late final int _frames = (_c.duration!.inMilliseconds / 85).round();
  final _frame = ValueNotifier(0);

  void _turn() => _frame.value = (_c.value * _frames).floor() % _frames;

  @override
  void dispose() {
    _c.dispose();
    _frame.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final s = widget.size;
    final still = widget.motion == EmojiMotion.still;
    return RepaintBoundary(
      child: SizedBox(
        width: still ? s * 1.08 : s * 1.5,
        height: still ? s * 1.08 : s * 1.4,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: widget.active ? 1 : 0),
          duration: const Duration(milliseconds: 700),
          curve: Curves.easeInOut,
          builder: (context, colour, _) => AnimatedBuilder(
            animation: _frame,
            builder: (context, _) {
              final t = reduce ? 0.0 : _frame.value / _frames;
              final k = widget.active ? 1.0 : 0.45;
              final w = math.sin(t * 2 * math.pi);
              Widget e =
                  EmojiGlyph(widget.emoji, size: s * 1.08, color: widget.color, colour: colour, hand: reduce ? 0 : (_frame.value ~/ 2) % 3);
              final extras = <Widget>[];
              switch (widget.motion) {
                case EmojiMotion.still:
                  break;
                case EmojiMotion.bounce:
                  final b = -(1 - (2 * t - 1).abs()) * s * 0.25 * k;
                  e = Transform.translate(
                    offset: Offset(0, b),
                    child: Transform.scale(scaleY: 1 - 0.06 * k * (b == 0 ? 1 : 0), child: e),
                  );
                  break;
                case EmojiMotion.wiggle:
                  e = Transform.rotate(angle: w * 0.18 * k, child: e);
                  break;
                case EmojiMotion.float:
                  e = Transform.translate(offset: Offset(0, w * s * 0.08 * (k + 0.3)), child: e);
                  break;
                case EmojiMotion.spin:
                  e = Transform.rotate(angle: t * 2 * math.pi * (widget.active ? 1 : 0.25), child: e);
                  break;
                case EmojiMotion.pulse:
                  e = Transform.scale(scale: 1 + 0.1 * k * w.abs(), child: e);
                  break;
                case EmojiMotion.ring:
                  final on = (t % 0.5) < 0.22;
                  e = Transform.rotate(angle: on ? math.sin(t * 80) * 0.25 * k : 0, child: e);
                  break;
                case EmojiMotion.sleep:
                  e = Transform.scale(scale: 1 + 0.04 * w, child: e);
                  for (var i = 0; i < 3; i++) {
                    final p = (t + i / 3) % 1;
                    extras.add(Positioned(
                      right: s * 0.05 - p * s * 0.2,
                      top: s * 0.3 - p * s * 0.45,
                      child: Opacity(
                        opacity: (1 - p) * k,
                        child: Text('z',
                            style: TextStyle(fontSize: s * (0.25 + 0.2 * p), fontWeight: FontWeight.w900, color: const Color(0xFF6B7AA6))),
                      ),
                    ));
                  }
                  break;
                case EmojiMotion.write:
                  e = Transform.translate(
                      offset: Offset(w * s * 0.12, (math.cos(t * 4 * math.pi)) * s * 0.04), child: Transform.rotate(angle: -0.2, child: e));
                  break;
                case EmojiMotion.steam:
                  e = Transform.scale(scale: 1 + 0.03 * w, child: e);
                  for (var i = 0; i < 2; i++) {
                    final p = (t + i / 2) % 1;
                    extras.add(Positioned(
                      left: s * (0.45 + i * 0.25) + math.sin(p * 6) * 3,
                      top: s * 0.05 - p * s * 0.35,
                      child: Opacity(
                        opacity: (1 - p) * 0.7 * k,
                        child: Container(
                            width: 4,
                            height: 8,
                            decoration: BoxDecoration(color: Colors.grey.shade400, borderRadius: BorderRadius.circular(4))),
                      ),
                    ));
                  }
                  break;
              }
              return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [e, ...extras]);
            },
          ),
        ),
      ),
    );
  }
}
