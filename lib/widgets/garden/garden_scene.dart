import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/companion_provider.dart';
import '../illustrations/coach.dart' show CoachMood;
import '../sky/page_scene.dart' show CoachWhole;
import '../sky/sky_strip.dart' show coachFigure;
import 'garden_card.dart';

/// The land round the house across the page, as it is from outside, and the
/// coach watering it from the lane.
class GardenScene extends ConsumerWidget {
  static const _crop = Rect.fromLTWH(-34, 312, 368, 378);
  const GardenScene({super.key});

  static double heightFor(double width) => width * _crop.height / _crop.width;

  @override
  Widget build(BuildContext context, WidgetRef ref) => AspectRatio(
        aspectRatio: _crop.width / _crop.height,
        child: FittedBox(
          child: SizedBox.fromSize(
            size: _crop.size,
            child: Stack(children: [
              const Positioned.fill(child: GardenView(crop: _crop)),
              Positioned(
                left: 246,
                top: 226,
                child: ExcludeSemantics(
                  child: CoachWhole(style: coachFigure(ref), look: ref.watch(coachLookProvider), mood: CoachMood.pour, size: 116, sits: false),
                ),
              ),
            ]),
          ),
        ),
      );
}
