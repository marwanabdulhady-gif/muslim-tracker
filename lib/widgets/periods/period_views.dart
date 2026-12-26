import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/friday.dart';
import '../../logic/period_summary.dart';
import '../../models/daily_entry.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/weekly_engine_provider.dart';
import '../../providers/reward_term_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import 'print_sheet.dart';
import '../ai/ai_widgets.dart';
import '../../data/docs/heart.dart';
import '../../data/docs/synced_doc.dart';
import '../journal/doodle_icons.dart';
import '../money/money_widgets.dart';
import '../ui/garden_plot.dart';
import '../dashboard/friday_cards.dart';

/// Day / week / month — remembered between launches.
final periodProvider = StateProvider<Period>((ref) {
  final saved = Hive.box('settings').get('period', defaultValue: 'day') as String;
  return Period.values.firstWhere((p) => p.name == saved, orElse: () => Period.day);
});

void setPeriod(WidgetRef ref, Period p) {
  ref.read(periodProvider.notifier).state = p;
  Hive.box('settings').put('period', p.name);
}

/// Opens one day of the journal (from a week column or a month cell).
void openDay(WidgetRef ref, DateTime d) {
  HapticFeedback.selectionClick();
  ref.read(currentDateProvider.notifier).state = d;
  setPeriod(ref, Period.day);
}

Color rowColor(String key) => switch (key) {
      'prayers' => CategoryColors.prayer,
      'quran' => CategoryColors.quran,
      'azkarShort' => CategoryColors.morning,
      'row_task' => CategoryColors.tasks,
      'household' => CategoryColors.household,
      'silatRahim' => CategoryColors.family,
      'row_knowledge' => CategoryColors.knowledge,
      'fitness' => CategoryColors.fitness,
      'water' => CategoryColors.water,
      'row_activities' => CategoryColors.gold,
      _ => CategoryColors.tasks,
    };

String hijriMonthLabel(List<DateTime> days, String lang) {
  HijriCalendar.setLocal(lang == 'ar' ? 'ar' : 'en');
  final a = HijriCalendar.fromDate(days.first), b = HijriCalendar.fromDate(days.last);
  if (a.hMonth == b.hMonth) return '${a.longMonthName} ${a.hYear}';
  return a.hYear == b.hYear
      ? '${a.longMonthName} — ${b.longMonthName} ${b.hYear}'
      : '${a.longMonthName} ${a.hYear} — ${b.longMonthName} ${b.hYear}';
}

/// Title of a period ("22 – 28 Nov", "November 2026", or the day).
String periodTitle(Period period, List<DateTime> days, String lang) => westernDigits(_periodTitle(period, days, lang));

String _periodTitle(Period period, List<DateTime> days, String lang) {
  switch (period) {
    case Period.day:
      return DateFormat(lang == 'ar' ? 'EEEE، d MMMM' : 'EEEE, d MMMM', lang).format(days.first);
    case Period.week:
      final a = days.first, b = days.last;
      final f = DateFormat('d MMM', lang);
      return a.month == b.month ? '${a.day} – ${f.format(b)}' : '${f.format(a)} – ${f.format(b)}';
    case Period.month:
      return DateFormat('MMMM y', lang).format(days.first);
  }
}

// ---------------------------------------------------------------------------
// The switch at the top of the page

class PeriodSwitch extends ConsumerWidget {
  const PeriodSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final period = ref.watch(periodProvider);

