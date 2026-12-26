import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/friday.dart';
import '../../logic/khatma.dart';
import '../../models/daily_entry.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../stateful_text_field.dart';
import '../ui/cards.dart';
import '../ui/inputs.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';
import 'friday_cards.dart';

// =================================================================== Khatma

/// Quran plan block inside the Quran section: where you are in the mushaf,
/// today's portion, days left — or a button to start a plan.
class KhatmaBlock extends ConsumerWidget {
  final Color color;
  const KhatmaBlock({super.key, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final plan = ref.watch(khatmaPlanProvider);
    final live = ref.watch(dailyEntryProvider);
    final role = ref.watch(userRoleProvider);
    final day = ref.watch(currentDateProvider);
    final notifier = ref.read(dailyEntryProvider.notifier);

    if (plan == null) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _pagesRow(context, l10n, live.quranPages, null, notifier, ref),
          const SizedBox(height: 8),
          TapScale(
            onTap: () => showKhatmaSheet(context, ref),
            child: SketchBorder(
              color: color,
              seed: 77,
              fill: color.withValues(alpha: 0.06),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
              child: Row(
                children: [
                  const Text('📅', style: TextStyle(fontSize: 22)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(l10n.get('startKhatma'), style: context.text.titleMedium?.copyWith(color: color)),
                        Text(l10n.get('startKhatmaSub'), style: context.text.labelSmall?.copyWith(color: p.muted)),
                      ],
                    ),
                  ),
                  Doodle(Icons.chevron_right_rounded, color: color),
                ],
              ),
            ),
          ),
        ],
      );
    }

    return ValueListenableBuilder(
      valueListenable: Hive.box<DailyEntry>('daily_entries').listenable(),
      builder: (context, _, __) {
        final k = computeKhatma(plan, HistoryRepo.forRole(role), live, day);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    k.finished
                        ? l10n.get('khatmaDone')
                        : l10n.fmt('reachedPage', {'p': k.currentPage, 'j': k.juz}),
                    style: context.text.titleMedium,
                  ),
                ),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: l10n.get('editPlan'),
                  icon: Doodle(Icons.edit_note_rounded, color: p.muted),
                  onPressed: () => showKhatmaSheet(context, ref),
                ),
              ],
            ),
            _MushafBar(progress: k.overall, color: color),
            const SizedBox(height: 4),
            Text(
              l10n.fmt('daysLeftPages', {'d': k.daysLeft, 'n': mushafPages - k.currentPage}),
              style: context.text.labelMedium?.copyWith(color: p.muted),
            ),
            const SizedBox(height: 10),
            _pagesRow(context, l10n, live.quranPages, k.todayGoal, notifier, ref),
          ],
        );
      },
    );
  }

  Widget _pagesRow(BuildContext context, AppLocalizations l10n, int pages, int? goal, dynamic notifier, WidgetRef ref) {
    final p = context.palette;
    void setPages(int v) {
      notifier.updateQuranPages(v);
      // Reaching today's portion ticks the daily wird automatically.
      final data = ref.read(dailyEntryProvider);
      if (goal != null && v >= goal && !data.quranRead) notifier.updateQuranRead(true);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(goal == null ? l10n.get('pagesRead') : l10n.get('todayPortion'), style: context.text.titleMedium),
                  if (goal != null) ...[
                    Text(l10n.fmt('ofGoal', {'n': pages, 'g': goal}),
                        style: context.text.labelMedium?.copyWith(color: pages >= goal ? p.success : p.muted)),
                    const SizedBox(height: 4),
                    _HatchBar(progress: goal == 0 ? 1 : pages / goal, color: color),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            NumberStepper(
              value: pages,
              max: mushafPages,
              color: color,
              unit: l10n.get('pages'),
              quickAdds: const [5, 10],
              editable: true,
              onChanged: setPages,
            ),
          ],
        ),
        // One tap logs the whole portion (21 taps on a 30-day plan before).
        // Exact-set, so a double-tap is idempotent; it disappears once
        // reached, and the label states exactly what it records.
        if (goal != null && goal > 0 && pages < goal) ...[
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TapScale(
              key: const ValueKey('quran-portion-done'),
              minTarget: 48,
              semanticLabel: '${l10n.get('todayPortion')}: $goal ${l10n.get('pages')}',
              onTap: () => setPages(goal),
              child: SketchBorder(
                color: color,
                seed: 21,
                fill: color.withValues(alpha: 0.10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Text('✓ ${l10n.get('todayPortion')} · $goal',
                    style: context.text.titleSmall?.copyWith(color: color, fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

Future<void> showKhatmaSheet(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final current = ref.read(khatmaPlanProvider);
  var days = current?.days ?? 30;
  var startJuz = current == null ? 1 : juzOfPage(current.startPage);
  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final p = context.palette;
        Widget choice(String label, bool sel, VoidCallback onTap, int seed) => TapScale(
              onTap: onTap,
              child: SketchBorder(
                color: sel ? p.pen : p.border,
                width: sel ? 2.2 : 1.2,
                seed: seed,
                fill: sel ? p.highlighter : null,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                child: Text(label, style: context.text.titleSmall?.copyWith(color: sel ? p.pen : p.ink)),
              ),
            );
        final perDay = ((mushafPages - juzStartPage[startJuz - 1] + 1) / days).ceil();
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('📅 ${l10n.get('khatmaPlan')}', style: context.text.headlineSmall),
                const SizedBox(height: 12),
                Text(l10n.get('finishIn'), style: context.text.titleMedium),
                const SizedBox(height: 6),
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final d in const [7, 15, 30, 60, 90])
                    choice(l10n.fmt('nDays', {'n': d}), days == d, () => setState(() => days = d), d),
                ]),
                const SizedBox(height: 14),
                Text(l10n.get('startFromJuz'), style: context.text.titleMedium),
                const SizedBox(height: 6),
                SizedBox(
                  height: 44,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: 30,
                    separatorBuilder: (_, __) => const SizedBox(width: 6),
                    itemBuilder: (_, i) => choice('${i + 1}', startJuz == i + 1, () => setState(() => startJuz = i + 1), i),
                  ),
                ),
                const SizedBox(height: 14),
                StickyNote(
                  angle: 0.01,
                  child: Text(l10n.fmt('perDayHint', {'n': perDay}),
                      style: context.text.titleMedium?.copyWith(color: NoteInk.onPaper)),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    if (current != null)
                      TextButton(
                        onPressed: () {
                          ref.read(khatmaPlanProvider.notifier).set(null);
                          Navigator.pop(context);
                        },
                        child: Text(l10n.get('stopPlan'), style: TextStyle(color: p.margin)),
                      ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () {
                        final today = DateTime.now();
                        ref.read(khatmaPlanProvider.notifier).set(KhatmaPlan(
                              start: DateTime(today.year, today.month, today.day),
                              days: days,
                              startPage: juzStartPage[startJuz - 1],
                            ));
                        Navigator.pop(context);
                      },
                      child: Text(l10n.get('savePlan')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    ),
  );
}

/// The whole mushaf as a pen-drawn bar with juz ticks.
class _MushafBar extends StatelessWidget {
  final double progress;
  final Color color;
  const _MushafBar({required this.progress, required this.color});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: progress),
      duration: AppMotion.ring,
      curve: AppMotion.emphasized,
      builder: (context, v, _) => CustomPaint(
        size: const Size(double.infinity, 22),
        painter: _MushafPainter(v, color, p.ink.withValues(alpha: 0.55), Directionality.of(context) == TextDirection.rtl),
      ),
    );
  }
}

class _MushafPainter extends CustomPainter {
  final double v;
  final Color fill, ink;
  final bool rtl;
  _MushafPainter(this.v, this.fill, this.ink, this.rtl);

  @override
  void paint(Canvas canvas, Size size) {
    final r = Rect.fromLTWH(2, 4, size.width - 4, size.height - 8);
    final w = r.width * v;
    final f = rtl ? Rect.fromLTRB(r.right - w, r.top, r.right, r.bottom) : Rect.fromLTWH(r.left, r.top, w, r.height);
    canvas.drawRect(f, Paint()..color = fill.withValues(alpha: 0.75));
    for (var j = 1; j < 30; j++) {
      final x = rtl ? r.right - r.width * j / 30 : r.left + r.width * j / 30;
      canvas.drawLine(Offset(x, r.bottom - (j % 5 == 0 ? 8 : 4)), Offset(x, r.bottom), Sketch.pen(ink, width: 1));
    }
    canvas.drawPath(Sketch.rect(r, 404, amp: 0.6), Sketch.pen(ink, width: 1.5));
  }

  @override
  bool shouldRepaint(_MushafPainter old) => old.v != v;
}

class _HatchBar extends StatelessWidget {
  final double progress;
  final Color color;
  const _HatchBar({required this.progress, required this.color});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(end: progress.clamp(0.0, 1.0)),
      duration: AppMotion.ring,
      curve: AppMotion.emphasized,
      builder: (context, v, _) => CustomPaint(
        size: const Size(double.infinity, 12),
        painter: _Hatch(v, color, context.palette.ink.withValues(alpha: 0.5), Directionality.of(context) == TextDirection.rtl),
      ),
    );
  }
}

