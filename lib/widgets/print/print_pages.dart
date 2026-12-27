import 'package:flutter/material.dart';
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/docs/heart.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/day_score.dart';
import '../../logic/period_summary.dart';
import '../../models/daily_entry.dart';
import '../../models/user_role.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/base.dart';
import '../illustrations/figures.dart';
import '../illustrations/habit_icons.dart';
import '../illustrations/scenes.dart';
import '../journal/decor.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../room/room_picture.dart';

/// Logical size of one printed sheet (A4 proportions).
const printPageSize = Size(620, 877);

/// How much wider the rest is laid out beside the room, then made smaller to fit.
const _roomier = 1.18;

/// Everything a printed page shows. Pure data: no providers.
class PrintData {
  final AppLocalizations l10n;
  final String lang;
  final UserRole role;
  final Set<String>? habits;
  final List<DailyEntry> history;
  final HeartDoc heart;
  final DateTime anchor;
  final bool blank;
  final Ambience? room; // drawn on the page when given
  final CoachLook coach;

  const PrintData({
    required this.l10n,
    required this.lang,
    required this.role,
    required this.history,
    required this.heart,
    required this.anchor,
    this.habits,
    this.blank = false,
    this.room,
    this.coach = const CoachLook(),
  });

  String t(String k) => l10n.get(k);
  bool get kid => role == UserRole.child;
  bool on(String h) => !kid && (habits == null || habits!.contains(h));
  FigureStyle get figure => role == UserRole.adultFemale ? FigureStyle.woman : (kid ? FigureStyle.kid : FigureStyle.man);
}

String _hijri(DateTime d, String lang) {
  HijriCalendar.setLocal(lang == 'ar' ? 'ar' : 'en');
  final h = HijriCalendar.fromDate(d);
  return '${h.hDay} ${h.longMonthName} ${h.hYear}';
}

/// The pages to print for a period.
List<Widget> printPages(Period period, PrintData d) => switch (period) {
      Period.day => [DayPrintPage(data: d)],
      Period.week => [WeekPrintPage(data: d)],
      Period.month => [MonthPrintPage(data: d), MonthTrackerPrintPage(data: d)],
    };

// ---------------------------------------------------------------------------
// building blocks