    Widget tab(Period v, String label, String emoji, Color tape) {
      final sel = v == period;
      return Expanded(
        child: TapScale(
          onTap: () {
            if (sel) return;
            HapticFeedback.selectionClick();
            setPeriod(ref, v);
          },
          child: AnimatedContainer(
            duration: AppMotion.perhaps(context, AppMotion.medium),
            curve: AppMotion.emphasized,
            margin: EdgeInsets.only(top: sel ? 0 : 6),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: sel ? tape : tape.withValues(alpha: 0.35),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.sm)),
              boxShadow: sel ? [BoxShadow(color: p.shadow, blurRadius: 6, offset: const Offset(0, 2))] : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  EmojiGlyph(emoji, size: (15) * 1.1),
                  const SizedBox(width: 4),
                  Text(label,
                      style: context.text.titleMedium?.copyWith(
                        color: NoteInk.onPaper,
                        fontWeight: sel ? FontWeight.w800 : FontWeight.w500,
                      )),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 10, AppSpace.page, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          tab(Period.day, l10n.get('viewDay'), '📄', p.tapes[0]),
          const SizedBox(width: 6),
          tab(Period.week, l10n.get('viewWeek'), '🗓️', p.tapes[1]),
          const SizedBox(width: 6),
          tab(Period.month, l10n.get('viewMonth'), '📅', p.tapes[2 % p.tapes.length]),
          const SizedBox(width: 8),
          Tooltip(
            message: l10n.get('print'),
            child: TapScale(
              onTap: () => showPrintSheet(context, ref),
              child: SketchBorder(
                color: p.ink.withValues(alpha: 0.7),
                seed: 77,
                fill: p.card,
                padding: const EdgeInsets.all(7),
                child: Doodle(Icons.print_outlined, size: 20, color: p.ink),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Shared: the ‹ title › bar of a week or month

class _PeriodNav extends ConsumerWidget {
  final Period period;
  final List<DateTime> days;
  const _PeriodNav({required this.period, required this.days});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final today = DateUtils.dateOnly(DateTime.now());
    final isCurrent = days.any((d) => DateUtils.isSameDay(d, today));
    final canNext = days.last.isBefore(today);
    final anchor = ref.watch(currentDateProvider);

    void go(int by) {
      HapticFeedback.selectionClick();
      var next = shiftPeriod(period, anchor, by);
      if (next.isAfter(today)) next = today;
      ref.read(currentDateProvider.notifier).state = next;
    }

    // Previous sits at the start of the row (right in Arabic), like turning a page back.
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget arrow(int by, bool enabled) {
      final pointsLeft = (by < 0) != rtl;
      return Opacity(
        opacity: enabled ? 1 : 0.25,
        child: TapScale(
          onTap: enabled ? () => go(by) : null,
          child: Padding(
            padding: const EdgeInsets.all(6),
            child: Doodle(pointsLeft ? Icons.chevron_left_rounded : Icons.chevron_right_rounded, size: 30, color: p.pen),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 18, AppSpace.page, 4),
      child: Row(
        children: [
          arrow(-1, true),
          Expanded(
            child: Column(
              children: [
                AnimatedSwitcher(
                  duration: AppMotion.medium,
                  transitionBuilder: (c, a) => FadeTransition(
                    opacity: a,
                    child: SlideTransition(position: Tween(begin: const Offset(0, 0.3), end: Offset.zero).animate(a), child: c),
                  ),
                  child: Highlight(
                    key: ValueKey(days.first),
                    color: p.highlighter,
                    child: Text(periodTitle(period, days, lang),
                        textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: p.ink)),
                  ),
                ),
                const SizedBox(height: 2),
                Text('☾ ${hijriMonthLabel(days, lang)}',
                    style: context.text.titleSmall?.copyWith(color: p.pen), textAlign: TextAlign.center),
                if (!isCurrent)
                  TapScale(
                    onTap: () => ref.read(currentDateProvider.notifier).state = today,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(l10n.get(period == Period.week ? 'thisWeekLink' : 'thisMonthLink'),
                          style: context.text.labelLarge?.copyWith(color: p.margin, decoration: TextDecoration.underline)),
                    ),
                  ),
              ],
            ),
          ),
          arrow(1, canNext),
        ],
      ),
    );
  }
}

/// Sticky-note number with a label, counting up when it appears.
class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final double angle;
  final int index;
  const _Stat(this.value, this.label, this.color, this.angle, [this.index = 0]);

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 98,
      child: StickyNote(
        color: color,
        angle: angle,
        edge: StickyNote.edgeFor(index),
        curl: index.isEven,
        padding: const EdgeInsets.fromLTRB(8, 12, 8, 10),
        child: Column(
          children: [
            FittedBox(
              child: Text(value, style: context.text.headlineSmall?.copyWith(color: NoteInk.onPaper, fontWeight: FontWeight.w800)),
            ),
            Text(label,
                maxLines: 2,
                textAlign: TextAlign.center,
                style: context.text.labelMedium?.copyWith(color: NoteInk.mutedOnPaper, height: 1.15)),
          ],
        ),
      ),
    );
  }
}

const _noteColors = [Color(0xFFFFE98A), Color(0xFFBFE8D6), Color(0xFFFFCFD8), Color(0xFFCFDCFF), Color(0xFFFFD9B0), Color(0xFFE2D4FF)];

Widget _stats(BuildContext context, List<(String, String)> items) {
  return Padding(
    padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 14, AppSpace.page, 4),
    child: Wrap(
      spacing: 10,
      runSpacing: 14,
      alignment: WrapAlignment.center,
      children: [
        for (var i = 0; i < items.length; i++)
          _Stat(items[i].$1, items[i].$2, _noteColors[i % _noteColors.length], const [-0.03, 0.025, -0.015, 0.03, -0.02, 0.015][i % 6], i)
              .animate(delay: (60 * i).ms)
              .fadeIn(duration: 300.ms)
              .scaleXY(begin: 0.8, end: 1, curve: Curves.easeOutBack, duration: 420.ms),
      ],
    ),
  );
}

/// Loads the summary for [period] around the open date and rebuilds on edits.
class _PeriodData extends ConsumerWidget {
  final Period period;
  final Widget Function(BuildContext, PeriodSummary, List<HabitRow>, UserRole) builder;
  const _PeriodData({required this.period, required this.builder});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(userRoleProvider);
    final habits = ref.watch(habitsProvider);
    final anchor = ref.watch(currentDateProvider);
    final start = ref.watch(weekStartDayProvider);
    ref.watch(dailyEntryProvider); // today's live edits
    final days = daysOf(period, anchor, start: start);
    return ValueListenableBuilder(
      valueListenable: Hive.box<DailyEntry>('daily_entries').listenable(),
      builder: (context, _, __) {
        final sum = PeriodSummary.of(days, HistoryRepo.forRole(role), role, habits: habits);
        return builder(context, sum, habitRows(role, habits: habits), role);
      },
    );
  }
}

