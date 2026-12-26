import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/period_summary.dart';
import '../../logic/return_and_review.dart';
import '../../providers/weekly_engine_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/cover.dart';
import '../journal/decor.dart';
import 'weekly_review_sheet.dart';

/// A calm, snoozable invitation to the weekly review, at the top of Insights.
///
/// The review sheet itself existed, but reaching it meant knowing it hid in
/// the week view (or on Friday, outside the default room view): three taps
/// and a scroll, if you knew. Here it is one tap from a tab people already
/// open, offered only when a week has enough logged days to review fairly,
/// and "not today" snoozes it to tomorrow instead of arguing.
class WeeklyReviewPrompt extends ConsumerStatefulWidget {
  /// Logged days in the current and previous week, counted by the caller
  /// from history it already loaded — no second scan here.
  final int loggedThisWeek;
  final int loggedLastWeek;

  const WeeklyReviewPrompt({
    super.key,
    required this.loggedThisWeek,
    required this.loggedLastWeek,
  });

  static const openedKey = 'weeklyReviewOpenedWeek';
  static const snoozedKey = 'weeklyReviewSnoozedUntil';

  @override
  ConsumerState<WeeklyReviewPrompt> createState() => _WeeklyReviewPromptState();
}

class _WeeklyReviewPromptState extends ConsumerState<WeeklyReviewPrompt> {
  @override
  Widget build(BuildContext context) {
    final box = Hive.box('settings');
    final today = DateUtils.dateOnly(DateTime.now());
    final week = weeklyReviewWeek(
      today: today,
      currentWeekStart:
          weekStart(today, start: ref.watch(weekStartDayProvider)),
      loggedThisWeek: widget.loggedThisWeek,
      loggedLastWeek: widget.loggedLastWeek,
      openedWeekKey: box.get(WeeklyReviewPrompt.openedKey) as String?,
      snoozedUntil: box.get(WeeklyReviewPrompt.snoozedKey) as String?,
    );
    if (week == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    const ink = NoteInk.onPaper;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpace.gutterTight, 8, AppSpace.page, 10),
      child: StickyNote(
        color: const Color(0xFFDDEBFF),
        angle: 0,
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('weeklyPromptTitle'),
                style: context.text.titleLarge?.copyWith(color: ink)),
            const SizedBox(height: 4),
            Text(l10n.get('weeklyPromptBody'),
                style:
                    context.text.bodyLarge?.copyWith(color: ink, height: 1.4)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: InkButton(
                    label: l10n.get('weeklyReviewOpen'),
                    onPressed: () {
                      box.put(WeeklyReviewPrompt.openedKey, dayKeyOf(week));
                      showWeeklyReviewSheet(context, week);
                      if (mounted) setState(() {});
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Semantics(
                  button: true,
                  label: l10n.get('weeklyPromptSnooze'),
                  onTap: () => _snooze(today),
                  child: ExcludeSemantics(
                    child: TextButton(
                      onPressed: () => _snooze(today),
                      style: TextButton.styleFrom(
                        foregroundColor: ink,
                        minimumSize: const Size(48, AppSpace.touch),
                      ),
                      child: Text(l10n.get('weeklyPromptSnooze'),
                          style: context.text.labelLarge?.copyWith(color: ink)),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _snooze(DateTime today) {
    Hive.box('settings').put(
      WeeklyReviewPrompt.snoozedKey,
      dayKeyOf(today.add(const Duration(days: 1))),
    );
    if (mounted) setState(() {});
  }
}
