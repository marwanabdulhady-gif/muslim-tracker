import 'dart:typed_data';

import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter/services.dart' show rootBundle;
import 'package:hijri/hijri_calendar.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../logic/day_score.dart';
import '../logic/period_summary.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';

/// What to put on paper.
class PrintRequest {
  final Period period;
  final DateTime anchor;
  final bool blank; // empty template to fill by hand
  final PdfPageFormat format;
  const PrintRequest({required this.period, required this.anchor, this.blank = false, this.format = PdfPageFormat.a4});
}

/// Everything the PDF needs, without touching Flutter widgets.
class PrintContext {
  final String lang;
  final String Function(String key) t;
  final UserRole role;
  final Set<String>? habits;
  final List<DailyEntry> history;
  const PrintContext({required this.lang, required this.t, required this.role, required this.history, this.habits});
}

class _Fonts {
  final pw.Font base, bold, hand;
  _Fonts(this.base, this.bold, this.hand);
}

_Fonts? _cache;

Future<_Fonts> _loadFonts() async {
  if (_cache != null) return _cache!;
  Future<pw.Font> f(String n) async => pw.Font.ttf(await rootBundle.load('assets/fonts/$n'));
  return _cache = _Fonts(await f('Amiri-Regular.ttf'), await f('Amiri-Bold.ttf'), await f('pdf-hand-latin.ttf'));
}

// journal colours on paper
const _ink = PdfColor.fromInt(0xFF2B2B2B);
const _muted = PdfColor.fromInt(0xFF8A8478);
const _rule = PdfColor.fromInt(0xFFD9D3C7);
const _pen = PdfColor.fromInt(0xFF0E7A62);
const _margin = PdfColor.fromInt(0xFFD9534F);
const _paper = PdfColor.fromInt(0xFFFFFDF7);

PdfColor _rowColor(String key) => switch (key) {
      'prayers' => const PdfColor.fromInt(0xFF0E7A62),
      'quran' => const PdfColor.fromInt(0xFF0F766E),
      'azkarShort' => const PdfColor.fromInt(0xFFE59A12),
      'row_task' => const PdfColor.fromInt(0xFF0D9488),
      'household' => const PdfColor.fromInt(0xFFE0558A),
      'silatRahim' => const PdfColor.fromInt(0xFF7C3AED),
      'row_knowledge' => const PdfColor.fromInt(0xFF2563EB),
      'fitness' => const PdfColor.fromInt(0xFF16A34A),
      'water' => const PdfColor.fromInt(0xFF0EA5E9),
      'row_activities' => const PdfColor.fromInt(0xFFC9A227),
      _ => _pen,
    };

/// Pen colour mixed into the paper (PDF fills ignore alpha).
PdfColor _tint(double k) => PdfColor(
      _paper.red + (_pen.red - _paper.red) * k,
      _paper.green + (_pen.green - _paper.green) * k,
      _paper.blue + (_pen.blue - _paper.blue) * k,
    );

/// Builds the printable journal pages as a PDF.
Future<Uint8List> buildJournalPdf(PrintRequest req, PrintContext ctx) async {
  final fonts = await _loadFonts();
  final ar = ctx.lang == 'ar';
  final theme = pw.ThemeData.withFont(
    base: ar ? fonts.base : fonts.hand,
    bold: ar ? fonts.bold : fonts.hand,
    fontFallback: ar ? [fonts.hand] : [fonts.base],
  );
  final doc = pw.Document(theme: theme, title: ctx.t('appTitle'), author: ctx.t('appTitle'));
  final b = _Builder(req, ctx, fonts);

  final pageTheme = pw.PageTheme(
    pageFormat: req.format,
    margin: const pw.EdgeInsets.fromLTRB(32, 30, 32, 26),
    textDirection: ar ? pw.TextDirection.rtl : pw.TextDirection.ltr,
    buildBackground: (c) => pw.FullPage(ignoreMargins: true, child: pw.Container(color: _paper)),
  );

  switch (req.period) {
    case Period.day:
      doc.addPage(pw.MultiPage(pageTheme: pageTheme, footer: b.footer, build: (c) => b.dayPage(DateUtils.dateOnly(req.anchor))));
    case Period.week:
      doc.addPage(pw.MultiPage(pageTheme: pageTheme, footer: b.footer, build: (c) => b.weekPage()));
    case Period.month:
      doc.addPage(pw.MultiPage(pageTheme: pageTheme, footer: b.footer, build: (c) => b.monthPage()));
  }
  return doc.save();
}