// ---------------------------------------------------------------------------
// WEEK: a habit grid across seven days

class WeekView extends ConsumerWidget {
  const WeekView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rewardTerm = ref.watch(rewardTermProvider);
    final habits = ref.watch(habitsProvider);
    return _PeriodData(
      period: Period.week,
      builder: (context, sum, rows, role) {
        final l10n = AppLocalizations.of(context);
        final kid = role == UserRole.child;
        return Column(
          key: ValueKey('week-${sum.days.first}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PeriodNav(period: Period.week, days: sum.days),
            _stats(context, [
              ('${sum.avgPercent}%', l10n.get('avgPeriod')),
              ('${sum.fardDone}/${sum.fardPossible}', l10n.get('fardThisWeek')),
              if (kid) ('⭐ ${sum.stars}', l10n.get('stars')) else ('${sum.quranPages}', l10n.get('totalPages')),
              if (!kid) ('${sum.fitnessMinutes}', l10n.get('fitnessMinutes')),
              if (!kid) ('${sum.tasksDone}/${sum.tasksSet}', l10n.get('tasksDone')),
              // A child was shown «حسنات» here and «نجوم» on the main screen —
              // the one reader who cannot open Settings to change the label was
              // the one getting the word the app is most careful about.
              ('${sum.hasanat}', l10n.get(kid ? rewardTerm.kidL10nKey : rewardTerm.l10nKey)),
            ]),
            WeeklyReviewCard(weekStart: sum.days.first),
            const SizedBox(height: 16),
            // Friday used to exist only on Friday. In the week it now has its
            // own card: what the day carries, and its sunnahs for that week.
            if (!kid) FridayWeekCard(friday: fridayOf(sum.days.first)),
            const SizedBox(height: 18),
            _WeekGrid(sum: sum, rows: rows),
            // حديقة الأعمال — gentle 28-day garden (Forest-like growth,
            // empty plots are not failure; see GardenPlot docs).
            if (!kid) ...[
              const SizedBox(height: 22),
              Builder(builder: (context) {
                final pal = context.palette;
                final today = DateUtils.dateOnly(DateTime.now());
                final history = HistoryRepo.forRole(role);
                final progress = <DateTime, double>{};
                for (var i = 0; i < 28; i++) {
                  final d = today.subtract(Duration(days: 27 - i));
                  final e = HistoryRepo.onDay(history, d);
                  if (e != null) {
                    progress[d] = DayScore.of(e, role, habits: habits).progress;
                  }
                }
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(l10n.get('gardenTitle'), style: context.text.titleMedium),
                    const SizedBox(height: 6),
                    Center(
                      child: GardenPlot(
                        plots: buildGarden(today: today, progressByDay: progress, days: 28),
                        cell: 26,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(l10n.get('gardenHint'), style: context.text.labelSmall?.copyWith(color: pal.muted)),
                  ],
                );
              }),
            ],
            if (!kid) ...[
              const SizedBox(height: 22),
              _WeekTasks(sum: sum),
              const SizedBox(height: 22),
              SpendingSummary(days: sum.days),
            ],
            if (sum.reflections.isNotEmpty) ...[
              const SizedBox(height: 22),
              _Reflections(sum: sum, max: 7),
            ],
          ],
        );
      },
    );
  }
}

