import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/return_and_review.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/cover.dart';
import '../journal/decor.dart';
import 'saved_days_note.dart';

/// A no-blame welcome after a few quiet days, with one tiny first win.
///
/// Coming back used to land on a blank page whose only message was a row of
/// empty circles for the days away. This greets the return once, says plainly
/// that nothing needs making up, and offers a single one-tap win (a glass of
/// water) instead of sending her hunting through sections to restart.
/// "Not now" waves this return away for good; it never re-nags tomorrow.
class ReturnCard extends ConsumerStatefulWidget {
  const ReturnCard({super.key});

  static const dismissedKey = 'returnDismissedFor';

  @override
  ConsumerState<ReturnCard> createState() => _ReturnCardState();
}

class _ReturnCardState extends ConsumerState<ReturnCard> {
  void _dismiss(DateTime lastRecorded) {
    Hive.box('settings').put(ReturnCard.dismissedKey, dayKeyOf(lastRecorded));
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // The one-time saved-days note tells the same story on a reinstall;
    // never stack two welcome notes on one page.
    if (Hive.box('settings').get(SavedDaysNote.seenKey) != true) {
      return const SizedBox.shrink();
    }
    final role = ref.watch(userRoleProvider);
    final today = DateUtils.dateOnly(DateTime.now());
    return ValueListenableBuilder(
      valueListenable: HistoryRepo.box.listenable(),
      builder: (context, _, __) {
        final days = recordedDays(HistoryRepo.forRole(role), role);
        final beforeToday = days.where((d) => d.isBefore(today)).toList();
        final due = returnCardDue(
          today: today,
          lastRecorded: beforeToday.isEmpty ? null : beforeToday.first,
          dismissedFor:
              Hive.box('settings').get(ReturnCard.dismissedKey) as String?,
          todayStarted: days.isNotEmpty && !days.first.isBefore(today),
        );
        if (!due) return const SizedBox.shrink();
        final last = beforeToday.first;
        final l10n = AppLocalizations.of(context);
        const ink = NoteInk.onPaper;
        return Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
              AppSpace.gutterTight, 16, AppSpace.page, 4),
          child: StickyNote(
            color: const Color(0xFFFFF3C9),
            angle: 0,
            padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.get('returnTitle'),
                    style: context.text.titleLarge?.copyWith(color: ink)),
                const SizedBox(height: 4),
                Text(l10n.get('returnBody'),
                    style: context.text.bodyLarge
                        ?.copyWith(color: ink, height: 1.4)),
                const SizedBox(height: 12),
                // One primary action, one quiet way out. Both ≥48dp, both
                // announced as buttons, neither label ever ellipsised.
                Row(
                  children: [
                    Expanded(
                      child: InkButton(
                        label: l10n.get('returnTinyWin'),
                        onPressed: () {
                          final data = ref.read(dailyEntryProvider);
                          ref
                              .read(dailyEntryProvider.notifier)
                              .updateWaterIntake(data.waterIntake + 1);
                          _dismiss(last);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(l10n.get('returnDone'))),
                          );
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Semantics(
                      button: true,
                      label: l10n.get('returnNotNow'),
                      onTap: () => _dismiss(last),
                      child: ExcludeSemantics(
                        child: TextButton(
                          onPressed: () => _dismiss(last),
                          style: TextButton.styleFrom(
                            foregroundColor: ink,
                            minimumSize: const Size(48, AppSpace.touch),
                          ),
                          child: Text(l10n.get('returnNotNow'),
                              style: context.text.labelLarge
                                  ?.copyWith(color: ink)),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