class _Builder {
  final PrintRequest req;
  final PrintContext ctx;
  final _Fonts fonts;
  _Builder(this.req, this.ctx, this.fonts);

  String t(String k) => ctx.t(k);
  bool get blank => req.blank;
  bool get kid => ctx.role == UserRole.child;

  String hijri(DateTime d) {
    HijriCalendar.setLocal(ctx.lang == 'ar' ? 'ar' : 'en');
    final h = HijriCalendar.fromDate(d);
    return '${h.hDay} ${h.longMonthName} ${h.hYear}';
  }

  pw.Widget footer(pw.Context c) => pw.Container(
        alignment: pw.Alignment.center,
        margin: const pw.EdgeInsets.only(top: 8),
        child: pw.Text('${t('appTitle')}  ·  ${c.pageNumber}/${c.pagesCount}', style: const pw.TextStyle(fontSize: 9, color: _muted)),
      );

  /// Text the user typed: shaped right-to-left when it is Arabic, whatever
  /// the page language.
  pw.Widget userText(String text, pw.TextStyle style, {int? maxLines}) {
    final rtl = RegExp(r'[\u0600-\u06FF]').hasMatch(text);
    return pw.Text(text,
        style: rtl ? style.copyWith(font: fonts.base, fontBold: fonts.bold) : style,
        maxLines: maxLines,
        textDirection: rtl ? pw.TextDirection.rtl : pw.TextDirection.ltr,
        textAlign: ctx.lang == 'ar' ? pw.TextAlign.right : pw.TextAlign.left);
  }

  // ---- small drawing helpers ----------------------------------------------

  /// A tick box: filled circle when done, ring when not, partial arc between.
  pw.Widget mark(double v, PdfColor color, {double size = 11, bool future = false}) {
    return pw.SizedBox(
      width: size,
      height: size,
      child: pw.CustomPaint(
        size: PdfPoint(size, size),
        painter: (canvas, s) {
          final r = s.x / 2 - 0.6;
          final cx = s.x / 2, cy = s.y / 2;
          if (future) {
            canvas
              ..setFillColor(_rule)
              ..drawEllipse(cx, cy, 1.2, 1.2)
              ..fillPath();
            return;
          }
          canvas
            ..setLineWidth(0.8)
            ..setStrokeColor(v > 0 ? color : _rule)
            ..drawEllipse(cx, cy, r, r)
            ..strokePath();
          if (v >= 1) {
            canvas
              ..setFillColor(color)
              ..drawEllipse(cx, cy, r - 1.4, r - 1.4)
              ..fillPath();
          } else if (v > 0) {
            // fill the lower part like a glass filling up
            canvas
              ..saveContext()
              ..drawEllipse(cx, cy, r - 1.4, r - 1.4)
              ..clipPath()
              ..setFillColor(color)
              ..drawRect(0, 0, s.x, s.y * v)
              ..fillPath()
              ..restoreContext();
          }
        },
      ),
    );
  }

