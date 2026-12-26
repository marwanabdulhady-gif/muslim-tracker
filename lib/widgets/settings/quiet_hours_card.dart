import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/nudge_governor.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../services/notification_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// «متكلّمنيش في الوقت ده» — one switch, two times, no jargon.
///
/// The audit for Phase 11 found that opt-out in this app was already excellent:
/// every kind of reminder defaults to off, and Android gives each its own
/// channel so any of them can be silenced without opening the app. What did not
/// exist was any way to say *when* the app may speak. Water nudges have their
/// own hours and the family call has its own time, but there was no single
/// answer to "do not wake me", and nothing stopped four reminders landing within
/// minutes of each other.
///
/// So this card exists, and it is deliberately the smallest thing that could
/// work: one switch, and when it is on, two hours. Off by default, and when it
/// is off the app behaves exactly as it did before.
///
/// The wording never says "quiet hours" as a term. It says «متكلّمنيش من … لـ…»,
/// because the brief for this app is that nobody should have to learn its
/// internal vocabulary.
class QuietHoursCard extends ConsumerStatefulWidget {
  const QuietHoursCard({super.key});

  @override
  ConsumerState<QuietHoursCard> createState() => _QuietHoursCardState();
}

class _QuietHoursCardState extends ConsumerState<QuietHoursCard> {
  late QuietHours _q = readQuietHours();

  Future<void> _apply(QuietHours next) async {
    HapticFeedback.lightImpact();
    setState(() => _q = next);
    writeQuietHours(next);
    // Re-plan immediately, so the change is true now rather than at next launch.
    await NotificationService.reschedule(
      city: ref.read(cityProvider),
      prefs: ref.read(remindersProvider),
      loggedToday: const {},
      lang: ref.read(localeProvider).languageCode,
    );
  }

  Future<void> _pick({required bool isFrom}) async {
    final l10n = AppLocalizations.of(context);
    final current = isFrom ? _q.fromMinutes : _q.toMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      helpText: l10n.get(isFrom ? 'quietFrom' : 'quietTo'),
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    await _apply(isFrom ? _q.copyWith(fromMinutes: minutes) : _q.copyWith(toMinutes: minutes));
  }

  /// The phone's own clock format, so it reads the way her phone reads.
  String _clock(int minutes) => TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60).format(context);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TapScale(
          onTap: () => _apply(_q.copyWith(enabled: !_q.enabled)),
          child: Container(
            constraints: const BoxConstraints(minHeight: AppSpace.touch),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
            decoration: BoxDecoration(
              color: _q.enabled ? p.highlighter : p.cardAlt,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: _q.enabled ? p.pen : p.border, width: _q.enabled ? 2 : 1.2),
            ),
            child: Row(
              children: [
                Doodle(_q.enabled ? Icons.toggle_on_rounded : Icons.toggle_off_rounded,
                    size: 26, color: _q.enabled ? p.pen : p.muted),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Text(l10n.get('quietSwitch'),
                      style: context.text.titleMedium?.copyWith(color: _q.enabled ? p.pen : p.ink)),
                ),
              ],
            ),
          ),
        ),
        if (_q.enabled) ...[
          const SizedBox(height: AppSpace.md),
          Wrap(
            spacing: AppSpace.md,
            runSpacing: AppSpace.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              _TimeButton(
                label: l10n.get('quietFrom'),
                value: _clock(_q.fromMinutes),
                onTap: () => _pick(isFrom: true),
              ),
              _TimeButton(
                label: l10n.get('quietTo'),
                value: _clock(_q.toMinutes),
                onTap: () => _pick(isFrom: false),
              ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(l10n.get('quietWhat'), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
        ] else ...[
          const SizedBox(height: AppSpace.sm),
          Text(l10n.get('quietOff'), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
        ],
      ],
    );
  }
}

class _TimeButton extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  const _TimeButton({required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TapScale(
      onTap: onTap,
      child: SketchBorder(
        color: p.pen,
        width: 2,
        seed: 47,
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: context.text.labelSmall?.copyWith(color: p.muted)),
            Text(value, style: context.text.titleLarge?.copyWith(color: p.pen)),
          ],
        ),
      ),
    );
  }
}
