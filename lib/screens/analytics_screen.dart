import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';

import '../l10n/app_localizations.dart';
import '../logic/day_score.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart';
import '../providers/gamification_provider.dart';
import '../providers/ui_chrome_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/dashboard/hero_header.dart' show formatHijri;
import '../widgets/journal/decor.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/cards.dart';
import '../data/docs/library.dart';
import '../data/docs/fitness.dart';
import '../data/docs/synced_doc.dart';
import '../widgets/knowledge/library_widgets.dart' show libColors, libPainter;
import '../widgets/fitness/fitness_widgets.dart' show sportName;
import '../widgets/illustrations/base.dart';
import '../widgets/journal/doodle_icons.dart';
import '../logic/period_summary.dart';
import '../providers/weekly_engine_provider.dart';
import '../widgets/weekly/weekly_review_prompt.dart';

/// "Review" pages of the journal.
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final role = ref.watch(userRoleProvider);
    ref.watch(dailyEntryProvider); // refresh when today changes
    return ValueListenableBuilder(
      valueListenable: Hive.box<DailyEntry>('daily_entries').listenable(),
      builder: (context, _, __) {
        final history = HistoryRepo.forRole(role);
        return SingleChildScrollView(
          child: PaperBackground(
            kind: PaperKind.grid,
            margin: true,
            child: SafeArea(
              bottom: false,
              child: _Body(history: history, role: role),
            ),
          ),
        );
      },
    );
  }
}

class _Body extends ConsumerWidget {
  final List<DailyEntry> history;
  final UserRole role;
  const _Body({required this.history, required this.role});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final stats = ref.watch(gamificationProvider);
    final habits = ref.watch(habitsProvider);
    final today = DateUtils.dateOnly(DateTime.now());
    final week = List.generate(7, (i) => today.subtract(Duration(days: 6 - i)));

    final title = Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 24, AppSpace.page, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(
            title: l10n.get('insights'),
            subtitle: '${DateFormat('d MMM', lang).format(week.first)} — ${DateFormat('d MMM', lang).format(week.last)}',
            bottomGap: 0,
          ),
        ],
      ),
    );

    if (history.isEmpty) {
      return Column(
        children: [
          title,
          const SizedBox(height: 40),
          EmptyState(
            title: l10n.get('noDataTitle'),
            message: l10n.get('noDataSub'),
            actionLabel: l10n.get('today'),
            onAction: () => ref.read(homeTabProvider.notifier).state = 0,
          ),
          const SizedBox(height: 120),
        ],
      );
    }

    final weekScores = week.map((d) {
      final e = HistoryRepo.onDay(history, d);
      return e == null ? null : DayScore.of(e, role, habits: habits);
    }).toList();
    final avg = (weekScores.map((s) => s?.percent ?? 0).fold<int>(0, (a, b) => a + b) / 7).round();
    final fardWeek = weekScores.map((s) => s?.fardDone ?? 0).fold<int>(0, (a, b) => a + b);
    final pages = history.fold<int>(0, (a, e) => a + e.quranPages);

    // Logged days this week and last, one pass over history already loaded,
    // so the calm weekly-review prompt costs no extra scan.
    final thisWeekStart = weekStart(today, start: ref.watch(weekStartDayProvider));
    var loggedThisWeek = 0, loggedLastWeek = 0;
    for (final e in history) {
      final d = HistoryRepo.dateOf(e);
      if (d == null) continue;
      if (!d.isBefore(thisWeekStart)) {
        loggedThisWeek++;
      } else if (!d.isBefore(thisWeekStart.subtract(const Duration(days: 7)))) {
        loggedLastWeek++;
      }
    }

    final sections = <Widget>[
      title,
      WeeklyReviewPrompt(loggedThisWeek: loggedThisWeek, loggedLastWeek: loggedLastWeek),
      // Sticky-note stats
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 8, AppSpace.page, 10),
        child: Wrap(
          spacing: 14,
          runSpacing: 16,
          children: [
            _StatNote(value: '$avg%', label: l10n.get('avgScore'), color: const Color(0xFFFFE98A), angle: -0.03),
            _StatNote(value: '$fardWeek/35', label: l10n.get('fardThisWeek'), color: const Color(0xFFBFE8D6), angle: 0.025),
            _StatNote(value: '$pages', label: l10n.get('totalPages'), color: const Color(0xFFFFCFD8), angle: 0.02),
            _StatNote(value: '🔥 ${stats.longestStreak}', label: l10n.get('bestStreak'), color: const Color(0xFFCFDcff), angle: -0.025),
          ],
        ),
      ),
      const SizedBox(height: 18),
      SectionCard(
        index: 0,
        title: l10n.get('weeklyProgress'),
        emoji: '📈',
        color: p.pen,
        child: _WeekChart(days: week, scores: weekScores, lang: lang),
      ),
      const SizedBox(height: 26),
      SectionCard(
        index: 1,
        title: l10n.get('prayerConsistency'),
        emoji: '🕌',
        color: p.pen,
        paper: PaperKind.dots,
        child: _HabitTracker(days: week, history: history, lang: lang),
      ),
      const SizedBox(height: 26),
      SectionCard(
        index: 2,
        title: l10n.get('last5Weeks'),
        emoji: '🗓',
        color: p.accent,
        child: _Heatmap(history: history, today: today),
      ),
      if (role != UserRole.child) ...[
        const SizedBox(height: 26),
        SectionCard(
          index: 3,
          title: l10n.get('myLibrary'),
          emoji: '📚',
          color: CategoryColors.knowledge,
          child: const _LibraryInsights(),
        ),
        const SizedBox(height: 26),
        SectionCard(
          index: 4,
          title: l10n.get('mySports'),
          emoji: '🏅',
          color: CategoryColors.fitness,
          child: _SportsInsights(days: week),
        ),
        const SizedBox(height: 26),
        SectionCard(
          index: 0,
          title: l10n.get('myTasks'),
          emoji: '📝',
          color: CategoryColors.tasks,
          paper: PaperKind.ruled,
          child: _TaskHistory(history: history, lang: lang),
        ),
      ],
      GroupLabel(l10n.get('history')),
      ...history.take(14).toList().asMap().entries.map(
            (e) => Padding(
              padding: const EdgeInsets.only(bottom: 18),
              child: _DiaryEntry(entry: e.value, role: role, lang: lang, index: e.key, habits: habits),
            ),
          ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < sections.length; i++)
          sections[i].animate(delay: AppMotion.stagger * math.min(i, 8)).fadeIn(duration: 350.ms).slideY(begin: 0.05),
        const SizedBox(height: 120),
      ],
    );
  }
}