/// One notebook sheet: paper, header with tape and stamp, footer.
class _Sheet extends StatelessWidget {
  final PrintData data;
  final String title;
  final String subtitle;
  final double? score;
  final PaperKind paper;
  final Widget? lead; // beside the room, or before the rest when it isn't drawn
  final List<DailyEntry> days; // that the room shows
  final Widget child;
  final bool fill; // child fills the sheet itself (no shrink-to-fit)
  const _Sheet({
    required this.data,
    required this.title,
    required this.subtitle,
    required this.child,
    this.score,
    this.paper = PaperKind.ruled,
    this.fill = false,
    this.lead,
    this.days = const [],
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final all = days.length, mostly = [for (final k in fardPrayers) all > 0 && days.where((e) => e.prayerStatus[k]?.fard == true).length * 2 >= all];
    final room = data.room == null
        ? null
        : RoomPicture(
            around: data.room!,
            figure: data.figure,
            coach: data.coach,
            lanterns: mostly,
            water: all == 0 ? 0 : (days.fold(0, (n, e) => n + e.waterIntake) / all).round(),
            work: all > 0 && days.any((e) => e.mainTaskCompleted) ? 1 : 0,
            reading: all > 0 && days.any((e) => e.quranRead) ? 1 : 0,
          );
    return PaperBackground(
      kind: paper,
      margin: true,
      spacing: 26,
      child: Stack(
        children: [
          PositionedDirectional(
            top: 6,
            start: 120,
            child: WashiTape(color: p.tapes[0], width: 90, height: 22, angle: -0.05, pattern: 0),
          ),
          if (room != null) PositionedDirectional(top: 6, end: 8, width: fill ? 158 : 252, height: fill ? 156 : 250, child: room),
          if (room == null)
            PositionedDirectional(
              top: 10,
              end: 26,
              child: InkStamp(center: '☾', ring: data.t('appTitle'), color: p.accent, size: 70, angle: 0.12),
            ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(56, 30, 26, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (room != null)
                  ConstrainedBox(
                    constraints: BoxConstraints(minHeight: fill ? 132 : 226),
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(end: fill ? 134 : 228),
                      child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _title(context)),
                        if (lead != null) lead!,
                      ]),
                    ),
                  )
                else ...[
                  ..._title(context),
                  if (lead != null) ...[const SizedBox(height: 10), lead!]
                ],
                const SizedBox(height: 10),
                Expanded(
                  child: fill
                      ? child
                      // never cut a page: shrink the content if it runs long
                      : LayoutBuilder(
                          builder: (c, box) => FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.topCenter,
                            // the room takes from the height, so the rest is a little smaller
                            child: SizedBox(width: box.maxWidth * (room == null ? 1 : _roomier), child: child),
                          ),
                        ),
                ),
                Center(
                  child: Text('${data.t('appTitle')} · ${data.blank ? data.t('printBlank') : DateFormat('d/M/y').format(DateTime.now())}',
                      style: context.text.labelSmall?.copyWith(color: p.muted)),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _title(BuildContext context) {
    final p = context.palette, room = data.room;
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (score != null) ...[
            SketchRing(
              progress: score!,
              size: 58,
              stroke: 3,
              color: p.pen,
              track: p.border.withValues(alpha: 0.5),
              seed: 3,
              child: Text('${(score! * 100).round()}%', style: context.text.titleMedium?.copyWith(color: p.pen, fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Highlight(
                  color: p.highlighter,
                  child: Text(title, style: context.text.headlineMedium?.copyWith(color: p.ink, height: 1.1)),
                ),
                const SizedBox(height: 2),
                InkText('☾ $subtitle', style: context.text.titleSmall?.copyWith(color: p.pen)),
              ],
            ),
          ),
          if (room == null) const SizedBox(width: 80),
        ],
      ),
      Squiggle(color: p.margin.withValues(alpha: 0.7), width: 140, seed: 5),
    ];
  }
}

/// A taped paper note with a still illustration, like the app's sections.
class _Note extends StatelessWidget {
  final String title;
  final Color color;
  final IlloPainterFn? painter;
  final String? emoji;
  final double? progress;
  final int index;
  final Widget child;
  const _Note({required this.title, required this.color, required this.child, this.painter, this.emoji, this.progress, this.index = 0});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          margin: const EdgeInsets.only(top: 6),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 8),
          decoration: BoxDecoration(
            color: p.card,
            borderRadius: BorderRadius.circular(3),
            border: Border.all(color: p.border.withValues(alpha: 0.6), width: 0.8),
            boxShadow: [BoxShadow(color: p.shadow, blurRadius: 4, offset: const Offset(0, 2))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  if (painter != null)
                    StillIllustration(painter: painter!, color: color, size: 34, done: (progress ?? 0) >= 1)
                  else if (emoji != null)
                    EmojiGlyph(emoji!, size: (22) * 1.1),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(title,
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(color: color, fontWeight: FontWeight.w800)),
                  ),
                  if (progress != null)
                    SketchRing(
                      progress: progress!,
                      size: 26,
                      stroke: 2,
                      color: color,
                      track: p.border.withValues(alpha: 0.5),
                      seed: index + 9,
                    ),
                ],
              ),
              const SizedBox(height: 4),
              child,
            ],
          ),
        ),
        PositionedDirectional(
          top: -2,
          start: index.isEven ? 16 : null,
          end: index.isEven ? null : 16,
          child: WashiTape(color: p.tapes[index % p.tapes.length], width: 44, height: 14, angle: index.isEven ? -0.08 : 0.07, pattern: index % 3),
        ),
      ],
    );
  }
}

/// One frame of an animated illustration, for paper.
class StillIllustration extends StatelessWidget {
  final IlloPainterFn painter;
  final Color color;
  final double size;
  final bool done;
  const StillIllustration({super.key, required this.painter, required this.color, this.size = 40, this.done = false});

  @override
  Widget build(BuildContext context) {
    final c = IlloColors.of(context, color);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _StillPainter(painter, c, done ? 1 : 0)),
    );
  }
}

class _StillPainter extends CustomPainter {
  final IlloPainterFn fn;
  final IlloColors c;
  final double done;
  _StillPainter(this.fn, this.c, this.done);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    fn(canvas, const Size(100, 100), 0.3, done, c);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StillPainter old) => false;
}

