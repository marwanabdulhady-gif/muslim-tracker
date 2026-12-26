import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/period_summary.dart';
import '../../logic/weekly_engine.dart';
import '../../providers/weekly_engine_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ui/motion.dart';

/// One page for the week: its boundary, at most three priorities, and a real
/// thirty-minute reflection. It is deliberately not another project manager.
Future<void> showWeeklyReviewSheet(BuildContext context, DateTime weekStart) {
  final p = context.palette;
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: p.card,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
    ),
    builder: (_) => SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: WeeklyReviewSheet(weekStart: weekStart),
        ),
      ),
    ),
  );
}

class WeeklyReviewSheet extends ConsumerStatefulWidget {
  final DateTime weekStart;

  const WeeklyReviewSheet({super.key, required this.weekStart});

  @override
  ConsumerState<WeeklyReviewSheet> createState() => _WeeklyReviewSheetState();
}

class _WeeklyReviewSheetState extends ConsumerState<WeeklyReviewSheet> {
  Timer? _timer;
  int _secondsLeft = kWeeklyReflectionSeconds;
  bool _running = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startReflection() {
    if (_running || _secondsLeft == 0) return;
    _timer?.cancel();
    setState(() => _running = true);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_secondsLeft > 0) _secondsLeft--;
        if (_secondsLeft == 0) {
          _running = false;
          _timer?.cancel();
        }
      });
    });
  }

  void _pauseReflection() {
    _timer?.cancel();
    if (mounted) setState(() => _running = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final start = ref.watch(weekStartDayProvider);
    final plan = ref.watch(weeklyPlanProvider);
    final currentStart = weekStart(widget.weekStart, start: start);
    final cycleWeek = cycleWeekNumber(plan.cycleStart, currentStart);
    final hours = hoursRemainingInWeek(DateTime.now(), start: start);
    final atPriorityLimit = plan.corePriorities.length >= kCorePrioritiesPerDay;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 36,
            height: 4,
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(color: p.border, borderRadius: BorderRadius.circular(2)),
          ),
        ),
        Text(
          l10n.get('weeklyTitle'),
          style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.fmt('weeklyHoursLeft', {'h': hours}),
          style: context.text.bodyMedium?.copyWith(color: p.muted),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.fmt('weeklyCycleWeek', {'n': cycleWeek}),
          style: context.text.labelLarge?.copyWith(color: cycleWeek == kCycleLengthWeeks ? p.pen : p.muted),
        ),
        if (cycleWeek == kCycleLengthWeeks) ...[
          const SizedBox(height: 4),
          Text(
            l10n.get('weeklyRecoveryWeek'),
            style: context.text.bodyMedium?.copyWith(color: p.pen, height: 1.4),
          ),
        ],

        const SizedBox(height: 20),
        Text(
          l10n.get('weeklyWeekStart'),
          style: context.text.titleMedium?.copyWith(color: p.ink),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final value in WeekStartDay.values)
              ChoiceChip(
                label: Text(l10n.get(switch (value) {
                  WeekStartDay.saturday => 'weekStartSaturday',
                  WeekStartDay.sunday => 'weekStartSunday',
                  WeekStartDay.monday => 'weekStartMonday',
                })),
                selected: start == value,
                onSelected: (_) => ref.read(weekStartDayProvider.notifier).set(value),
                materialTapTargetSize: MaterialTapTargetSize.padded,
                selectedColor: p.highlighter,
                side: BorderSide(color: start == value ? p.pen : p.border),
                labelStyle: context.text.labelLarge?.copyWith(
                  color: start == value ? AppInk.on(p.highlighter) : p.ink,
                ),
              ),
          ],
        ),

        const SizedBox(height: 20),
        Text(
          l10n.get('weeklyPrioritiesTitle'),
          style: context.text.titleMedium?.copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.get('weeklyPrioritiesHint'),
          style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final option in weeklyPriorityOptions)
              Builder(builder: (context) {
                final selected = plan.corePriorities.contains(option.id);
                final blocked = atPriorityLimit && !selected;
                return ChoiceChip(
                  label: Text(l10n.get(option.labelKey)),
                  selected: selected,
                  onSelected: blocked
                      ? null
                      : (_) => ref.read(weeklyPlanProvider.notifier).togglePriority(option.id),
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  selectedColor: p.highlighter,
                  side: BorderSide(color: selected ? p.pen : p.border),
                  labelStyle: context.text.labelLarge?.copyWith(
                    color: selected ? AppInk.on(p.highlighter) : p.ink,
                  ),
                );
              }),
          ],
        ),
        if (atPriorityLimit) ...[
          const SizedBox(height: 6),
          Text(
            l10n.get('weeklyPriorityLimit'),
            style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4),
          ),
        ],
        const SizedBox(height: 6),
        _textButton(
          l10n.get('weeklyClearPriorities'),
          () => ref.read(weeklyPlanProvider.notifier).clearPriorities(),
        ),
        _textButton(
          l10n.get('weeklyNewCycle'),
          () => ref.read(weeklyPlanProvider.notifier).startNewCycle(),
        ),

        const SizedBox(height: 20),
        Text(
          l10n.get('weeklyReflectionTitle'),
          style: context.text.titleMedium?.copyWith(color: p.ink),
        ),
        const SizedBox(height: 4),
        Text(
          l10n.get('weeklyReflectionHint'),
          style: context.text.bodyMedium?.copyWith(color: p.muted),
        ),
        const SizedBox(height: 10),
        for (var i = 0; i < weeklyReflectionPromptKeys.length; i++) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 26,
                  child: Text(
                    '${i + 1}.',
                    style: context.text.titleSmall?.copyWith(color: p.pen, fontWeight: FontWeight.w800),
                  ),
                ),
                Expanded(
                  child: Text(
                    l10n.get(weeklyReflectionPromptKeys[i]),
                    style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: p.highlighter,
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${(_secondsLeft ~/ 60).toString().padLeft(2, '0')}:${(_secondsLeft % 60).toString().padLeft(2, '0')}',
                  style: context.text.titleLarge?.copyWith(color: AppInk.on(p.highlighter), fontWeight: FontWeight.w800),
                ),
              ),
              if (_secondsLeft == 0)
                Expanded(
                  flex: 3,
                  child: Text(
                    l10n.get('weeklyReflectDone'),
                    style: context.text.bodyMedium?.copyWith(color: AppInk.on(p.highlighter), height: 1.4),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (_secondsLeft > 0) ...[
          _primaryButton(
            l10n.get(_running ? 'weeklyReflectPause' : (_secondsLeft == kWeeklyReflectionSeconds ? 'weeklyReflectStart' : 'weeklyReflectResume')),
            _running ? _pauseReflection : _startReflection,
          ),
        ],
        const SizedBox(height: 6),
        _textButton(l10n.get('weeklyClose'), () => Navigator.of(context).pop()),
      ],
    );
  }

  Widget _primaryButton(String label, VoidCallback onTap) {
    final p = context.palette;
    return SizedBox(
      width: double.infinity,
      child: TapScale(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: AppSpace.touch),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
          decoration: BoxDecoration(color: p.pen, borderRadius: BorderRadius.circular(AppRadius.pill)),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: context.text.labelLarge?.copyWith(color: AppInk.on(p.pen), fontWeight: FontWeight.w800),
          ),
        ),
      ),
    );
  }

  Widget _textButton(String label, VoidCallback onTap) {
    final p = context.palette;
    return SizedBox(
      width: double.infinity,
      height: AppSpace.touch,
      child: TextButton(
        onPressed: onTap,
        style: TextButton.styleFrom(foregroundColor: p.pen),
        child: Text(label, style: context.text.labelLarge),
      ),
    );
  }
}