class _StatNote extends StatelessWidget {
  final String value;
  final String label;
  final Color color;
  final double angle;
  const _StatNote({required this.value, required this.label, required this.color, required this.angle});

  @override
  Widget build(BuildContext context) {
    final w = (MediaQuery.sizeOf(context).width - (AppSpace.page * 2 + 26) - 14) / 2;
    return SizedBox(
      width: w,
      child: StickyNote(
        color: color,
        angle: angle,
        edge: angle > 0 ? NoteEdge.torn : NoteEdge.spiral,
        curl: angle < 0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: context.text.headlineMedium?.copyWith(color: NoteInk.onPaper, height: 1.1)),
            Text(label, style: context.text.labelLarge?.copyWith(color: NoteInk.mutedOnPaper)),
          ],
        ),
      ),
    );
  }
}

/// Hatched pen bars that grow in.
class _WeekChart extends StatelessWidget {
  final List<DateTime> days;
  final List<DayScore?> scores;
  final String lang;
  const _WeekChart({required this.days, required this.scores, required this.lang});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 190,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: List.generate(7, (i) {
          final v = (scores[i]?.progress ?? 0);
          return Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text('${(v * 100).round()}', style: context.text.labelMedium?.copyWith(color: p.muted)),
                const SizedBox(height: 2),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: v),
                  duration: Duration(milliseconds: 700 + i * 70),
                  curve: Curves.easeOutBack,
                  builder: (context, t, _) => CustomPaint(
                    size: Size(26, math.max(4, 130 * t.clamp(0.0, 1.05))),
                    painter: _BarPainter(p.pen, p.ink.withValues(alpha: 0.7), i),
                  ),
                ),
                const SizedBox(height: 6),
                Text(DateFormat('E', lang).format(days[i]),
                    maxLines: 1, overflow: TextOverflow.clip, style: context.text.labelMedium),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  final Color fill, outline;
  final int seed;
  _BarPainter(this.fill, this.outline, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    canvas.save();
    canvas.clipRect(r);
    final hatch = Sketch.pen(fill.withValues(alpha: 0.75), width: 2.2);
    for (double y = size.height; y > -size.width; y -= 6) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y - size.width), hatch);
    }
    canvas.restore();
    canvas.drawPath(Sketch.rect(r.deflate(1), seed + 100, amp: 0.7), Sketch.pen(outline, width: 1.5));
  }

  @override
  bool shouldRepaint(_BarPainter old) => false;
}