/// A tick box with a label, in the journal's pen.
Widget _check(BuildContext context, bool? done, String label, Color color, {double size = 18, int seed = 0, TextStyle? style}) {
  final p = context.palette;
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      SketchCheckbox(checked: done == true, color: color, boxColor: p.muted.withValues(alpha: 0.8), size: size, seed: seed),
      const SizedBox(width: 5),
      Flexible(child: InkText(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: style ?? context.text.bodyMedium?.copyWith(color: p.ink))),
    ],
  );
}

/// "label: ____value____" written on a dotted line.
Widget _field(BuildContext context, String label, String? value, {double width = 80}) {
  final p = context.palette;
  return Row(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.end,
    children: [
      Flexible(child: Text('$label: ', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: p.muted))),
      Container(
        width: width,
        decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border, width: 1))),
        child: Text(value ?? ' ', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.1)),
      ),
    ],
  );
}

/// Empty ruled lines to write on.
Widget _lines(BuildContext context, int n, {double gap = 24}) {
  final p = context.palette;
  return Column(
    children: [
      for (var i = 0; i < n; i++) Container(height: gap, decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.8))))),
    ],
  );
}

Widget _sticky(BuildContext context, String value, String label, int i) {
  const colors = [Color(0xFFFFE98A), Color(0xFFBFE8D6), Color(0xFFFFCFD8), Color(0xFFCFDCFF), Color(0xFFFFD9B0)];
  return SizedBox(
    width: 96,
    child: StickyNote(
      color: colors[i % colors.length],
      angle: const [-0.03, 0.025, -0.015, 0.03, -0.02][i % 5],
      edge: StickyNote.edgeFor(i),
      curl: i.isEven,
      padding: const EdgeInsets.fromLTRB(6, 10, 6, 8),
      child: Column(children: [
        FittedBox(
          child: InkText(value, style: context.text.headlineSmall?.copyWith(color: const Color(0xFF2B2B2B), fontWeight: FontWeight.w800)),
        ),
        Text(label, maxLines: 2, textAlign: TextAlign.center, style: context.text.labelSmall?.copyWith(color: const Color(0xFF4A4A4A), height: 1.1)),
      ]),
    ),
  );
}

