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
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/dashboard/hero_header.dart' show formatHijri;
import '../widgets/journal/decor.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/ui/cards.dart';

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
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 24, AppSpace.page, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.get('insights'), style: context.text.displaySmall),
          Squiggle(color: p.margin, width: 120),
          Text(
            '${DateFormat('d MMM', lang).format(week.first)} — ${DateFormat('d MMM', lang).format(week.last)}',
            style: context.text.titleMedium?.copyWith(color: p.muted),
          ),
        ],
      ),
    );

    if (history.isEmpty) {
      return Column(
        children: [
          title,
          const SizedBox(height: 40),
          EmptyState(title: l10n.get('noDataTitle'), message: l10n.get('noDataSub')),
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

    final sections = <Widget>[
      title,
      // Sticky-note stats
      Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 26, 8, AppSpace.page, 10),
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: context.text.headlineMedium?.copyWith(color: const Color(0xFF2E2614), height: 1.1)),
            Text(label, style: context.text.labelLarge?.copyWith(color: const Color(0xFF6A5C38))),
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
                        duration: AppMotion.slow,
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
              Text(emoji),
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
                  child: Icon(Icons.expand_more_rounded, color: p.muted),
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
    );
  }
}