class _WeekGrid extends ConsumerWidget {
  final PeriodSummary sum;
  final List<HabitRow> rows;
  const _WeekGrid({required this.sum, required this.rows});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = DateUtils.dateOnly(ref.watch(currentDateProvider));

    Widget cell(HabitRow row, DateTime d, int r, int c) {
      final future = d.isAfter(today);
      final e = sum.entries[d];
      final v = e == null ? 0.0 : row.value(e);
      final color = rowColor(row.key);
      Widget child;
      if (future) {
        child = Text('·', style: TextStyle(color: p.muted, fontSize: 18));
      } else if (v >= 1) {
        child = SketchCheckbox(checked: true, color: color, boxColor: Colors.transparent, size: 22, seed: r * 7 + c);
      } else if (v > 0) {
        child = SketchRing(progress: v, size: 22, stroke: 2.2, color: color, track: p.border.withValues(alpha: 0.4), seed: r * 7 + c);
      } else {
        child = SketchCheckbox(checked: false, color: p.muted, boxColor: p.border, size: 20, seed: r * 7 + c);
      }
      return SizedBox(
        height: 34,
        child: Center(
          child:
              child.animate(delay: (25 * (r * 7 + c)).ms).fadeIn(duration: 220.ms).scaleXY(begin: 0.5, end: 1, curve: Curves.easeOutBack),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 0, AppSpace.page, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(4),
          boxShadow: [BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Column(
          children: [
            // day headers — tap to open that day
            Row(
              children: [
                const SizedBox(width: 86),
                for (final d in sum.days)
                  Expanded(
                    child: Builder(builder: (context) {
                      // Friday keeps its own colour in the week grid too, so
                      // the eye finds the day without reading anything.
                      final isFri = isFriday(d);
                      final friInk = context.isDark ? CategoryColors.fridayInkDark : CategoryColors.fridayInk;
                      final friTint = CategoryColors.friday.withValues(alpha: context.isDark ? 0.22 : 0.14);
                      return TapScale(
                        onTap: d.isAfter(today) ? null : () => openDay(ref, d),
                        child: Column(
                          children: [
                            Text(shortWeekday(d, lang, DateFormat('E', lang).format),
                                maxLines: 1,
                                overflow: TextOverflow.clip,
                                style: context.text.labelSmall?.copyWith(
                                  color: isFri ? friInk : p.muted,
                                  fontWeight: isFri ? FontWeight.w800 : FontWeight.w500,
                                )),
                            Container(
                              padding: const EdgeInsets.all(1.5),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: DateUtils.isSameDay(d, selected)
                                    ? p.highlighter
                                    : (isFri ? friTint : Colors.transparent),
                              ),
                              child: SketchRing(
                                progress: sum.progressOn(d),
                                size: 30,
                                stroke: isFri ? 2.4 : 2,
                                color: isFri ? CategoryColors.friday : p.pen,
                                track: p.border.withValues(alpha: 0.4),
                                seed: d.day,
                                child: Text('${d.day}',
                                    style: context.text.labelLarge?.copyWith(
                                      color: isFri ? friInk : p.ink,
                                      fontWeight: DateUtils.isSameDay(d, today) || isFri ? FontWeight.w900 : FontWeight.w600,
                                    )),
                              ),
                            ),
                            Text(isFri ? '★' : ' ',
                                style: TextStyle(fontSize: 11, color: isFri ? friInk : Colors.transparent)),
                          ],
                        ),
                      );
                    }),
                  ),
              ],
            ),
            Divider(color: p.border, height: 14),
            for (var r = 0; r < rows.length; r++)
              Container(
                decoration: BoxDecoration(
                  border: r == rows.length - 1 ? null : Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.4))),
                ),
                child: Row(
                  children: [
                    SizedBox(
                      width: 86,
                      child: Row(
                        children: [
                          EmojiGlyph(rows[r].emoji, size: (14) * 1.1),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(l10n.get(rows[r].key),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.text.labelLarge?.copyWith(color: rowColor(rows[r].key), fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ),
                    for (var c = 0; c < sum.days.length; c++) Expanded(child: cell(rows[r], sum.days[c], r, c)),
                  ],
                ),
              ),
            // mood: the faces you picked through each day
            Container(
              decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border.withValues(alpha: 0.4)))),
              child: Row(
                children: [
                  SizedBox(
                    width: 86,
                    child: Text('🙂 ${l10n.get('moodRow')}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.text.labelLarge?.copyWith(color: const Color(0xFFEC4899), fontWeight: FontWeight.w700)),
                  ),
                  for (final d in sum.days)
                    Expanded(
                      child: SizedBox(
                        height: 34,
                        child: Center(
                          child: Text(ref.watch(heartProvider).lastMood(dayKey(d)) ?? '',
                              style: const TextStyle(fontSize: 18)),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(l10n.get('tapDayHint'), style: context.text.labelSmall?.copyWith(color: p.muted)),
          ],
        ),
      ),
    );
  }
}

/// The task of each day of the week, with how it went.
class _WeekTasks extends ConsumerWidget {
  final PeriodSummary sum;
  const _WeekTasks({required this.sum});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final items = [
      for (final d in sum.days)
        if ((sum.entries[d]?.mainTask ?? '').trim().isNotEmpty) (d, sum.entries[d]!),
    ];
    return _Titled(
      title: l10n.get('weekTasks'),
      emoji: '🎯',
      child: items.isEmpty
          ? Text(l10n.get('noWeekTasks'), style: context.text.bodyMedium?.copyWith(color: p.muted))
          : Column(
              children: [
                for (var i = 0; i < items.length; i++)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 74,
                          child: Text(westernDigits(DateFormat('E d', lang).format(items[i].$1)),
                              style: context.text.labelLarge?.copyWith(color: p.muted)),
                        ),
                        SketchCheckbox(
                          checked: true,
                          cross: !items[i].$2.mainTaskCompleted,
                          color: items[i].$2.mainTaskCompleted ? CategoryColors.tasks : p.margin,
                          boxColor: Colors.transparent,
                          size: 20,
                          seed: i,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(items[i].$2.mainTask,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.text.bodyLarge?.copyWith(
                                color: p.ink,
                                decoration: items[i].$2.mainTaskCompleted ? TextDecoration.lineThrough : null,
                                decorationColor: CategoryColors.tasks,
                              )),
                        ),
                      ],
                    ),
                  ).animate(delay: (50 * i).ms).fadeIn().slideX(begin: 0.05),
              ],
            ),
    );
  }
}