/// Bullet-journal habit tracker: prayers × last 7 days.
class _HabitTracker extends StatelessWidget {
  final List<DateTime> days;
  final List<DailyEntry> history;
  final String lang;
  const _HabitTracker({required this.days, required this.history, required this.lang});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final entries = days.map((d) => HistoryRepo.onDay(history, d)).toList();
    return Column(
      children: [
        Row(
          children: [
            const SizedBox(width: 70),
            ...days.map((d) => Expanded(
                  child: Text('${d.day}', textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
                )),
          ],
        ),
        for (final k in fardPrayers)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 2),
            decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.ruled))),
            child: Row(
              children: [
                SizedBox(width: 70, child: Text(l10n.get(k), style: context.text.titleSmall)),
                ...List.generate(7, (i) {
                  final done = entries[i]?.prayerStatus[k]?.fard == true;
                  return Expanded(
                    child: Center(
                      child: SketchCheckbox(
                        checked: done,
                        color: p.pen,
                        boxColor: p.border,
                        size: 24,
                        cross: true,
                        seed: i * 7 + k.length,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
      ],
    );
  }
}

/// 5 weeks of dots; bigger, darker ink = more fard prayers that day.
class _Heatmap extends StatelessWidget {
  final List<DailyEntry> history;
  final DateTime today;
  const _Heatmap({required this.history, required this.today});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final start = today.subtract(const Duration(days: 34));
    return Column(
      children: [
        for (var w = 0; w < 5; w++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: List.generate(7, (d) {
                final day = start.add(Duration(days: w * 7 + d));
                final e = HistoryRepo.onDay(history, day);
                final n = e == null ? 0 : fardPrayers.where((k) => e.prayerStatus[k]?.fard == true).length;
                final t = n / 5;
                return Expanded(
                  child: Center(
                    child: Tooltip(
                      message: '${DateFormat('d/M').format(day)} · $n/5',
                      child: AnimatedContainer(
                        duration: AppMotion.perhaps(context, AppMotion.slow),
                        width: 10 + 16 * t,
                        height: 10 + 16 * t,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: n == 0 ? Colors.transparent : Color.lerp(p.pen.withValues(alpha: 0.25), p.pen, t),
                          border: Border.all(color: n == 0 ? p.border : Colors.transparent, width: 1.2),
                        ),
                      ),
                    ),
                  ),
                );
              }),
            ),
          ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Text(l10n.get('less'), style: context.text.labelSmall?.copyWith(color: p.muted)),
            const SizedBox(width: 6),
            for (final t in [0.2, 0.5, 0.8, 1.0])
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 2),
                width: 8 + 8 * t,
                height: 8 + 8 * t,
                decoration: BoxDecoration(shape: BoxShape.circle, color: Color.lerp(p.pen.withValues(alpha: 0.25), p.pen, t)),
              ),
            const SizedBox(width: 6),
            Text(l10n.get('more'), style: context.text.labelSmall?.copyWith(color: p.muted)),
          ],
        ),
      ],
    );
  }
}

/// One past day written like a diary entry; tap to unfold the details.
class _DiaryEntry extends StatefulWidget {
  final DailyEntry entry;
  final UserRole role;
  final String lang;
  final int index;
  final Set<String> habits;
  const _DiaryEntry({required this.entry, required this.role, required this.lang, required this.index, required this.habits});

  @override
  State<_DiaryEntry> createState() => _DiaryEntryState();
}

