import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/day_light.dart';
import '../../logic/day_score.dart';
import '../../logic/period_summary.dart';
import '../../logic/prayer_schedule.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart' show coachLookProvider;
import '../../providers/preferences_provider.dart';
import '../../services/journal_pdf.dart';
import '../../data/docs/heart.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import 'period_views.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';

/// Asks what to print (day / week / month, filled or blank) and opens a
/// preview with print and share buttons.
Future<void> showPrintSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _PrintSheet(),
  );
}

class _PrintSheet extends ConsumerStatefulWidget {
  const _PrintSheet();

  @override
  ConsumerState<_PrintSheet> createState() => _PrintSheetState();
}

class _PrintSheetState extends ConsumerState<_PrintSheet> {
  late Period _period = ref.read(periodProvider);
  bool _blank = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final anchor = ref.watch(currentDateProvider);
    final days = daysOf(_period, anchor);

    Widget choice<T>(T value, T group, String emoji, String label, String sub, void Function(T) set, int i) {
      final sel = value == group;
      return Expanded(
        child: TapScale(
          onTap: () => setState(() => set(value)),
          child: AnimatedContainer(
            duration: AppMotion.fast,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
            decoration: BoxDecoration(
              color: sel ? p.highlighter : p.card,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: sel ? p.pen : p.border, width: sel ? 2 : 1),
            ),
            child: Column(children: [
              EmojiGlyph(emoji, size: (26) * 1.1)
                  .animate(target: sel ? 1 : 0)
                  .scaleXY(end: 1.15, duration: 220.ms, curve: Curves.easeOutBack),
              const SizedBox(height: 4),
              Text(label, style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: sel ? FontWeight.w800 : FontWeight.w500)),
              if (sub.isNotEmpty)
                Text(sub, textAlign: TextAlign.center, maxLines: 2, style: context.text.labelSmall?.copyWith(color: p.muted)),
            ]),
          ),
        ).animate(delay: (40 * i).ms).fadeIn().slideY(begin: 0.2),
      );
    }

    return Container(
      decoration: BoxDecoration(color: p.paper, borderRadius: const BorderRadius.vertical(top: Radius.circular(22))),
      padding: EdgeInsets.fromLTRB(16, 10, 16, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: p.border, borderRadius: BorderRadius.circular(2)))),
          const SizedBox(height: 12),
          Row(children: [
            const InkText('🖨️', style: TextStyle(fontSize: 24)),
            const SizedBox(width: 8),
            Highlight(color: p.highlighter, child: Text(l10n.get('printTitle'), style: context.text.headlineSmall?.copyWith(color: p.ink))),
          ]),
          const SizedBox(height: 14),
          Text(l10n.get('printWhat'), style: context.text.titleMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 6),
          Row(children: [
            choice(Period.day, _period, '📄', l10n.get('viewDay'), '', (v) => _period = v, 0),
            choice(Period.week, _period, '🗓️', l10n.get('viewWeek'), '', (v) => _period = v, 1),
            choice(Period.month, _period, '📅', l10n.get('viewMonth'), '', (v) => _period = v, 2),
          ]),
          const SizedBox(height: 6),
          Center(
            child: Text(periodTitle(_period, days, lang), style: context.text.titleSmall?.copyWith(color: p.pen)),
          ),
          const SizedBox(height: 14),
          Text(l10n.get('printHow'), style: context.text.titleMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 6),
          Row(children: [
            choice(false, _blank, '✍️', l10n.get('printFilled'), l10n.get('printFilledSub'), (v) => _blank = v, 3),
            choice(true, _blank, '📝', l10n.get('printBlank'), l10n.get('printBlankSub'), (v) => _blank = v, 4),
          ]),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: p.pen,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            icon: const Doodle(Icons.print_rounded),
            label: Text(l10n.get('printPreview'), style: context.text.titleMedium?.copyWith(color: Colors.white)),
            onPressed: () {
              final nav = Navigator.of(context);
              nav.pop();
              nav.push(MaterialPageRoute(
                builder: (_) => PrintPreviewScreen(period: _period, anchor: anchor, blank: _blank),
              ));
            },
          ),
        ],
      ),
    );
  }
}

/// Live preview of the printable pages, with print / share / paper size.
class PrintPreviewScreen extends ConsumerWidget {
  final Period period;
  final DateTime anchor;
  final bool blank;
  const PrintPreviewScreen({super.key, required this.period, required this.anchor, required this.blank});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final habits = role == UserRole.child ? null : ref.watch(habitsProvider);
    ref.watch(dailyEntryProvider);
    final times = PrayerSchedule.of(ref.watch(cityProvider), DateTime.now());
    final ctx = PrintContext(
      lang: lang,
      l10n: l10n,
      role: role,
      habits: habits,
      history: HistoryRepo.forRole(role),
      heart: ref.watch(heartProvider),
      room: role == UserRole.child ? null : ref.watch(ambienceProvider).onPaper(DayLight.at(times, times.dhuhr)),
      coach: ref.watch(coachLookProvider),
    );
    final stamp = DateFormat('yyyy-MM-dd').format(anchor);

    return Scaffold(
      backgroundColor: p.paper,
      appBar: AppBar(
        backgroundColor: p.paper,
        surfaceTintColor: Colors.transparent,
        title: Text(l10n.get('printTitle'), style: context.text.titleLarge),
      ),
      body: PdfPreview(
        build: (format) => buildJournalPdf(
          PrintRequest(period: period, anchor: anchor, blank: blank, format: format),
          ctx,
        ),
        initialPageFormat: PdfPageFormat.a4,
        pageFormats: const {'A4': PdfPageFormat.a4, 'A5': PdfPageFormat.a5, 'Letter': PdfPageFormat.letter},
        canChangeOrientation: false,
        canDebug: false,
        pdfFileName: 'muslim-leader-${period.name}-$stamp${blank ? '-blank' : ''}.pdf',
        scrollViewDecoration: BoxDecoration(color: p.cardAlt),
        loadingWidget: const CircularProgressIndicator(),
      ),
    );
  }
}