class _Hatch extends CustomPainter {
  final double v;
  final Color fill, ink;
  final bool rtl;
  _Hatch(this.v, this.fill, this.ink, this.rtl);
  @override
  void paint(Canvas canvas, Size size) {
    final r = (Offset.zero & size).deflate(1.5);
    final w = r.width * v;
    canvas.save();
    canvas.clipRect(rtl ? Rect.fromLTRB(r.right - w, r.top, r.right, r.bottom) : Rect.fromLTWH(r.left, r.top, w, r.height));
    for (double x = r.left - r.height; x < r.right; x += 5) {
      canvas.drawLine(Offset(x, r.bottom), Offset(x + r.height, r.top), Sketch.pen(fill, width: 2.2));
    }
    canvas.restore();
    canvas.drawPath(Sketch.rect(r, 33, amp: 0.5), Sketch.pen(ink, width: 1.3));
  }

  @override
  bool shouldRepaint(_Hatch old) => old.v != v;
}

// ================================================================== Salawat

/// Tap counter for salawat on the Prophet ﷺ, with the 0–100 scale from the
/// printed journal (10, 20, 40, 60, 80, 100).
class SalawatCounter extends ConsumerStatefulWidget {
  final Color color;
  const SalawatCounter({super.key, required this.color});

  @override
  ConsumerState<SalawatCounter> createState() => _SalawatCounterState();
}