class _DiaryEntryState extends State<_DiaryEntry> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final e = widget.entry;
    final date = HistoryRepo.dateOf(e) ?? DateTime.now();
    final s = DayScore.of(e, widget.role, habits: widget.habits);

    Widget line(String emoji, String title, String value, bool ok) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              EmojiGlyph(emoji, size: 22),
              const SizedBox(width: 8),
              Text('$title: ', style: context.text.titleSmall),
              Expanded(
                child: Text(value,
                    style: context.text.bodyMedium?.copyWith(color: ok ? p.success : p.muted)),
              ),
            ],
          ),
        );

    return JournalNote(
      index: widget.index + 2,
      tape: widget.index.isEven,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      child: Semantics(
        button: true,
        expanded: _open,
        label: '${AppLocalizations.of(context).get('dayDetails')}: ${DateFormat(widget.lang == 'ar' ? 'EEEE، d MMMM yyyy' : 'EEEE, d MMM yyyy', widget.lang).format(date)}',
        onTap: () => setState(() => _open = !_open),
        child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _open = !_open),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat(widget.lang == 'ar' ? 'EEEE، d MMMM yyyy' : 'EEEE, d MMM yyyy', widget.lang).format(date),
                        style: context.text.titleLarge,
                      ),
                      Text('☾ ${formatHijri(date, widget.lang)}',
                          style: context.text.labelMedium?.copyWith(color: p.muted)),
                    ],
                  ),
                ),
                SketchRing(
                  progress: s.progress,
                  size: 48,
                  color: p.pen,
                  track: p.border.withValues(alpha: 0.5),
                  seed: date.day,
                  child: Text('${s.percent}%', style: context.text.labelMedium?.copyWith(color: p.pen)),
                ),
                AnimatedRotation(
                  turns: _open ? 0.5 : 0,
                  duration: AppMotion.medium,
                  child: Doodle(Icons.expand_more_rounded, color: p.muted),
                ),
              ],
            ),
            AnimatedSize(
              duration: AppMotion.medium,
              curve: AppMotion.emphasized,
              child: !_open
                  ? const SizedBox(width: double.infinity)
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Column(
                        children: [
                          line('📖', l10n.get('quran'),
                              e.quranRead ? l10n.fmt('readPages', {'n': e.quranPages}) : l10n.get('notRead'), e.quranRead),
                          line('🕌', l10n.get('prayers'), '${s.fardDone}/5', s.fardDone == 5),
                          if (widget.role == UserRole.child)
                            line('⭐', l10n.get('stars'), '${s.stars} · ${e.childMood}', true)
                          else ...[
                            line('💪', l10n.get('fitness'), '${e.fitnessDuration} ${l10n.get('minutes')}', e.fitnessDuration > 0),
                            line('💧', l10n.get('water'), '${e.waterIntake} ${l10n.get('glasses')}', e.waterIntake >= 8),
                          ],
                          line('★', l10n.get('mainTask'), e.mainTask.isEmpty ? l10n.get('noTask') : e.mainTask, e.mainTaskCompleted),
                        ],
                      ),
                    ),
            ),
          ],
        ),
        ),
      ),
    );
  }
}


/// Library progress: every item with its bar, plus totals.
class _LibraryInsights extends ConsumerWidget {
  const _LibraryInsights();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final items = ref.watch(libraryProvider);
    if (items.isEmpty) {
      return Text(l10n.get('libraryEmpty'), style: context.text.bodyMedium?.copyWith(color: p.muted));
    }
    final now = DateTime.now();
    final finished = items.where((e) => e.finished).length;
    final week = items.fold<int>(0, (a, e) => a + e.unitsInLast(7, now));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('🏅 $finished ${l10n.get('finishedItems')} · ✍ $week ${l10n.get('thisWeekUnits')}',
            style: context.text.titleMedium),
        const SizedBox(height: 8),
        for (final e in items)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                Illustration(painter: libPainter(e.type), color: libColors[e.color % libColors.length], size: 40, done: e.finished),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // No ellipsis: a long book title wraps instead of vanishing.
                      Text(e.title, style: context.text.titleSmall),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: e.progress,
                          minHeight: 7,
                          backgroundColor: p.ruled,
                          color: libColors[e.color % libColors.length],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(e.finished ? '✓' : '${(e.progress * 100).round()}%',
                    style: context.text.titleSmall?.copyWith(color: e.finished ? p.success : p.muted)),
              ],
            ),
          ),
      ],
    );
  }
}

