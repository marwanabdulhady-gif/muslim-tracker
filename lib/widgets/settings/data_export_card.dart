import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/data_export.dart';
import '../../models/daily_entry.dart';
import '../../models/gamification_stats.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// «بياناتي بتاعتي» — copy a full JSON export of everything on this phone.
///
/// Roadmap item 11 / the DPIA's open export item. Built locally from the
/// Hive boxes and put on the clipboard, so she can paste it into a file,
/// a note, or an email to herself. No new dependency, no upload, and
/// [DataExport] strips credential-shaped keys before anything is copied.
/// Adults only — the settings screen does not show this to a child
/// profile.
class DataExportCard extends StatefulWidget {
  const DataExportCard({super.key});

  @override
  State<DataExportCard> createState() => _DataExportCardState();
}

class _DataExportCardState extends State<DataExportCard> {
  ExportScope _scope = ExportScope.all;

  Future<void> _copy(BuildContext context) async {
    final l10n = AppLocalizations.of(context);
    final entries = Hive.box<DailyEntry>('daily_entries').values;
    final stats = Hive.box<GamificationStats>('gamification_stats').values;
    final export = DataExport.build(
      dailyEntries: [for (final e in entries) e.toJson()],
      settings: Hive.box('settings').toMap(),
      userDocs: Hive.box('user_docs').toMap(),
      gamification: stats.isEmpty ? null : stats.first.toJson(),
      exportedAt: DateTime.now(),
      scope: _scope,
      todayId: () {
        final n = DateTime.now();
        return '${n.year.toString().padLeft(4, '0')}-${n.month.toString().padLeft(2, '0')}-${n.day.toString().padLeft(2, '0')}';
      }(),
    );
    await Clipboard.setData(ClipboardData(text: DataExport.encode(export)));
    HapticFeedback.mediumImpact();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(l10n.get('exportDone'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          l10n.get('exportSub'),
          style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5),
        ),
        const SizedBox(height: 14),
        Wrap(
          spacing: 8,
          children: [
            for (final scope in ExportScope.values)
              ChoiceChip(
                label: Text(l10n.get('exportScope_${scope.name}')),
                selected: _scope == scope,
                onSelected: (_) => setState(() => _scope = scope),
              ),
          ],
        ),
        const SizedBox(height: 14),
        TapScale(
          onTap: () => _copy(context),
          child: SketchBorder(
            color: p.pen,
            width: 2,
            seed: 91,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Text(
              '⬇ ${l10n.get('exportCopy')}',
              textAlign: TextAlign.center,
              style: context.text.titleMedium?.copyWith(color: p.pen),
            ),
          ),
        ),
      ],
    );
  }
}
