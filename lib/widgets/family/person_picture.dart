import 'package:flutter/material.dart';

import '../../data/docs/relatives.dart';
import '../../logic/family_look.dart';
import '../illustrations/base.dart';
import '../illustrations/coach_pose.dart';
import '../illustrations/figures.dart';
import '../journal/sketch.dart';

/// What a relative does, by how they were reached today.
CoachMood moodOfTie(String? way, {bool waits = false}) => switch (way) {
      'call' => CoachMood.call,
      'visit' => CoachMood.hug,
      null => waits ? CoachMood.come : CoachMood.calm,
      _ => CoachMood.happy,
    };

/// One of the user's people, drawn like the coach on a disc of their colour.
/// Still unless it [moves], so that a full page of them stays calm.
class PersonPicture extends StatelessWidget {
  final Relative person;
  final Color ink;
  final double size;
  final CoachMood mood;
  final bool moves, close;
  const PersonPicture(this.person, {super.key, required this.ink, this.size = 96, this.mood = CoachMood.calm, this.moves = false, this.close = false});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: TickerMode(
          enabled: moves,
          child: Illustration(
            key: ValueKey((mood, person.look, person.relation, person.her, ink)),
            painter: coachPainter(
              isHer(person) ? FigureStyle.woman : FigureStyle.man,
              mood: mood,
              look: lookOf(person),
              sky: Color.lerp(ink, Colors.white, 0.72),
              close: close,
              full: !close,
            ),
            color: ink,
            size: size,
            period: coachLoop,
            smooth: true,
            still: coachStill,
          ),
        ),
      );
}

/// A line drawn by hand, for under a name.
class InkLine extends CustomPainter {
  final Color color;
  final double width;
  const InkLine(this.color, {this.width = 3});

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(
      Path()
        ..moveTo(width, size.height * 0.55)
        ..quadraticBezierTo(size.width * 0.4, size.height * 0.2, size.width - width, size.height * 0.5),
      Sketch.pen(color, width: width));

  @override
  bool shouldRepaint(InkLine old) => old.color != color || old.width != width;
}