class _Reflections extends ConsumerWidget {
  final PeriodSummary sum;
  final int max;
  const _Reflections({required this.sum, required this.max});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final list = sum.reflections.take(max).toList();
    return _Titled(
      title: l10n.get('reflectionsTitle'),
      emoji: '✍️',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final r in list)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Text.rich(
                TextSpan(children: [
                  TextSpan(
                      text: '${westernDigits(DateFormat('E d', lang).format(r.key))} — ',
                      style: TextStyle(color: p.pen, fontWeight: FontWeight.w700)),
                  TextSpan(text: r.value),
                ]),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: context.text.bodyLarge?.copyWith(color: p.ink, height: 1.4),
              ),
            ),
        ],
      ),
    );
  }
}

/// A plain note on the page with a highlighted heading.
class _Titled extends StatelessWidget {
  final String title;
  final String emoji;
  final Widget child;
  const _Titled({required this.title, required this.emoji, required this.child});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 0, AppSpace.page, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            EmojiGlyph(emoji, size: (18) * 1.1),
            const SizedBox(width: 6),
            Flexible(child: Highlight(color: p.highlighter, child: Text(title, style: context.text.titleLarge?.copyWith(color: p.ink)))),
          ]),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// MONTH: a calendar where each day's ring shows how full it was

