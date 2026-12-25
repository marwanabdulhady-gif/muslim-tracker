import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/period_summary.dart';
import '../../models/daily_entry.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/cover.dart';
import '../journal/decor.dart';
import '../journal/doodle_icons.dart';
import '../periods/period_views.dart';

/// The days that have something written in them, newest first.
List<DateTime> recordedDays(List<DailyEntry> history, UserRole role) => {
      for (final e in history)
        if (_hasRecord(e, role)) HistoryRepo.dateOf(e),
    }.whereType<DateTime>().toList()
      ..sort((a, b) => b.compareTo(a));

bool _hasRecord(DailyEntry e, UserRole role) {
  final s = DayScore.of(e, role);
  return s.completed > 0 ||
      s.hasanat > 0 ||
      e.quranPages > 0 ||
      e.salawatCount > 0 ||
      e.waterIntake > 0 ||
      e.fitnessDuration > 0 ||
      e.selfCareProgress > 0 ||
      e.mainTask.trim().isNotEmpty ||
      e.reflection.trim().isNotEmpty;
}

/// The journal opens on today, which is blank after a reinstall even though
/// every saved day came back. Says so once, and opens the month of the last one.
class SavedDaysNote extends ConsumerStatefulWidget {
  const SavedDaysNote({super.key});

  /// Not backed up, so a new install shows the note again.
  static const seenKey = 'savedDaysNoteSeen';

  @override
  ConsumerState<SavedDaysNote> createState() => _SavedDaysNoteState();
}

class _SavedDaysNoteState extends ConsumerState<SavedDaysNote> {
  void _seen() => Hive.box('settings').put(SavedDaysNote.seenKey, true);

  @override
  Widget build(BuildContext context) {
    if (Hive.box('settings').get(SavedDaysNote.seenKey) == true) return const SizedBox.shrink();
    final role = ref.watch(userRoleProvider);
    final today = DateUtils.dateOnly(DateTime.now());
    return ValueListenableBuilder(
      valueListenable: HistoryRepo.box.listenable(),
      builder: (context, _, __) {
        final days = recordedDays(HistoryRepo.forRole(role), role);
        // Nothing to bring back, or today is already in use.
        if (days.isEmpty || !days.first.isBefore(today)) return const SizedBox.shrink();
        final l10n = AppLocalizations.of(context);
        final lang = ref.watch(localeProvider).languageCode;
        final last = westernDigits(DateFormat('d MMMM', lang).format(days.first));
        const ink = NoteInk.onPaper;
        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 16, AppSpace.page, 4),
          child: StickyNote(
            color: const Color(0xFFDDF3E4),
            angle: 0,
            padding: const EdgeInsetsDirectional.fromSTEB(14, 10, 8, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(l10n.get('savedDaysTitle'), style: context.text.titleLarge?.copyWith(color: ink)),
                      const SizedBox(height: 4),
                      Text(
                        l10n.fmt('savedDaysBody', {'n': days.length, 'last': last}),
                        style: context.text.bodyLarge?.copyWith(color: ink, height: 1.4),
                      ),
                    ]),
                  ),
                  IconButton(
                    tooltip: l10n.get('insDismiss'),
                    visualDensity: VisualDensity.compact,
                    icon: const Doodle(Icons.close_rounded, size: 18, color: Color(0xFF8A8478)),
                    onPressed: () => setState(_seen),
                  ),
                ]),
                const SizedBox(height: 10),
                InkButton(
                  label: l10n.get('savedDaysOpen'),
                  onPressed: () {
                    _seen();
                    ref.read(currentDateProvider.notifier).state = days.first;
                    setPeriod(ref, Period.month);
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
