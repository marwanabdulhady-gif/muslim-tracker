import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../logic/ambience.dart';
import 'flipbook.dart';
import 'sheep.dart';

/// The Eid sheep by itself, wherever the coach is: it eats, hops along when the
/// coach walks, and is glad when it's stroked. Its feet are at the bottom of
/// the middle; it looks left, or right when [flipped].
class SheepPet extends StatefulWidget {
  static const box = Size(104, 84);

  final Ambience around;
  final bool hops, flipped;
  final double scale;
  const SheepPet({super.key, required this.around, this.hops = false, this.flipped = false, this.scale = 1});

  @override
  State<SheepPet> createState() => _SheepPetState();
}

class _SheepPetState extends State<SheepPet> with FlipbookState {
  static const _joy = 24; // pages
  int? _loved;

  @override
  Widget build(BuildContext context) {
    final around = widget.around, feast = around.feast, still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return SizedBox.fromSize(
      size: SheepPet.box * widget.scale,
      child: Transform.flip(
        flipX: widget.flipped,
        child: GestureDetector(
          onTap: () {
            HapticFeedback.lightImpact();
            setState(() => _loved = page.value);
          },
          child: RepaintBoundary(
            child: AnimatedBuilder(
              animation: page,
              builder: (context, _) {
                final p = _loved == null ? null : (page.value - _loved!) / _joy, loved = p == null || p > 1 ? null : p;
                return CustomPaint(
                  painter: SheepPainter(
                    at: Offset(SheepPet.box.width * 0.56, SheepPet.box.height - 6),
                    growth: feast.sheep ?? 0,
                    t: still ? 1.2 : page.value / 10 * around.pace,
                    mood: widget.hops || (loved != null && !around.resting) ? SheepMood.hopping : SheepMood.chewing,
                    ribbon: feast.dressed,
                    henna: feast.dressed && (feast.customs?.henna ?? false),
                    kohl: feast.dressed && (feast.customs?.kohl ?? false),
                    loved: loved,
                    width: SheepPet.box.width,
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