class MonthView extends StatelessWidget {
  const MonthView({super.key});

  @override
  Widget build(BuildContext context) {
    return _PeriodData(
      period: Period.month,
      builder: (context, sum, rows, role) {
        final l10n = AppLocalizations.of(context);
        final kid = role == UserRole.child;
        return Column(
          key: ValueKey('month-${sum.days.first}'),
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _PeriodNav(period: Period.month, days: sum.days),
            const SizedBox(height: 8),
            _MonthCalendar(sum: sum),
            _stats(context, [
              ('${sum.avgPercent}%', l10n.get('avgPeriod')),
              ('${sum.goodDays}', l10n.get('goodDays')),
              ('${sum.fardDone}/${sum.fardPossible}', l10n.get('fardThisWeek')),
              ('🔥 ${sum.fullPrayerStreak}', l10n.get('prayerStreakMonth')),
              if (kid) ('⭐ ${sum.stars}', l10n.get('stars')) else ('${sum.quranPages}', l10n.get('totalPages')),
              if (!kid) ('${sum.fitnessMinutes}', l10n.get('fitnessMinutes')) else ('${sum.hasanat}', l10n.get('hasanat')),
            ]),
            const SizedBox(height: 22),
            _Titled(
              title: l10n.get('habitRates'),
              emoji: '📊',
              child: Column(
                children: [
                  for (var i = 0; i < rows.length; i++) _RateBar(row: rows[i], rate: sum.rowRate(rows[i]), index: i),
                ],
              ),
            ),
            if (!kid) ...[
              const SizedBox(height: 22),
              SpendingSummary(days: sum.days),
            ],
            if (sum.reflections.isNotEmpty) ...[
              const SizedBox(height: 22),
              _Reflections(sum: sum, max: 4),
            ],
          ],
        );
      },
    );
  }
}