  /// A hand-fill box: ✓ drawn as a tick, ✕ as a cross, or empty.
  pw.Widget box({bool? done, double size = 12, PdfColor color = _pen}) {
    return pw.SizedBox(
      width: size,
      height: size,
      child: pw.CustomPaint(
        size: PdfPoint(size, size),
        painter: (canvas, s) {
          canvas
            ..setLineWidth(0.8)
            ..setStrokeColor(_muted)
            ..drawRRect(0.5, 0.5, s.x - 1, s.y - 1, 2, 2)
            ..strokePath();
          if (done == true) {
            canvas
              ..setLineWidth(1.6)
              ..setStrokeColor(color)
              ..moveTo(s.x * 0.2, s.y * 0.5)
              ..lineTo(s.x * 0.42, s.y * 0.25)
              ..lineTo(s.x * 0.82, s.y * 0.8)
              ..strokePath();
          } else if (done == false) {
            canvas
              ..setLineWidth(1.4)
              ..setStrokeColor(_margin)
              ..moveTo(s.x * 0.25, s.y * 0.25)
              ..lineTo(s.x * 0.75, s.y * 0.75)
              ..moveTo(s.x * 0.75, s.y * 0.25)
              ..lineTo(s.x * 0.25, s.y * 0.75)
              ..strokePath();
          }
        },
      ),
    );
  }

