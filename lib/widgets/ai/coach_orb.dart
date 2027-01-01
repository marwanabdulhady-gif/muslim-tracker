import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/next_step.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../dashboard/overview.dart' show ZoomRoute;
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../sky/coach_stage.dart' show coachOutProvider;
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import 'ai_widgets.dart';
import 'next_step_card.dart';
import 'quick_actions.dart';

/// The coach in a round paper seal beside the tabs. The pen ring around it
/// fills with the day; tapping opens the coach out of the circle.
class CoachOrb extends ConsumerWidget {
  static const size = 66.0;
  const CoachOrb({super.key});

  void _open(BuildContext context) {
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? Rect.zero : box.localToGlobal(Offset.zero) & box.size;
    Navigator.of(context).push(ZoomRoute(origin: origin, builder: (_) => const CoachScreen()));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final score = DayScore.of(
      ref.watch(dailyEntryProvider),
      role,
      habits: role == UserRole.child ? null : ref.watch(habitsProvider),
    );
    return Semantics(
      button: true,
      label: AppLocalizations.of(context).get('coachTitle'),
      onLongPressHint: AppLocalizations.of(context).get('quickActions'),
      child: TapScale(
        onTap: () => _open(context),
        onLongPress: () => showQuickActions(context, ref),
        scale: 0.9,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: p.card,
            boxShadow: [BoxShadow(color: p.shadow, blurRadius: 12, offset: const Offset(0, 4))],
          ),
          child: SketchRing(
            progress: score.progress,
            size: size,
            stroke: 3,
            color: p.accent,
            track: p.border,
            seed: 24,
            // away while it's out on the page
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 180),
              opacity: ref.watch(coachOutProvider) ? 0 : 1,
              child: ClipOval(child: CoachAvatar(size: size - 14, mood: moodForToday(ref))),
            ),
          ),
        ),
      ),
    );
  }
}

/// The coach speaking up from its circle with the next step.
class CoachBubble extends ConsumerWidget {
  final NextStep step;
  final VoidCallback onClose;
  const CoachBubble({super.key, required this.step, required this.onClose});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      liveRegion: true,
      child: CustomPaint(
        painter: _BubblePainter(p.card, p.border, p.shadow, rtl),
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 12, 6, 22),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${step.emoji} ${stepText(l10n, step, her: ref.watch(speaksToHerProvider), tone: ref.watch(coachToneProvider(step.id)), name: ref.watch(companionPrefsProvider).name)}', style: context.text.bodyLarge?.copyWith(height: 1.4)),
                    if (step.action != null) ...[
                      const SizedBox(height: 8),
                      PaperButton(
                        label: l10n.get(step.action!.label),
                        onTap: () {
                          runStep(context, ref, step);
                          onClose();
                        },
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                tooltip: l10n.get('nsLater'),
                icon: Doodle(Icons.close_rounded, size: 18, color: p.muted),
                onPressed: onClose,
              ),
            ],
          ),
        ),
      ),
    )
        .animate()
        .fadeIn(duration: 200.ms)
        .scaleXY(
          begin: 0.6,
          duration: 420.ms,
          curve: Curves.easeOutBack,
          alignment: rtl ? Alignment.bottomLeft : Alignment.bottomRight,
        );
  }
}

/// A rounded slip of paper whose tail points down at the coach's circle.
class _BubblePainter extends CustomPainter {
  final Color paper, line, shadow;
  final bool rtl;
  _BubblePainter(this.paper, this.line, this.shadow, this.rtl);

  @override
  void paint(Canvas canvas, Size size) {
    const tail = 10.0;
    final x = rtl ? CoachOrb.size / 2 : size.width - CoachOrb.size / 2;
    final body = Path()
      ..addRRect(RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, size.width, size.height - tail),
        const Radius.circular(AppRadius.lg),
      ));
    final tip = Path()
      ..moveTo(x - 9, size.height - tail - 1)
      ..quadraticBezierTo(x - 1, size.height - tail + 2, x, size.height)
      ..quadraticBezierTo(x + 3, size.height - tail + 2, x + 9, size.height - tail - 1)
      ..close();
    final path = Path.combine(PathOperation.union, body, tip);
    canvas.drawShadow(path, shadow.withValues(alpha: 0.5), 6, false);
    canvas.drawPath(path, Paint()..color = paper);
    canvas.drawPath(path, Sketch.pen(line, width: 1.4));
  }

  @override
  bool shouldRepaint(_BubblePainter old) => old.paper != paper || old.line != line || old.rtl != rtl;
}
