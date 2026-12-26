import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../screens/calm_screen.dart';
import '../../screens/swap_screen.dart';
import '../../theme/app_palette.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../ui/paper_button.dart';
import 'ai_widgets.dart';
import 'held_back_sheet.dart';

/// What a long press on the coach's circle offers: talk, write what I did,
/// a glass of water, or help with a hard moment.
Future<void> showQuickActions(BuildContext context, WidgetRef ref) {
  final l10n = AppLocalizations.of(context);
  HapticFeedback.mediumImpact();
  void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  final actions = <(String, String, VoidCallback)>[
    ('💬', l10n.get('coachTitle'), () => open(const CoachScreen())),
    ('✍️', l10n.get('logMode'), () => open(const CoachScreen(initialLogMode: true))),
    (
      '💧',
      '+1 ${l10n.get('water')}',
      () {
        final cups = ref.read(dailyEntryProvider).waterIntake;
        ref.read(dailyEntryProvider.notifier).updateWaterIntake((cups + 1).clamp(0, 30));
      }
    ),
    if (ref.read(userRoleProvider) != UserRole.child) ('🧩', l10n.get('heldTitle'), () => showHeldBack(context, ref)),
    ('☁️', l10n.get('calmQuick'), () => CalmScreen.open(context)),
    ('🌿', l10n.get('urgeTitle'), () => showUrgeTimer(context)),
    if (ref.read(userRoleProvider) != UserRole.child) ('🤝', l10n.get('swTitle', her: ref.read(speaksToHerProvider)), () => SwapScreen.open(context)),
  ];
  return _sheet(
    context,
    (sheet) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final (emoji, label, run) in actions)
          ListTile(
            leading: EmojiGlyph(emoji, size: 26),
            title: Text(label, style: context.text.titleMedium?.copyWith(color: context.palette.ink)),
            onTap: () {
              Navigator.of(sheet).pop();
              run();
            },
          ),
      ],
    ),
  );
}

/// Ninety seconds until an urge passes.
Future<void> showUrgeTimer(BuildContext context) => _sheet(context, (_) => const UrgeTimer());

Future<void> _sheet(BuildContext context, WidgetBuilder builder) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.card,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 20), child: builder(sheet)),
      ),
    );

/// Ninety seconds for an urge to pass: a pen ring that empties, and no lecture.
class UrgeTimer extends StatefulWidget {
  const UrgeTimer({super.key});

  @override
  State<UrgeTimer> createState() => _UrgeTimerState();
}

class _UrgeTimerState extends State<UrgeTimer> with SingleTickerProviderStateMixin {
  static const _seconds = 90;
  late final _clock = AnimationController(vsync: this, duration: const Duration(seconds: _seconds))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) HapticFeedback.mediumImpact();
    })
    ..forward();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(l10n.get('urgeTitle'), style: context.text.titleLarge?.copyWith(color: p.ink)),
        const SizedBox(height: 6),
        Text(l10n.get('urgeBody'), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.muted, height: 1.4)),
        const SizedBox(height: 18),
        AnimatedBuilder(
          animation: _clock,
          builder: (context, _) {
            final left = (_seconds * (1 - _clock.value)).ceil();
            return SketchRing(
              progress: 1 - _clock.value,
              size: 140,
              stroke: 6,
              color: p.pen,
              track: p.border,
              child: Text(
                '${left ~/ 60}:${(left % 60).toString().padLeft(2, '0')}',
                style: context.text.displaySmall?.copyWith(color: p.ink),
              ),
            );
          },
        ),
        const SizedBox(height: 18),
        PaperButton(label: l10n.get('urgeDone'), filled: true, onTap: () => Navigator.of(context).pop()),
      ],
    );
  }
}