class _SalawatCounterState extends ConsumerState<SalawatCounter> with SingleTickerProviderStateMixin {
  late final AnimationController _ripple = AnimationController(vsync: this, duration: const Duration(milliseconds: 500));

  @override
  void dispose() {
    _ripple.dispose();
    super.dispose();
  }

  void _add(int n) {
    final data = ref.read(dailyEntryProvider);
    final before = data.salawatCount;
    final after = before + n;
    ref.read(dailyEntryProvider.notifier).updateSalawat(after);
    HapticFeedback.selectionClick();
    _ripple.forward(from: 0);
    if (before < 100 && after >= 100) Celebration.burst(context, count: 50);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final c = widget.color;
    final count = ref.watch(salawatCountProvider);
    final notifier = ref.read(dailyEntryProvider.notifier);

    return Row(
      children: [
        // The big tap button
        Semantics(
          button: true,
          label: '${l10n.get('salawat')}: $count',
          hint: l10n.get('salawatHint'),
          onTap: () => _add(1),
          child: ExcludeSemantics(
            child: GestureDetector(
          onTap: () => _add(1),
          onLongPress: () {
            HapticFeedback.mediumImpact();
            notifier.updateSalawat(count - 1);
          },
          child: SizedBox(
            width: 96,
            height: 96,
            child: AnimatedBuilder(
              animation: _ripple,
              builder: (context, child) => CustomPaint(
                painter: _RipplePainter(_ripple.value, c),
                child: child,
              ),
              child: SketchRing(
                progress: (count / 100).clamp(0.0, 1.0),
                size: 96,
                stroke: 3.4,
                color: c,
                track: p.border.withValues(alpha: 0.5),
                seed: 909,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 160),
                      transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                      child: Text('$count',
                          key: ValueKey(count), style: context.text.headlineMedium?.copyWith(color: c, height: 1)),
                    ),
                    Text(l10n.get('tap'), style: context.text.labelSmall?.copyWith(color: p.muted)),
                  ],
                ),
              ),
            ),
          ),
            ),
          ),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.get('salawat'), style: context.text.titleMedium),
              Text('اللهم صلِّ وسلم على نبينا محمد',
                  textDirection: TextDirection.rtl, style: context.text.labelMedium?.copyWith(color: p.muted)),
              const SizedBox(height: 8),
              _ScaleBar(count: count, color: c),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final n in const [10, 33])
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8),
                      child: TapScale(
                        semanticLabel: '${l10n.get('salawat')} +$n',
                        onTap: () => _add(n),
                        child: SketchBorder(
                          color: c,
                          seed: n,
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          child: Text('+$n', style: context.text.titleSmall?.copyWith(color: c)),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RipplePainter extends CustomPainter {
  final double t;
  final Color color;
  _RipplePainter(this.t, this.color);
  @override
  void paint(Canvas canvas, Size size) {
    if (t == 0 || t == 1) return;
    canvas.drawCircle(size.center(Offset.zero), size.width / 2 * (0.8 + 0.4 * t),
        Paint()
          ..color = color.withValues(alpha: (1 - t) * 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3);
  }

  @override
  bool shouldRepaint(_RipplePainter old) => old.t != t;
}

/// Segmented 0–100 bar with the journal's milestones.
class _ScaleBar extends StatelessWidget {
  final int count;
  final Color color;
  const _ScaleBar({required this.count, required this.color});

  static const marks = [10, 20, 40, 60, 80, 100];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Row(
          children: [
            for (var i = 0; i < marks.length; i++)
              Expanded(
                child: AnimatedContainer(
                  duration: AppMotion.perhaps(context, AppMotion.medium),
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 1),
                  decoration: BoxDecoration(
                    color: count >= marks[i] ? color.withValues(alpha: 0.8) : Colors.transparent,
                    border: Border.all(color: p.ink.withValues(alpha: 0.5), width: 1.2),
                  ),
                ),
              ),
          ],
        ),
        Row(
          children: [
            for (final m in marks)
              Expanded(
                child: Text('$m', textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: p.muted, fontSize: 11)),
              ),
          ],
        ),
      ],
    );
  }
}