Color _rowColor(String key) => switch (key) {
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

// ---------------------------------------------------------------------------
// DAY

class DayPrintPage extends StatelessWidget {
  final PrintData data;
  const DayPrintPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = data;
    final day = DateUtils.dateOnly(d.anchor);
    final e = d.blank ? null : HistoryRepo.onDay(d.history, day);
    final score = e == null ? null : DayScore.of(e, d.role, habits: d.habits);
    final dk = dayKey(day);
    final moods = d.blank ? const <String, String>{} : d.heart.moodsOn(dk);
    final renewed = d.blank ? const <String>{} : d.heart.renewedOn(dk);
    bool? v(bool? x) => d.blank ? null : x;
    final title = DateFormat(d.lang == 'ar' ? 'EEEE، d MMMM' : 'EEEE, d MMMM', d.lang).format(day);
    var n = 0;

    Widget half(Widget w) => SizedBox(width: ((printPageSize.width - 56 - 26) * (d.room == null ? 1 : _roomier) - 12) / 2, child: w);

    final prayers = _Note(
      index: n++,
      title: d.t('prayerZone'),
      color: p.pen,
      painter: prayerPainter(d.figure),
      progress: e == null ? null : (score?.fardDone ?? 0) / 5,
      child: Row(
        children: [
          for (final k in fardPrayers)
            Expanded(
              child: Column(
                children: [
                  Text(d.t(k), style: context.text.titleSmall?.copyWith(color: p.ink)),
                  const SizedBox(height: 2),
                  SketchCheckbox(
                    checked: v(e?.prayerStatus[k]?.fard) == true,
                    color: p.pen,
                    boxColor: p.muted.withValues(alpha: 0.8),
                    size: 24,
                    seed: k.length,
                  ),
                  const SizedBox(height: 3),
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (final (i, x) in [e?.prayerStatus[k]?.sunnahBefore, e?.prayerStatus[k]?.onTime, e?.prayerStatus[k]?.sunnahAfter].indexed)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1.5),
                        child: SketchCheckbox(
                            checked: v(x) == true, color: p.pen.withValues(alpha: 0.7), boxColor: p.muted.withValues(alpha: 0.8), size: 12, seed: i + k.length),
                      ),
                  ]),
                ],
              ),
            ),
        ],
      ),
    );

    final legend = Text('▫ ${d.t('sunnahBefore')} · ${d.t('onTime')} · ${d.t('sunnahAfter')}', style: context.text.labelSmall?.copyWith(color: p.muted));

    final notes = <Widget>[
      half(_Note(
        index: n++,
        title: d.t('quranZone'),
        color: CategoryColors.quran,
        painter: mushafPainter,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _check(context, v(e?.quranRead), d.t('quranWord'), CategoryColors.quran, seed: 1),
          const SizedBox(height: 3),
          Wrap(spacing: 8, runSpacing: 3, children: [
            _field(context, d.t('pages'), e == null ? null : '${e.quranPages}', width: 34),
            _field(context, d.t('juz'), e == null || e.quranJuz == 0 ? null : '${e.quranJuz}', width: 30),
          ]),
          const SizedBox(height: 3),
          Row(children: [
            Expanded(child: _check(context, v(e?.azkar['morning']), '🌅 ${d.t('morningAzkar')}', CategoryColors.morning, seed: 2)),
          ]),
          _check(context, v(e?.azkar['evening']), '🌙 ${d.t('eveningAzkar')}', CategoryColors.evening, seed: 3),
        ]),
      )),
      if (d.kid)
        half(_Note(
          index: n++,
          title: d.t('childTasks'),
          color: CategoryColors.gold,
          painter: targetPainter,
          child: Wrap(spacing: 8, runSpacing: 4, children: [
            for (final k in kidActivityKeys) _check(context, v(e?.roleSpecificTasks[k]), d.t(k), CategoryColors.gold, seed: k.length),
          ]),
        ))
      else if (d.on('tasks'))
        half(_Note(
          index: n++,
          title: d.t('taskZone'),
          color: CategoryColors.tasks,
          painter: targetPainter,
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              SketchCheckbox(
                checked: !d.blank && (e?.mainTaskCompleted ?? false),
                color: CategoryColors.tasks,
                boxColor: p.muted.withValues(alpha: 0.8),
                size: 20,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
                  child: InkText(e?.mainTask.trim().isNotEmpty == true ? '★ ${e!.mainTask}' : ' ',
                      maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: p.ink)),
                ),
              ),
            ]),
            for (final t
                in (e == null ? List.generate(2, (_) => const MapEntry(' ', false)) : e.roleSpecificTasks.entries.where((x) => isCustomTodoKey(x.key)).take(3))
                    .toList())
              Padding(
                padding: const EdgeInsetsDirectional.only(start: 12, top: 3),
                child: Row(children: [
                  SketchCheckbox(checked: t.value, color: CategoryColors.tasks, boxColor: p.muted.withValues(alpha: 0.8), size: 14),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.6)))),
                      child: Text(t.key, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: p.ink)),
                    ),
                  ),
                ]),
              ),
          ]),
        )),
      if (d.on('water') || d.kid)
        half(_Note(
          index: n++,
          title: d.t('waterTracker'),
          color: CategoryColors.water,
          painter: glassPainter,
          child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            for (var i = 0; i < 8; i++)
              Doodle(e != null && i < e.waterIntake ? Icons.water_drop : Icons.water_drop_outlined, color: CategoryColors.water, size: 20),
          ]),
        )),
      if (d.on('fitness'))
        half(_Note(
          index: n++,
          title: d.t('fitnessZone'),
          color: CategoryColors.fitness,
          painter: fitnessPainter(d.figure),
          child: Wrap(spacing: 10, runSpacing: 3, children: [
            _field(context, d.t('minutes'), e == null ? null : '${e.fitnessDuration}', width: 34),
            _field(context, d.t('activityLabel'), e?.fitnessActivity, width: 70),
          ]),
        )),
      if (d.on('parents'))
        half(_Note(
          index: n++,
          title: d.t('parentsCorner'),
          color: CategoryColors.family,
          painter: parentsPainter,
          child: Row(children: [
            SketchCheckbox(checked: v(e?.silatRahim) == true, color: CategoryColors.family, boxColor: p.muted.withValues(alpha: 0.8), size: 18),
            const SizedBox(width: 6),
            Flexible(child: _field(context, d.t('withWhom'), e?.familyTiesName, width: 80)),
          ]),
        )),
      if (d.on('knowledge'))
        half(_Note(
          index: n++,
          title: d.t('knowledgeZone'),
          color: CategoryColors.knowledge,
          painter: growingBookPainter,
          child: Row(children: [
            SketchCheckbox(checked: v(e?.knowledgeCompleted) == true, color: CategoryColors.knowledge, boxColor: p.muted.withValues(alpha: 0.8), size: 18),
            const SizedBox(width: 6),
            Expanded(
              child: Container(
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border))),
                child: Text(e?.knowledgeTask ?? ' ', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium),
              ),
            ),
          ]),
        )),
      half(_Note(
        index: n++,
        title: d.t('moodTracker'),
        color: const Color(0xFFEC4899),
        emoji: '🙂',
        child: Row(children: [
          for (final s in moodSlots)
            Expanded(
              child: Column(children: [
                Text('${s.emoji} ${d.t(s.labelKey)}', maxLines: 1, style: context.text.labelSmall?.copyWith(color: p.muted)),
                const SizedBox(height: 2),
                SketchRing(
                  progress: moods[s.id] == null ? 0 : 1,
                  size: 32,
                  stroke: 1.6,
                  color: const Color(0xFFEC4899),
                  track: p.border.withValues(alpha: 0.6),
                  seed: s.fromHour,
                  child: Text(moods[s.id] ?? '', style: const TextStyle(fontSize: 18)),
                ),
              ]),
            ),
        ]),
      )),
      if (!d.kid)
        half(_Note(
          index: n++,
          title: d.t('niyyahTitle'),
          color: const Color(0xFF0E7A62),
          emoji: '🤍',
          child: Wrap(spacing: 6, runSpacing: 3, children: [
            for (final it in builtInNiyyat)
              Row(mainAxisSize: MainAxisSize.min, children: [
                Doodle(renewed.contains(it.key) ? Icons.favorite : Icons.favorite_border, size: 13, color: const Color(0xFF0E7A62)),
                const SizedBox(width: 2),
                Text(it.name(d.lang), style: context.text.labelMedium?.copyWith(color: p.ink)),
              ]),
          ]),
        )),
    ];

    final reflection = e?.reflection.trim() ?? '';
    return _Sheet(
      data: d,
      title: title,
      subtitle: _hijri(day, d.lang),
      score: score?.progress,
      days: [if (e != null) e],
      lead: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [prayers, legend]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(spacing: 12, runSpacing: 10, children: notes),
          const SizedBox(height: 10),
          Row(children: [
            const InkText('🖋️', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Highlight(color: p.highlighter, child: Text(d.t('reflection'), style: context.text.titleLarge?.copyWith(color: p.ink))),
          ]),
          if (reflection.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(reflection, maxLines: 3, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.5)),
            ),
          _lines(context, d.room == null ? 7 : 4),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// WEEK

class WeekPrintPage extends StatelessWidget {
  final PrintData data;
  const WeekPrintPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = data;
    final days = daysOf(Period.week, d.anchor);
    final sum = PeriodSummary.of(days, d.blank ? const [] : d.history, d.role, habits: d.habits);
    final rows = habitRows(d.role, habits: d.habits);
    final today = DateUtils.dateOnly(DateTime.now());
    final f = DateFormat('d MMM', d.lang);
    final title = westernDigits('${d.t('viewWeek')}: ${days.first.day} – ${f.format(days.last)}');

    Widget cell(HabitRow r, DateTime day, int i) {
      final e = sum.entries[day];
      final v = e == null ? 0.0 : r.value(e);
      final c = _rowColor(r.key);
      if (!d.blank && day.isAfter(today)) return Text('·', style: TextStyle(color: p.muted));
      if (v >= 1) return SketchCheckbox(checked: true, color: c, boxColor: p.muted.withValues(alpha: 0.8), size: 20, seed: i);
      if (v > 0) return SketchRing(progress: v, size: 20, stroke: 2, color: c, track: p.border.withValues(alpha: 0.5), seed: i);
      return SketchCheckbox(checked: false, color: p.muted, boxColor: p.muted.withValues(alpha: 0.8), size: 18, seed: i);
    }

    return _Sheet(
      data: d,
      title: title,
      subtitle: '${_hijri(days.first, d.lang)} – ${_hijri(days.last, d.lang)}',
      score: d.blank ? null : sum.avgPercent / 100,
      paper: PaperKind.dots,
      days: sum.entries.values.whereType<DailyEntry>().toList(),
      lead: Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        _sticky(context, d.blank ? ' ' : '${sum.fardDone}/${sum.fardPossible}', d.t('fardThisWeek'), 0),
        if (d.kid)
          _sticky(context, d.blank ? ' ' : '⭐ ${sum.stars}', d.t('stars'), 1)
        else
          _sticky(context, d.blank ? ' ' : '${sum.quranPages}', d.t('totalPages'), 1),
        if (!d.kid) _sticky(context, d.blank ? ' ' : '${sum.fitnessMinutes}', d.t('fitnessMinutes'), 2),
        if (!d.kid) _sticky(context, d.blank ? ' ' : '${sum.tasksDone}/${sum.tasksSet}', d.t('tasksDone'), 3),
      ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Note(
            index: 1,
            title: d.t('habitGrid'),
            color: p.pen,
            emoji: '🗓️',
            child: Column(children: [
              Row(children: [
                const SizedBox(width: 92),
                for (final day in days)
                  Expanded(
                    child: Column(children: [
                      Text(shortWeekday(day, d.lang, DateFormat('E', d.lang).format), style: context.text.labelSmall?.copyWith(color: p.muted)),
                      SketchRing(
                        progress: sum.progressOn(day),
                        size: 28,
                        stroke: 1.8,
                        color: p.pen,
                        track: p.border.withValues(alpha: 0.5),
                        seed: day.day,
                        child: Text('${day.day}', style: context.text.labelLarge?.copyWith(color: p.ink)),
                      ),
                    ]),
                  ),
              ]),
              const SizedBox(height: 4),
              for (var r = 0; r < rows.length; r++)
                Container(
                  height: 30,
                  decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border.withValues(alpha: 0.5)))),
                  child: Row(children: [
                    SizedBox(
                      width: 92,
                      child: Text('${rows[r].emoji} ${d.t(rows[r].key)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: context.text.labelLarge?.copyWith(color: _rowColor(rows[r].key), fontWeight: FontWeight.w700)),
                    ),
                    for (var i = 0; i < days.length; i++) Expanded(child: Center(child: cell(rows[r], days[i], r * 7 + i))),
                  ]),
                ),
              Container(
                height: 30,
                decoration: BoxDecoration(border: Border(top: BorderSide(color: p.border.withValues(alpha: 0.5)))),
                child: Row(children: [
                  SizedBox(
                    width: 92,
                    child:
                        InkText('🙂 ${d.t('moodRow')}', style: context.text.labelLarge?.copyWith(color: const Color(0xFFEC4899), fontWeight: FontWeight.w700)),
                  ),
                  for (final day in days)
                    Expanded(
                      child: Center(
                        child: Text(d.blank ? '' : (d.heart.lastMood(dayKey(day)) ?? ''), style: const TextStyle(fontSize: 17)),
                      ),
                    ),
                ]),
              ),
            ]),
          ),
          if (!d.kid) ...[
            const SizedBox(height: 12),
            _Note(
              index: 2,
              title: d.t('weekTasks'),
              color: CategoryColors.tasks,
              painter: targetPainter,
              child: Column(children: [
                for (final day in days)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Row(children: [
                      SizedBox(
                        width: 70,
                        child: Text(westernDigits(DateFormat('E d', d.lang).format(day)), style: context.text.labelMedium?.copyWith(color: p.muted)),
                      ),
                      () {
                        final e = sum.entries[day];
                        final hasTask = e != null && e.mainTask.trim().isNotEmpty;
                        return SketchCheckbox(
                          checked: hasTask,
                          cross: hasTask && !e.mainTaskCompleted,
                          color: hasTask && e.mainTaskCompleted ? CategoryColors.tasks : (hasTask ? p.margin : p.muted),
                          boxColor: p.muted.withValues(alpha: 0.8),
                          size: 16,
                          seed: day.day,
                        );
                      }(),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.border.withValues(alpha: 0.7)))),
                          child: Text(sum.entries[day]?.mainTask ?? ' ',
                              maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: p.ink)),
                        ),
                      ),
                    ]),
                  ),
              ]),
            ),
          ],
          const SizedBox(height: 10),
          Row(children: [
            const InkText('✍️', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Highlight(color: p.highlighter, child: Text(d.t('weekReview'), style: context.text.titleLarge?.copyWith(color: p.ink))),
          ]),
          for (final r in sum.reflections.take(2))
            Text('${westernDigits(DateFormat('E d', d.lang).format(r.key))} — ${r.value}',
                maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: p.ink)),
          _lines(context, 4),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// MONTH (calendar + stats) and its habit tracker

