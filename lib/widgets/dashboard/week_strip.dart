import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/friday.dart';
import '../../models/daily_entry.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// Seven dates written across the page; each has a pen loop showing how full
/// that day was. The open day is circled with a highlighter, and **Friday is
/// marked as its own day** — it always carries a green ring and a small star,
/// whichever day of the week you happen to be looking at.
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
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 14, AppSpace.page, 6),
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
                  friday: isFriday(d),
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
  final bool selected, isToday, disabled, friday;
  final VoidCallback onTap;

  const _Day({
    required this.date,
    required this.lang,
    required this.progress,
    required this.selected,
    required this.isToday,
    required this.friday,
    required this.disabled,
    required this.onTap,
  });

  /// Friday keeps its own colour in both themes; 7.2:1 on light paper,
  /// 10.4:1 on dark — a grandmother has to be able to read it.
  static Color _fridayInk(BuildContext context) =>
      context.isDark ? CategoryColors.fridayInkDark : CategoryColors.fridayInk;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final friInk = _fridayInk(context);
    // Friday is always tinted, so the eye finds it without reading anything.
    final friTint = CategoryColors.friday.withValues(alpha: context.isDark ? 0.22 : 0.14);

    final labelColor = selected
        ? p.pen
        : friday
            ? friInk
            : p.muted;

    final ar = lang == 'ar';
    final pct = (progress * 100).round();
    // Everything the eye gets — the date, the ring's fill, the today
    // marker, Friday's star, the faded future days — in words. Before,
    // the label was the weekday alone and progress was a drawn arc only.
    final l10n = AppLocalizations(Locale(lang));
    final spoken = [
      DateFormat('EEEE d MMMM', lang).format(date),
      if (isToday) l10n.get('today'),
      if (friday) l10n.get('blessedDay'),
      l10n.get('dayPercentComplete').replaceAll('{pct}', '$pct'),
      if (disabled) l10n.get('dayNotYetAvailable'),
    ].join(ar ? '، ' : ', ');

    return Opacity(
      opacity: disabled ? 0.3 : 1,
      child: Semantics(
        button: true,
        enabled: !disabled,
        selected: selected,
        label: spoken,
        onTap: disabled ? null : onTap,
        child: ExcludeSemantics(child: TapScale(
          onTap: disabled ? null : onTap,
          child: Column(
            children: [
              Text(
                DateFormat('E', lang).format(date),
                // No clip: at 2.0 text scale the weekday wraps instead of
                // being silently cut off inside its 48dp column.
                textAlign: TextAlign.center,
                style: context.text.labelMedium?.copyWith(
                  color: labelColor,
                  // Friday reads as Friday even when it is not the open day.
                  fontWeight: selected || friday ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
              const SizedBox(height: 2),
              AnimatedContainer(
                duration: AppMotion.perhaps(context, AppMotion.medium),
                curve: AppMotion.emphasized,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  // The open day gets the highlighter; Friday gets its own
                  // green wash underneath, so it stays marked either way.
                  color: selected ? p.highlighter : (friday ? friTint : Colors.transparent),
                ),
                child: SketchRing(
                  progress: progress,
                  size: 38,
                  stroke: selected || friday ? 2.6 : 2,
                  color: friday ? CategoryColors.friday : p.pen,
                  track: p.border.withValues(alpha: 0.5),
                  seed: date.day,
                  child: Text(
                    '${date.day}',
                    style: context.text.titleMedium?.copyWith(
                      color: friday ? friInk : p.ink,
                      fontWeight: selected || friday ? FontWeight.w900 : FontWeight.w600,
                      height: 1,
                    ),
                  ),
                ),
              ),
              // Today keeps its ▲; Friday gets a star so it is findable in
              // any week, not only the one you are living in.
              Text(
                isToday ? '▲' : (friday ? '★' : ' '),
                style: TextStyle(
                  fontSize: isToday ? 8 : 9,
                  color: isToday ? p.margin : (friday ? friInk : p.margin),
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        )),
      ),
    );
  }
}
