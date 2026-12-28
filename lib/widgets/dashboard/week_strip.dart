import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import '../../logic/day_score.dart';
import '../../models/daily_entry.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// Seven dates written across the page; each has a pen loop showing how full
/// that day was. The open day is circled with a highlighter.
class WeekStrip extends ConsumerWidget {
  const WeekStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(userRoleProvider);
    final selected = ref.watch(currentDateProvider);
    final live = ref.watch(dailyEntryProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final habits = ref.watch(habitsProvider);
    final today = DateUtils.dateOnly(DateTime.now());
    final sel = DateUtils.dateOnly(selected);

    final end = sel.isBefore(today.subtract(const Duration(days: 6))) ? sel.add(const Duration(days: 3)) : today;
    final days = List.generate(7, (i) => end.subtract(Duration(days: 6 - i)));

    return ValueListenableBuilder(
      valueListenable: Hive.box<DailyEntry>('daily_entries').listenable(),
      builder: (context, _, __) {
        final history = HistoryRepo.forRole(role);
        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 26, 14, AppSpace.page, 6),
          child: Row(
            children: days.map((d) {
              final isSel = DateUtils.isSameDay(d, sel);
              final entry = isSel ? live : HistoryRepo.onDay(history, d);
              final progress = entry == null ? 0.0 : DayScore.of(entry, role, habits: habits).progress;
              return Expanded(
                child: _Day(
                  date: d,
                  lang: lang,
                  progress: progress,
                  selected: isSel,
                  isToday: DateUtils.isSameDay(d, today),
                  disabled: d.isAfter(today),
                  onTap: () => ref.read(currentDateProvider.notifier).state = d,
                ),
              );
            }).toList(),
          ),
        );
      },
    );
  }
}

class _Day extends StatelessWidget {
  final DateTime date;
  final String lang;
  final double progress;
  final bool selected, isToday, disabled;
  final VoidCallback onTap;

  const _Day({
    required this.date,
    required this.lang,
    required this.progress,
    required this.selected,
    required this.isToday,
    required this.disabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Opacity(
      opacity: disabled ? 0.3 : 1,
      child: TapScale(
        onTap: disabled ? null : onTap,
        child: Column(
          children: [
            // a narrow phone shrinks the day's name rather than cutting it
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  DateFormat('E', lang).format(date),
                  maxLines: 1,
                  style: context.text.labelMedium?.copyWith(
                    color: selected ? p.pen : p.muted,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 2),
            AnimatedContainer(
              duration: AppMotion.medium,
              curve: AppMotion.emphasized,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? p.highlighter : Colors.transparent,
              ),
              child: SketchRing(
                progress: progress,
                size: 38,
                stroke: selected ? 2.6 : 2,
                color: dayColor(progress, p.pen),
                track: p.border.withValues(alpha: 0.5),
                seed: date.day,
                child: Text(
                  '${date.day}',
                  style: context.text.titleMedium?.copyWith(
                    color: p.ink,
                    fontWeight: selected ? FontWeight.w900 : FontWeight.w600,
                    height: 1,
                  ),
                ),
              ),
            ),
            Text(isToday ? '▲' : ' ', style: TextStyle(fontSize: 8, color: p.margin)),
          ],
        ),
      ),
    );
  }
}