class MonthPrintPage extends StatelessWidget {
  final PrintData data;
  const MonthPrintPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = data;
    final days = daysOf(Period.month, d.anchor);
    final sum = PeriodSummary.of(days, d.blank ? const [] : d.history, d.role, habits: d.habits);
    final rows = habitRows(d.role, habits: d.habits);
    final today = DateUtils.dateOnly(DateTime.now());
    final best = sum.bestDay;
    final headers = daysOf(Period.week, days.first);
    final lead = (days.first.weekday - DateTime.saturday) % 7;
    final cells = <DateTime?>[...List.filled(lead, null), ...days];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }

    Widget dayCell(DateTime day) {
      final prog = sum.progressOn(day);
      final has = sum.entries.containsKey(day);
      return Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
        Container(
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: has ? Color.lerp(p.card, p.pen, 0.06 + prog * 0.3) : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Center(
            child: SketchRing(
              progress: d.blank ? 0 : prog,
              size: 36,
              stroke: 2,
              color: p.pen,
              track: p.border.withValues(alpha: 0.6),
              seed: day.day + 3,
              child: Text('${day.day}',
                  style: context.text.titleSmall?.copyWith(color: (!d.blank && day.isAfter(today)) ? p.muted : p.ink, fontWeight: FontWeight.w700)),
            ),
          ),
        ),
        if (!d.blank && best != null && DateUtils.isSameDay(best, day))
          const PositionedDirectional(top: -2, end: 0, child: InkText('⭐', style: TextStyle(fontSize: 13))),
      ]);
    }

    return _Sheet(
      data: d,
      title: westernDigits('${d.t('viewMonth')}: ${DateFormat('MMMM y', d.lang).format(days.first)}'),
      subtitle: '${_hijri(days.first, d.lang)} – ${_hijri(days.last, d.lang)}',
      score: d.blank ? null : sum.avgPercent / 100,
      paper: PaperKind.grid,
      days: sum.entries.values.whereType<DailyEntry>().toList(),
      lead: Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        _sticky(context, d.blank ? ' ' : '${sum.goodDays}', d.t('goodDays'), 0),
        _sticky(context, d.blank ? ' ' : '${sum.fardDone}/${sum.fardPossible}', d.t('fardThisWeek'), 1),
        _sticky(context, d.blank ? ' ' : '🔥 ${sum.fullPrayerStreak}', d.t('prayerStreakMonth'), 2),
        if (d.kid)
          _sticky(context, d.blank ? ' ' : '⭐ ${sum.stars}', d.t('stars'), 3)
        else
          _sticky(context, d.blank ? ' ' : '${sum.quranPages}', d.t('totalPages'), 3),
        if (!d.kid) _sticky(context, d.blank ? ' ' : '${sum.fitnessMinutes}', d.t('fitnessMinutes'), 4),
      ]),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Note(
            index: 0,
            title: DateFormat('MMMM', d.lang).format(days.first),
            color: p.pen,
            emoji: '📅',
            child: Column(children: [
              Row(children: [
                for (final h in headers)
                  Expanded(
                    child: Text(DateFormat('E', d.lang).format(h),
                        textAlign: TextAlign.center, maxLines: 1, style: context.text.labelMedium?.copyWith(color: p.muted)),
                  ),
              ]),
              for (var r = 0; r < cells.length ~/ 7; r++)
                SizedBox(
                  height: 46,
                  child: Row(children: [
                    for (var c = 0; c < 7; c++) Expanded(child: cells[r * 7 + c] == null ? const SizedBox() : dayCell(cells[r * 7 + c]!)),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 12),
          const SizedBox(height: 12),
          _Note(
            index: 1,
            title: d.t('habitRates'),
            color: p.pen,
            emoji: '📊',
            child: Column(children: [
              for (final r in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(children: [
                    SizedBox(
                      width: 104,
                      child: Text('${r.emoji} ${d.t(r.key)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelLarge),
                    ),
                    Expanded(
                      child: LayoutBuilder(builder: (c, box) {
                        final rate = d.blank ? 0.0 : sum.rowRate(r).clamp(0.0, 1.0);
                        return Stack(children: [
                          Container(height: 12, decoration: BoxDecoration(color: p.border.withValues(alpha: 0.3), borderRadius: BorderRadius.circular(6))),
                          Container(
                            width: box.maxWidth * rate,
                            height: 12,
                            decoration: BoxDecoration(color: _rowColor(r.key).withValues(alpha: 0.75), borderRadius: BorderRadius.circular(6)),
                          ),
                        ]);
                      }),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text(d.blank ? '' : '${(sum.rowRate(r) * 100).round()}%',
                          textAlign: TextAlign.end, style: context.text.labelLarge?.copyWith(color: _rowColor(r.key), fontWeight: FontWeight.w800)),
                    ),
                  ]),
                ),
            ]),
          ),
          const SizedBox(height: 10),
          Row(children: [
            const InkText('✍️', style: TextStyle(fontSize: 18)),
            const SizedBox(width: 6),
            Highlight(color: p.highlighter, child: Text(d.t('monthReview'), style: context.text.titleLarge?.copyWith(color: p.ink))),
          ]),
          _lines(context, 4),
        ],
      ),
    );
  }
}

/// Bullet-journal habit tracker: a sketched dot for every habit on every day.
class MonthTrackerPrintPage extends StatelessWidget {
  final PrintData data;
  const MonthTrackerPrintPage({super.key, required this.data});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = data;
    final days = daysOf(Period.month, d.anchor);
    final sum = PeriodSummary.of(days, d.blank ? const [] : d.history, d.role, habits: d.habits);
    final rows = habitRows(d.role, habits: d.habits);
    final today = DateUtils.dateOnly(DateTime.now());
    const labelW = 60.0;

    return _Sheet(
      data: d,
      title: d.t('habitTracker'),
      subtitle: westernDigits(DateFormat('MMMM y', d.lang).format(days.first)),
      paper: PaperKind.dots,
      fill: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // days run down the page; habits across — fits a whole month
          Row(children: [
            const SizedBox(width: labelW),
            for (final r in rows)
              Expanded(
                child: Column(children: [
                  EmojiGlyph(r.emoji, size: (15) * 1.1),
                  Text(d.t(r.key),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.center,
                      style: context.text.labelSmall?.copyWith(color: _rowColor(r.key), fontWeight: FontWeight.w800)),
                ]),
              ),
            SizedBox(width: 36, child: InkText('🙂', textAlign: TextAlign.center, style: context.text.labelLarge)),
          ]),
          const SizedBox(height: 2),
          Expanded(
            child: LayoutBuilder(builder: (c, box) {
              final h = box.maxHeight / days.length;
              return Column(children: [
                for (final day in days)
                  Container(
                    height: h,
                    decoration: BoxDecoration(
                      border: Border(top: BorderSide(color: p.border.withValues(alpha: day.weekday == DateTime.saturday ? 0.9 : 0.3))),
                    ),
                    child: Row(children: [
                      SizedBox(
                        width: labelW,
                        child: Text('${day.day} ${shortWeekday(day, d.lang, DateFormat('E', d.lang).format)}',
                            style: context.text.labelMedium?.copyWith(color: day.weekday == DateTime.friday ? p.margin : p.muted, fontWeight: FontWeight.w700)),
                      ),
                      for (final r in rows)
                        Expanded(
                          child: Center(child: () {
                            final e = sum.entries[day];
                            final v = e == null ? 0.0 : r.value(e);
                            final size = (h - 6).clamp(8.0, 16.0);
                            if (!d.blank && day.isAfter(today)) return Text('·', style: TextStyle(color: p.muted));
                            if (v >= 1) {
                              return Container(
                                  width: size, height: size, decoration: BoxDecoration(color: _rowColor(r.key).withValues(alpha: 0.8), shape: BoxShape.circle));
                            }
                            return SketchRing(
                                progress: v, size: size, stroke: 1.4, color: _rowColor(r.key), track: p.border.withValues(alpha: 0.8), seed: day.day);
                          }()),
                        ),
                      SizedBox(
                        width: 36,
                        child: Text(d.blank ? '' : (d.heart.lastMood(dayKey(day)) ?? ''),
                            textAlign: TextAlign.center, style: TextStyle(fontSize: (h - 6).clamp(8.0, 15.0))),
                      ),
                    ]),
                  ),
              ]);
            }),
          ),
        ],
      ),
    );
  }
}