/// Minutes per sport over the week shown.
class _SportsInsights extends ConsumerWidget {
  final List<DateTime> days;
  const _SportsInsights({required this.days});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final doc = ref.watch(fitnessProvider);
    final totals = <String, int>{};
    for (final d in days) {
      doc.on(dayKey(d)).forEach((k, v) => totals[k] = (totals[k] ?? 0) + v);
    }
    if (totals.isEmpty) {
      return Text(l10n.get('noWorkoutsYet'), style: context.text.bodyMedium?.copyWith(color: p.muted));
    }
    final maxV = totals.values.reduce((a, b) => a > b ? a : b);
    final sum = totals.values.fold(0, (a, b) => a + b);
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('⏱ $sum ${l10n.get('minutes')} · ${l10n.get('weeklyProgress')}', style: context.text.titleMedium),
        const SizedBox(height: 8),
        for (final e in sorted)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 3),
            child: Row(
              children: [
                SizedBox(width: 28, child: Text(doc.sport(e.key).emoji, style: const TextStyle(fontSize: 20))),
                // Flexible, wrapping name: a custom sport name is never
                // ellipsised into unreadability at large text scale.
                Expanded(
                  flex: 2,
                  child: Text(sportName(doc.sport(e.key), l10n), style: context.text.titleSmall),
                ),
                Expanded(
                  flex: 3,
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: e.value / maxV),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, v, _) => Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: FractionallySizedBox(
                        widthFactor: v.clamp(0.02, 1.0),
                        child: Container(height: 12, color: CategoryColors.fitness.withValues(alpha: 0.7)),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Text('${e.value}', style: context.text.titleSmall?.copyWith(color: CategoryColors.fitness)),
              ],
            ),
          ),
      ],
    );
  }
}

/// The task of the day over recent days: done ✓, not done ✕, moved on ↪.
/// Task-of-the-day history with gentle filters (all / still open /
/// finished) and a guilt-free weekly finished count. Pattern inspired by
/// moabedo/my-tasks-skill (MIT) — one place, kind filters, weekly count;
/// original implementation, no code copied.
class _TaskHistory extends StatefulWidget {
  final List<DailyEntry> history;
  final String lang;
  const _TaskHistory({required this.history, required this.lang});

  @override
  State<_TaskHistory> createState() => _TaskHistoryState();
}

class _TaskHistoryState extends State<_TaskHistory> {
  int _filter = 0; // 0 all, 1 still open, 2 finished

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final all = widget.history.where((e) => e.mainTask.trim().isNotEmpty).toList();
    if (all.isEmpty) {
      return Text(l10n.get('noTask'), style: context.text.bodyMedium?.copyWith(color: p.muted));
    }
    final today = DateUtils.dateOnly(DateTime.now());
    final finishedWeek = all.where((e) {
      final d = HistoryRepo.dateOf(e);
      return e.mainTaskCompleted && d != null && !d.isBefore(today.subtract(const Duration(days: 6)));
    }).length;
    final rows = all
        .where((e) => _filter == 0 || (_filter == 1 ? !e.mainTaskCompleted : e.mainTaskCompleted))
        .take(10)
        .toList();
    final labels = [l10n.get('tasksAll'), l10n.get('tasksOpen'), l10n.get('tasksFinished')];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(l10n.fmt('finishedThisWeek', {'n': finishedWeek}),
            style: context.text.labelLarge?.copyWith(color: p.success)),
        const SizedBox(height: 10),
        Wrap(spacing: 8, children: [
          for (var i = 0; i < labels.length; i++)
            Semantics(
              button: true,
              selected: _filter == i,
              label: labels[i],
              onTap: () => setState(() => _filter = i),
              child: ExcludeSemantics(
                child: GestureDetector(
                  onTap: () => setState(() => _filter = i),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    decoration: BoxDecoration(
                      color: _filter == i ? p.pen.withValues(alpha: 0.14) : p.card,
                      borderRadius: BorderRadius.circular(AppRadius.lg),
                      border: Border.all(color: _filter == i ? p.pen : p.border, width: _filter == i ? 2 : 1),
                    ),
                    child: Text(labels[i], style: context.text.labelLarge?.copyWith(color: p.ink)),
                  ),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        for (final e in rows)
          () {
            final date = HistoryRepo.dateOf(e) ?? DateTime.now();
            final next = HistoryRepo.onDay(widget.history, date.add(const Duration(days: 1)));
            final rolled = !e.mainTaskCompleted && next != null && next.mainTask.trim() == e.mainTask.trim();
            // No ✕ for an unfinished day — a quiet dot, not a verdict.
            final mark = e.mainTaskCompleted ? '✓' : (rolled ? '↪' : '·');
            final color = e.mainTaskCompleted ? p.success : (rolled ? p.accent : p.muted);
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 6),
              decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.ruled))),
              child: Row(
                children: [
                  SizedBox(width: 26, child: Text(mark, style: TextStyle(color: color, fontSize: 18, fontWeight: FontWeight.w900))),
                  Expanded(child: Text(e.mainTask, style: context.text.titleMedium)),
                  Text(DateFormat('d MMM', widget.lang).format(date), style: context.text.labelMedium?.copyWith(color: p.muted)),
                ],
              ),
            );
          }(),
      ],
    );
  }
}