  pw.Widget lines(int n, {double gap = 20}) => pw.Column(
        children: List.generate(
          n,
          (_) => pw.Container(height: gap, decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.7)))),
        ),
      );

  pw.Widget heading(String text, {PdfColor color = _pen}) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 9, bottom: 4),
        child: pw.Row(children: [
          pw.Container(width: 4, height: 15, color: color),
          pw.SizedBox(width: 6),
          pw.Text(text, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: _ink)),
        ]),
      );

  pw.Widget title(String main, String sub, {String? score}) => pw.Container(
        padding: const pw.EdgeInsets.only(bottom: 8),
        decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _margin, width: 1.2))),
        child: pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.end,
          children: [
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                pw.Text(t('appTitle'), style: const pw.TextStyle(fontSize: 10, color: _muted)),
                pw.Text(westernDigits(main), style: pw.TextStyle(fontSize: 22, fontWeight: pw.FontWeight.bold, color: _ink)),
                pw.Text(sub, style: const pw.TextStyle(fontSize: 11, color: _pen)),
              ]),
            ),
            if (score != null)
              pw.Container(
                width: 54,
                height: 54,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(shape: pw.BoxShape.circle, border: pw.Border.all(color: _pen, width: 2)),
                child: pw.Text(score, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: _pen)),
              ),
          ],
        ),
      );

  pw.Widget statsRow(List<(String, String)> items) => pw.Padding(
        padding: const pw.EdgeInsets.only(top: 10),
        child: pw.Row(
          children: [
            for (final it in items)
              pw.Expanded(
                child: pw.Container(
                  margin: const pw.EdgeInsets.symmetric(horizontal: 3),
                  padding: const pw.EdgeInsets.symmetric(vertical: 6),
                  decoration: pw.BoxDecoration(
                    color: const PdfColor.fromInt(0xFFFFF3B8),
                    borderRadius: pw.BorderRadius.circular(3),
                  ),
                  child: pw.Column(children: [
                    pw.Text(blank ? ' ' : it.$1, style: pw.TextStyle(fontSize: 15, fontWeight: pw.FontWeight.bold, color: _ink)),
                    pw.Text(it.$2, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 8.5, color: _muted)),
                  ]),
                ),
              ),
          ],
        ),
      );

  pw.Widget field(String label, String? value, {double width = 120}) => pw.Row(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Text('$label: ', style: const pw.TextStyle(fontSize: 11, color: _muted)),
          pw.Container(
            width: width,
            padding: const pw.EdgeInsets.only(bottom: 1),
            decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.7))),
            child: userText(blank ? ' ' : (value ?? ' '), const pw.TextStyle(fontSize: 12, color: _ink)),
          ),
        ],
      );

  // ---- DAY --------------------------------------------------------------------

  List<pw.Widget> dayPage(DateTime day) {
    final e = blank ? null : HistoryRepo.onDay(ctx.history, day);
    final score = e == null ? null : DayScore.of(e, ctx.role, habits: ctx.habits);
    final f = DateFormat(ctx.lang == 'ar' ? 'EEEE، d MMMM y' : 'EEEE, d MMMM y', ctx.lang);
    bool on(String h) => kid || ctx.habits == null || ctx.habits!.contains(h);
    bool? done(bool? v) => blank ? null : (v == true ? true : null);

    final cols = [t('sunnahBefore'), t('fard'), t('sunnahAfter'), t('onTime')];
    final prayerTable = pw.Table(
      border: const pw.TableBorder(horizontalInside: pw.BorderSide(color: _rule, width: 0.6)),
      columnWidths: {0: const pw.FlexColumnWidth(1.6), for (var i = 1; i <= 4; i++) i: const pw.FlexColumnWidth(1)},
      children: [
        pw.TableRow(children: [
          pw.SizedBox(),
          for (final c in cols)
            pw.Padding(
              padding: const pw.EdgeInsets.only(bottom: 3),
              child: pw.Text(c, textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9, color: _muted)),
            ),
        ]),
        for (final k in fardPrayers)
          pw.TableRow(verticalAlignment: pw.TableCellVerticalAlignment.middle, children: [
            pw.Padding(padding: const pw.EdgeInsets.symmetric(vertical: 4), child: pw.Text(t(k), style: const pw.TextStyle(fontSize: 12))),
            for (final v in [
              e?.prayerStatus[k]?.sunnahBefore,
              e?.prayerStatus[k]?.fard,
              e?.prayerStatus[k]?.sunnahAfter,
              e?.prayerStatus[k]?.onTime,
            ])
              pw.Center(child: box(done: done(v))),
          ]),
      ],
    );

    final todos = e == null ? <MapEntry<String, bool>>[] : e.roleSpecificTasks.entries.where((x) => isCustomTodoKey(x.key)).toList();

    return [
      title(f.format(day), '${hijri(day)}', score: score == null ? null : '${score.percent}%'),
      heading(t('prayers'), color: _rowColor('prayers')),
      prayerTable,
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            heading(t('quran'), color: _rowColor('quran')),
            pw.Row(children: [box(done: done(e?.quranRead)), pw.SizedBox(width: 6), pw.Text(t('quranWord'))]),
            pw.SizedBox(height: 6),
            field(t('pagesRead'), e == null ? null : '${e.quranPages}', width: 50),
            pw.SizedBox(height: 6),
            field(t('surahName'), e?.quranSurah, width: 90),
            pw.SizedBox(height: 6),
            field(t('juz'), e == null || e.quranJuz == 0 ? null : '${e.quranJuz}', width: 40),
          ]),
        ),
        pw.SizedBox(width: 16),
        pw.Expanded(
          child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
            heading(t('azkarShort'), color: _rowColor('azkarShort')),
            pw.Row(children: [box(done: done(e?.azkar['morning'])), pw.SizedBox(width: 6), pw.Text(t('morningAzkar'))]),
            pw.SizedBox(height: 5),
            pw.Row(children: [box(done: done(e?.azkar['evening'])), pw.SizedBox(width: 6), pw.Text(t('eveningAzkar'))]),
            if (!kid) ...[
              pw.SizedBox(height: 6),
              field(t('salawatShort'), e == null ? null : '${e.salawatCount}', width: 50),
            ],
          ]),
        ),
      ]),
      if (!kid && on('tasks')) ...[
        heading(t('mainTask'), color: _rowColor('row_task')),
        pw.Row(children: [
          box(done: blank || e == null || e.mainTask.trim().isEmpty ? null : e.mainTaskCompleted, color: _rowColor('row_task')),
          pw.SizedBox(width: 8),
          pw.Expanded(
            child: pw.Container(
              decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.7))),
              child: userText(e?.mainTask.trim().isNotEmpty == true ? e!.mainTask : ' ', const pw.TextStyle(fontSize: 13)),
            ),
          ),
        ]),
        pw.SizedBox(height: 4),
        for (final td in (blank ? List.generate(2, (_) => const MapEntry(' ', false)) : todos))
          pw.Padding(
            padding: const pw.EdgeInsets.only(top: 4),
            child: pw.Row(children: [
              pw.SizedBox(width: 14),
              box(done: blank ? null : (td.value ? true : null), size: 10),
              pw.SizedBox(width: 6),
              pw.Expanded(
                child: pw.Container(
                  decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.5))),
                  child: userText(td.key, const pw.TextStyle(fontSize: 11)),
                ),
              ),
            ]),
          ),
      ],
      pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
        if (on('water'))
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              heading(t('water'), color: _rowColor('water')),
              pw.Row(children: [
                for (var i = 0; i < 8; i++)
                  pw.Padding(
                    padding: const pw.EdgeInsets.only(right: 3, left: 3),
                    child: mark(!blank && e != null && i < e.waterIntake ? 1 : 0, _rowColor('water'), size: 14),
                  ),
              ]),
            ]),
          ),
        if (!kid && on('fitness'))
          pw.Expanded(
            child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              heading(t('fitness'), color: _rowColor('fitness')),
              field(t('minutes'), e == null ? null : '${e.fitnessDuration}', width: 40),
              pw.SizedBox(height: 4),
              field(t('activityLabel'), e?.fitnessActivity, width: 90),
            ]),
          ),
      ]),
      if (!kid)
        pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          if (on('parents'))
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                heading(t('silatRahim'), color: _rowColor('silatRahim')),
                pw.Row(children: [box(done: done(e?.silatRahim)), pw.SizedBox(width: 6), field(t('withWhom'), e?.familyTiesName, width: 90)]),
              ]),
            ),
          if (on('knowledge'))
            pw.Expanded(
              child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
                heading(t('row_knowledge'), color: _rowColor('row_knowledge')),
                pw.Row(children: [
                  box(done: done(e?.knowledgeCompleted)),
                  pw.SizedBox(width: 6),
                  pw.Expanded(
                    child: pw.Container(
                      decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.7))),
                      child: userText(blank ? ' ' : (e?.knowledgeTask ?? ' '), const pw.TextStyle(fontSize: 11)),
                    ),
                  ),
                ]),
              ]),
            ),
        ]),
      if (kid) ...[
        heading(t('mood')),
        field(t('mood'), e?.childMood, width: 80),
      ],
      heading(t('reflection'), color: _margin),
      if (!blank && (e?.reflection.trim().isNotEmpty ?? false))
        pw.Padding(
          padding: const pw.EdgeInsets.only(bottom: 4),
          child: userText(e!.reflection.trim(), const pw.TextStyle(fontSize: 12, lineSpacing: 4)),
        ),
      lines(blank ? 4 : 2, gap: 18),
    ];
  }

  // ---- WEEK -------------------------------------------------------------------

  List<pw.Widget> weekPage() {
    final days = daysOf(Period.week, req.anchor);
    final sum = PeriodSummary.of(days, blank ? const [] : ctx.history, ctx.role, habits: ctx.habits);
    final rows = habitRows(ctx.role, habits: ctx.habits);
    final today = DateUtils.dateOnly(DateTime.now());
    final dFmt = DateFormat('E', ctx.lang);
    final range = DateFormat('d MMM', ctx.lang);

    return [
      title('${t('viewWeek')}: ${range.format(days.first)} – ${range.format(days.last)} ${days.last.year}',
          '${hijri(days.first)} – ${hijri(days.last)}',
          score: blank ? null : '${sum.avgPercent}%'),
      statsRow([
        ('${sum.fardDone}/${sum.fardPossible}', t('fardThisWeek')),
        if (kid) ('${sum.stars}', t('stars')) else ('${sum.quranPages}', t('totalPages')),
        if (!kid) ('${sum.fitnessMinutes}', t('fitnessMinutes')),
        if (!kid) ('${sum.tasksDone}/${sum.tasksSet}', t('tasksDone')),
        ('${sum.hasanat}', t('hasanat')),
      ]),
      heading(t('habitGrid')),
      pw.Table(
        border: pw.TableBorder.all(color: _rule, width: 0.6),
        columnWidths: {0: const pw.FlexColumnWidth(2.2), for (var i = 1; i <= 7; i++) i: const pw.FlexColumnWidth(1)},
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF3EEE2)),
            children: [
              pw.SizedBox(),
              for (final d in days)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 3),
                  child: pw.Column(children: [
                    pw.Text(dFmt.format(d), style: const pw.TextStyle(fontSize: 8, color: _muted)),
                    pw.Text('${d.day}', style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
                  ]),
                ),
            ],
          ),
          for (final r in rows)
            pw.TableRow(verticalAlignment: pw.TableCellVerticalAlignment.middle, children: [
              pw.Padding(
                padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
                child: pw.Row(children: [
                  pw.Container(width: 6, height: 6, decoration: pw.BoxDecoration(color: _rowColor(r.key), shape: pw.BoxShape.circle)),
                  pw.SizedBox(width: 4),
                  pw.Text(t(r.key), style: const pw.TextStyle(fontSize: 11)),
                ]),
              ),
              for (final d in days)
                pw.Center(
                  child: r.key == 'prayers'
                      ? _prayerDots(blank ? null : sum.entries[d], future: !blank && d.isAfter(today))
                      : mark(
                          blank || sum.entries[d] == null ? 0 : r.value(sum.entries[d]!),
                          _rowColor(r.key),
                          size: 13,
                          future: !blank && d.isAfter(today),
                        ),
                ),
            ]),
          // daily score row
          pw.TableRow(children: [
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 5),
              child: pw.Text(t('dayScore'), style: pw.TextStyle(fontSize: 11, fontWeight: pw.FontWeight.bold)),
            ),
            for (final d in days)
              pw.Center(
                child: pw.Text(blank || sum.scores[d] == null ? '' : '${sum.scores[d]!.percent}%',
                    style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold, color: _pen)),
              ),
          ]),
        ],
      ),
      if (!kid) ...[
        heading(t('weekTasks'), color: _rowColor('row_task')),
        for (final d in days)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Row(children: [
              pw.SizedBox(width: 54, child: pw.Text('${dFmt.format(d)} ${d.day}', style: const pw.TextStyle(fontSize: 10, color: _muted))),
              box(
                done: blank || (sum.entries[d]?.mainTask.trim().isEmpty ?? true) ? null : sum.entries[d]!.mainTaskCompleted,
                size: 11,
                color: _rowColor('row_task'),
              ),
              pw.SizedBox(width: 6),
              pw.Expanded(
                child: pw.Container(
                  decoration: const pw.BoxDecoration(border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.6))),
                  child: userText(blank ? ' ' : (sum.entries[d]?.mainTask ?? ' '), const pw.TextStyle(fontSize: 11)),
                ),
              ),
            ]),
          ),
      ],
      heading(t('weekReview'), color: _margin),
      if (!blank)
        for (final r in sum.reflections)
          pw.Padding(
            padding: const pw.EdgeInsets.only(bottom: 3),
            child: pw.Row(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
              pw.Text('${DateFormat('E d', ctx.lang).format(r.key)} — ', style: const pw.TextStyle(fontSize: 10.5, color: _pen)),
              pw.Expanded(child: userText(r.value, const pw.TextStyle(fontSize: 10.5))),
            ]),
          ),
      lines(blank ? 4 : 2, gap: 18),
    ];
  }

  /// Five little dots — one per fard prayer.
  pw.Widget _prayerDots(DailyEntry? e, {bool future = false}) => pw.Wrap(
        spacing: 1.5,
        runSpacing: 1.5,
        alignment: pw.WrapAlignment.center,
        children: [
          for (final k in fardPrayers)
            mark(e?.prayerStatus[k]?.fard == true ? 1 : 0, _rowColor('prayers'), size: 6.5, future: future),
        ],
      );

  // ---- MONTH ------------------------------------------------------------------

  List<pw.Widget> monthPage() {
    final days = daysOf(Period.month, req.anchor);
    final sum = PeriodSummary.of(days, blank ? const [] : ctx.history, ctx.role, habits: ctx.habits);
    final rows = habitRows(ctx.role, habits: ctx.habits);
    final today = DateUtils.dateOnly(DateTime.now());
    final headers = daysOf(Period.week, days.first);
    final lead = (days.first.weekday - DateTime.saturday) % 7;
    final cells = <DateTime?>[...List.filled(lead, null), ...days];
    while (cells.length % 7 != 0) {
      cells.add(null);
    }
    final dFmt = DateFormat('E', ctx.lang);

    pw.Widget calCell(DateTime? d) {
      if (d == null) return pw.SizedBox(height: 40);
      final s = sum.scores[d];
      final v = blank ? 0.0 : (s?.progress ?? 0);
      return pw.Container(
        height: 40,
        padding: const pw.EdgeInsets.all(3),
        color: v > 0 ? _tint(0.1 + v * 0.4) : null,
        child: pw.Column(crossAxisAlignment: pw.CrossAxisAlignment.start, children: [
          pw.Text('${d.day}', style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
          pw.Spacer(),
          if (!blank && s != null)
            pw.Center(child: pw.Text('${s.percent}%', style: pw.TextStyle(fontSize: 9, color: _pen, fontWeight: pw.FontWeight.bold)))
          else if (!blank && !d.isAfter(today))
            pw.SizedBox()
          else
            pw.SizedBox(),
        ]),
      );
    }

    return [
      title('${t('viewMonth')}: ${DateFormat('MMMM y', ctx.lang).format(days.first)}',
          '${hijri(days.first)} – ${hijri(days.last)}',
          score: blank ? null : '${sum.avgPercent}%'),
      statsRow([
        ('${sum.goodDays}', t('goodDays')),
        ('${sum.fardDone}/${sum.fardPossible}', t('fardThisWeek')),
        ('${sum.fullPrayerStreak}', t('prayerStreakMonth')),
        if (kid) ('${sum.stars}', t('stars')) else ('${sum.quranPages}', t('totalPages')),
        if (!kid) ('${sum.fitnessMinutes}', t('fitnessMinutes')),
      ]),
      pw.SizedBox(height: 10),
      pw.Table(
        border: pw.TableBorder.all(color: _rule, width: 0.6),
        children: [
          pw.TableRow(
            decoration: const pw.BoxDecoration(color: PdfColor.fromInt(0xFFF3EEE2)),
            children: [
              for (final h in headers)
                pw.Padding(
                  padding: const pw.EdgeInsets.symmetric(vertical: 3),
                  child: pw.Text(dFmt.format(h), textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 9, color: _muted)),
                ),
            ],
          ),
          for (var r = 0; r < cells.length ~/ 7; r++)
            pw.TableRow(children: [for (var c = 0; c < 7; c++) calCell(cells[r * 7 + c])]),
        ],
      ),
      heading(t('habitTracker')),
      _monthTracker(days, rows, sum, today),
      heading(t('monthReview'), color: _margin),
      lines(blank ? 5 : 3),
    ];
  }

  /// Bullet-journal habit tracker: one row per habit, one column per day.
  pw.Widget _monthTracker(List<DateTime> days, List<HabitRow> rows, PeriodSummary sum, DateTime today) {
    return pw.Table(
      border: pw.TableBorder.all(color: _rule, width: 0.4),
      columnWidths: {0: const pw.FixedColumnWidth(62), for (var i = 1; i <= days.length; i++) i: const pw.FlexColumnWidth(1)},
      children: [
        pw.TableRow(children: [
          pw.SizedBox(),
          for (final d in days)
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 2),
              child: pw.Text('${d.day}', textAlign: pw.TextAlign.center, style: const pw.TextStyle(fontSize: 6.5, color: _muted)),
            ),
        ]),
        for (final r in rows)
          pw.TableRow(verticalAlignment: pw.TableCellVerticalAlignment.middle, children: [
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(horizontal: 3, vertical: 3),
              child: pw.Text(t(r.key), maxLines: 1, style: const pw.TextStyle(fontSize: 8.5)),
            ),
            for (final d in days)
              pw.Center(
                child: mark(
                  blank || sum.entries[d] == null ? 0 : r.value(sum.entries[d]!),
                  _rowColor(r.key),
                  size: 8,
                  future: !blank && d.isAfter(today),
                ),
              ),
          ]),
      ],
    );
  }
}
