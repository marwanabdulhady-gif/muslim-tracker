import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../data/docs/heart.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/coach_look.dart';
import '../logic/period_summary.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../theme/app_themes.dart';
import '../widgets/print/print_pages.dart';
import 'offscreen.dart';

/// What to put on paper.
class PrintRequest {
  final Period period;
  final DateTime anchor;
  final bool blank; // empty template to fill by hand
  final PdfPageFormat format;
  const PrintRequest({required this.period, required this.anchor, this.blank = false, this.format = PdfPageFormat.a4});
}

/// Everything the printed pages need, without providers.
class PrintContext {
  final String lang;
  final AppLocalizations l10n;
  final UserRole role;
  final Set<String>? habits;
  final List<DailyEntry> history;
  final HeartDoc heart;

  /// The room to draw on the pages, as it looks now; without it, none.
  final Ambience? room;
  final CoachLook coach;
  const PrintContext({
    required this.lang,
    required this.l10n,
    required this.role,
    required this.history,
    this.habits,
    this.heart = const HeartDoc(),
    this.room,
    this.coach = const CoachLook(),
  });
}

/// Wraps a printed page in the app's light journal theme.
Widget themedPrintPage(Widget page, PrintContext ctx) {
  return Theme(
    data: AppThemes.getTheme(ctx.role, lang: ctx.lang),
    child: Directionality(
      textDirection: ctx.lang == 'ar' ? TextDirection.rtl : TextDirection.ltr,
      child: Material(type: MaterialType.transparency, child: page),
    ),
  );
}

/// Draws each journal page exactly as the app shows it (paper, handwriting,
/// sketches, tape, illustrations) and places the pictures in a PDF.
Future<Uint8List> buildJournalPdf(PrintRequest req, PrintContext ctx, {double pixelRatio = 3.4}) async {
  final data = PrintData(
    l10n: ctx.l10n,
    lang: ctx.lang,
    role: ctx.role,
    habits: ctx.role == UserRole.child ? null : ctx.habits,
    history: ctx.history,
    heart: ctx.heart,
    anchor: req.anchor,
    blank: req.blank,
    room: ctx.room,
    coach: ctx.coach,
  );
  final doc = pw.Document(title: ctx.l10n.get('appTitle'), author: ctx.l10n.get('appTitle'));
  for (final page in printPages(req.period, data)) {
    final png = await renderWidgetToPng(themedPrintPage(page, ctx), size: printPageSize, pixelRatio: pixelRatio);
    final image = pw.MemoryImage(png);
    doc.addPage(pw.Page(
      pageFormat: req.format.copyWith(marginTop: 0, marginBottom: 0, marginLeft: 0, marginRight: 0),
      build: (_) => pw.FullPage(ignoreMargins: true, child: pw.Image(image, fit: pw.BoxFit.contain)),
    ));
  }
  return doc.save();
}