// =============================================================== Reflection

/// End-of-day reflection written on lined paper; a different prompt each day.
class ReflectionCard extends ConsumerWidget {
  final int index;
  const ReflectionCard({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final data = ref.watch(dailyEntryProvider);
    final day = ref.watch(currentDateProvider);
    final prompt = l10n.get('reflect${day.weekday % 7}');
    return SectionCard(
      index: index,
      title: l10n.get('reflection'),
      emoji: '🖋️',
      color: p.pen,
      paper: PaperKind.ruled,
      progress: data.reflection.trim().isEmpty ? 0 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('“$prompt”', style: context.text.titleLarge?.copyWith(color: p.pen)),
          const SizedBox(height: 6),
          StatefulTextField(
            key: ValueKey('reflection_${data.id}'),
            initialValue: data.reflection,
            minLines: 3,
            maxLines: 6,
            style: context.text.titleMedium?.copyWith(height: 1.85),
            decoration: InputDecoration(
              hintText: l10n.get('reflectionHint'),
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
            ),
            onChanged: ref.read(dailyEntryProvider.notifier).updateReflection,
          ),
        ],
      ),
    );
  }
}

// =================================================================== Friday

const fridayKeys = ['friday_kahf', 'friday_ghusl', 'friday_dua'];

/// Shown on Fridays: the day's sunnahs, and — new — **what the day carries**.
///
/// It used to list three things to do and never say why Friday is not like the
/// other six days. The virtues are now part of the card itself, each with the
/// narration it comes from.
class FridayCard extends ConsumerWidget {
  const FridayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final roleTasks = ref.watch(roleTasksProvider);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const ink = Color(0xFF3B2233);
    const softInk = Color(0xFF7A4A5E);
    const items = [('friday_kahf', '📖'), ('friday_ghusl', '🫧'), ('friday_dua', '🤲')];
    final done = fridayDone(roleTasks);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 0, AppSpace.gutterEnd, 0),
      child: StickyNote(
        color: const Color(0xFFFFD6E0),
        angle: 0.012,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('🕌 ${l10n.get('fridayTitle')}', style: context.text.headlineSmall?.copyWith(color: ink)),
            Text(l10n.get('fridaySub'), style: context.text.labelMedium?.copyWith(color: softInk)),
            const SizedBox(height: 10),
            // Why this day is not like the rest.
            Text(l10n.get('friVirtuesTitle'),
                style: context.text.titleMedium?.copyWith(color: ink, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            const FridayVirtuesList(ink: ink, muted: softInk),
            const SizedBox(height: 4),
            Text(l10n.get('friSunnahsOf'),
                style: context.text.titleMedium?.copyWith(color: ink, fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            for (final it in items)
              TapScale(
                onTap: () => notifier.updateRoleTask(it.$1, !(roleTasks[it.$1] ?? false)),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      SketchCheckbox(
                        checked: roleTasks[it.$1] ?? false,
                        color: const Color(0xFFC2185B),
                        boxColor: ink.withValues(alpha: 0.7),
                        size: 26,
                        seed: it.$1.length,
                      ),
                      const SizedBox(width: 8),
                      Text(it.$2, style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Expanded(child: Text(l10n.get(it.$1), style: context.text.titleMedium?.copyWith(color: ink))),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              fridayClosingLine(done, l10n.locale.languageCode),
              style: context.text.bodyMedium?.copyWith(color: ink, fontWeight: FontWeight.w700, height: 1.45),
            ),
            const SizedBox(height: 4),
            Text(l10n.get('friWindowNote'), style: context.text.labelSmall?.copyWith(color: softInk, height: 1.35)),
          ],
        ),
      ),
    );
  }
}

