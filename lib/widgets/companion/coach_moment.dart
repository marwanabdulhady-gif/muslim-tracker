import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/coach_look.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../ai/ai_widgets.dart';
import '../illustrations/base.dart';
import '../illustrations/coach_pose.dart';
import '../illustrations/coach_scenes.dart';
import '../illustrations/figures.dart';
import '../journal/cover.dart';

/// The user's coach, dressed as they like, in one of its little scenes.
class CoachPicture extends ConsumerWidget {
  final CoachScene scene;
  final double size;
  final CoachLook? look; // to try one on; otherwise the user's own
  final CoachMood? doing; // something else than usual in that scene
  final bool? her; // for someone else than the coach
  const CoachPicture(this.scene, {super.key, this.size = 200, this.look, this.doing, this.her});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = switch (ref.watch(userRoleProvider)) {
      _ when her != null => her! ? FigureStyle.woman : FigureStyle.man,
      UserRole.adultFemale => FigureStyle.woman,
      UserRole.child => FigureStyle.kid,
      _ => FigureStyle.man,
    };
    return ExcludeSemantics(
      child: Illustration(
        key: ValueKey(doing),
        painter: coachScenePainter(scene, style, look ?? ref.watch(coachLookProvider), ref.watch(coachSkyProvider), doing),
        color: coachColor,
        size: size,
        period: doing?.loop ?? coachLoop,
        smooth: true,
        still: coachStill,
      ),
    );
  }
}

/// A page, or part of one, with nothing on it but the coach, a line, and at
/// most one thing to do.
class CoachMoment extends StatelessWidget {
  final CoachScene scene;
  final CoachMood? doing;
  final String title;
  final String? line;
  final double size;
  final String? button;
  final VoidCallback? onPressed;

  const CoachMoment({super.key, required this.scene, this.doing, required this.title, this.line, this.size = 200, this.button, this.onPressed});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CoachPicture(scene, size: size, doing: doing),
        const SizedBox(height: 18),
        Text(title, textAlign: TextAlign.center, style: bigTitle(context)),
        if (line != null) ...[
          const SizedBox(height: 8),
          Text(line!, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5)),
        ],
        if (button != null) ...[
          const SizedBox(height: 28),
          InkButton(label: button!, onPressed: onPressed),
        ],
      ],
    );
  }
}

/// The one line a page is about: thick and friendly, read at a glance.
TextStyle bigTitle(BuildContext context, {Color? color, double size = 28}) =>
    context.text.titleSmall!.copyWith(color: color ?? context.palette.ink, fontSize: size, height: 1.35);