class _MonthCalendar extends ConsumerWidget {
  final PeriodSummary sum;
  const _MonthCalendar({required this.sum});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final today = DateUtils.dateOnly(DateTime.now());
    final best = sum.bestDay;
    final first = sum.days.first;
    final lead = (first.weekday - DateTime.saturday) % 7;
    final headers = daysOf(Period.week, first); // Sat → Fri
    final cells = <DateTime?>[...List.filled(lead, null), ...sum.days];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    Widget day(DateTime d, int i) {
      final future = d.isAfter(today);
      final prog = sum.progressOn(d);
      final hasEntry = sum.entries.containsKey(d);
      final isToday = DateUtils.isSameDay(d, today);
      return TapScale(
        onTap: future ? null : () => openDay(ref, d),
        child: Opacity(
          opacity: future ? 0.3 : 1,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              Container(
                margin: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: hasEntry ? Color.lerp(p.card, p.pen, 0.06 + prog * 0.3) : Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  border: isToday ? Border.all(color: p.margin, width: 1.6) : null,
                ),
                child: Center(
                  child: SketchRing(
                    progress: prog,
                    size: 34,
                    stroke: 2,
                    color: p.pen,
                    track: p.border.withValues(alpha: hasEntry ? 0.5 : 0.2),
                    seed: d.day + 3,
                    child: Text('${d.day}',
                        style: context.text.labelLarge?.copyWith(
                          color: p.ink,
                          fontWeight: isToday ? FontWeight.w900 : FontWeight.w600,
                        )),
                  ),
                ),
              ),
              if (best != null && DateUtils.isSameDay(best, d))
                const PositionedDirectional(top: -4, end: -2, child: Text('⭐', style: TextStyle(fontSize: 13))),
            ],
          ),
        ),
      ).animate(delay: (14 * i).ms).fadeIn(duration: 240.ms).scaleXY(begin: 0.7, end: 1, curve: Curves.easeOutBack);
    }

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 0, AppSpace.page, 0),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
        decoration: BoxDecoration(
          color: p.card,
          borderRadius: BorderRadius.circular(4),
          boxShadow: [BoxShadow(color: p.shadow, blurRadius: 8, offset: const Offset(0, 4))],
        ),
        child: Column(
          children: [
            Row(children: [
              for (final h in headers)
                Expanded(
                  child: Text(shortWeekday(h, lang, DateFormat('E', lang).format),
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      style: context.text.labelMedium?.copyWith(color: p.muted)),
                ),
            ]),
            const SizedBox(height: 4),
            for (var r = 0; r < cells.length ~/ 7; r++)
              SizedBox(
                height: 46,
                child: Row(children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(child: cells[r * 7 + c] == null ? const SizedBox() : day(cells[r * 7 + c]!, r * 7 + c)),
                ]),
              ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final v in [0.0, 0.35, 0.7, 1.0]) ...[
                  Container(
                    width: 16,
                    height: 12,
                    decoration: BoxDecoration(
                      color: Color.lerp(p.card, p.pen, 0.06 + v * 0.3),
                      borderRadius: BorderRadius.circular(3),
                      border: Border.all(color: p.border.withValues(alpha: 0.5)),
                    ),
                  ),
                  const SizedBox(width: 3),
                ],
                const SizedBox(width: 4),
                Flexible(
                  child: Text('${l10n.get('legendLess')} → ${l10n.get('legendMore')}  ·  ⭐ ${l10n.get('bestDay')}',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.muted)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RateBar extends StatelessWidget {
  final HabitRow row;
  final double rate;
  final int index;
  const _RateBar({required this.row, required this.rate, required this.index});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final color = rowColor(row.key);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text('${row.emoji} ${l10n.get(row.key)}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelLarge?.copyWith(color: p.ink)),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              return Stack(
                children: [
                  Container(
                      height: 14,
                      decoration: BoxDecoration(color: p.border.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(7))),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: rate.clamp(0.0, 1.0)),
                    duration: AppMotion.ring + Duration(milliseconds: 80 * index),
                    curve: AppMotion.emphasized,
                    builder: (context, v, _) => Container(
                      width: c.maxWidth * v,
                      height: 14,
                      decoration: BoxDecoration(color: color.withValues(alpha: 0.75), borderRadius: BorderRadius.circular(7)),
                    ),
                  ),
                ],
              );
            }),
          ),
          SizedBox(
            width: 44,
            child: Text('${(rate * 100).round()}%',
                textAlign: TextAlign.end, style: context.text.labelLarge?.copyWith(color: color, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }
}
