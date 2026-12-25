import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/friday.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// Friday's own green, readable as text in both themes.
/// 7.2:1 on the light journal paper, 10.4:1 on the dark one.
Color fridayInk(BuildContext context) =>
    context.isDark ? CategoryColors.fridayInkDark : CategoryColors.fridayInk;

/// The virtues of Friday, each with its source.
///
/// This is the part the app was missing. It used to show three things to *do*
/// on Friday and never said why Friday is not like the other six days. Four
/// lines, each with the narration it comes from, so it is knowledge rather
/// than decoration — and short enough for a grandmother to read.
class FridayVirtuesList extends StatelessWidget {
  final Color ink;
  final Color muted;
  const FridayVirtuesList({super.key, required this.ink, required this.muted});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final v in fridayVirtues)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(v.emoji, style: const TextStyle(fontSize: 17)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.get(v.key),
                        style: context.text.bodyMedium?.copyWith(color: ink, height: 1.45, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.get(v.sourceKey),
                        style: context.text.labelSmall?.copyWith(color: muted, height: 1.3),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Friday, inside the **week** view.
///
/// The complaint this answers: Friday only existed on Friday. Open the week on
/// a Tuesday and it was invisible — no mark in the grid, nothing about its
/// virtues. This card sits in the week, names the day, counts down to it
/// gently, lists what it carries, and lets her tick its sunnahs for that week
/// whether Friday has arrived yet or not.
class FridayWeekCard extends ConsumerWidget {
  /// The Friday of the week being shown — passed in, never read from the
  /// clock, so browsing an old week shows that week's Friday.
  final DateTime friday;
  const FridayWeekCard({super.key, required this.friday});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final ink = fridayInk(context);
    final data = ref.watch(dailyEntryProvider);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final today = DateUtils.dateOnly(DateTime.now());
    final isToday = DateUtils.isSameDay(friday, today);
    // Count from the Friday this card is actually describing, not from the
    // coming one. Reading last week's page used to promise "3 days left" about
    // a Friday that had already been and gone.
    final left = DateUtils.dateOnly(friday).difference(today).inDays;
    final tint = CategoryColors.friday.withValues(alpha: context.isDark ? 0.18 : 0.10);
    // Friday's note is the one paper in the app that genuinely changes colour
    // at night — pale green by day, deep green after dark. So its words cannot
    // come from the page palette either; they come off the paper. The subtitle
    // was `p.muted`, which put a grey meant for the dark *page* onto a pale
    // green note: 2.98:1 by day and 1.95:1 at night. And the note's own dark
    // green was being washed 32% toward tan by the note painter, which is why
    // it looked like neither theme.
    final paper = context.isDark ? const Color(0xFF22322C) : const Color(0xFFE4F0E9);
    final noteInk = NoteInk.forPaper(NoteInk.surfaceOf(paper));
    final noteMuted = NoteInk.mutedForPaper(NoteInk.surfaceOf(paper));

    // When the open day *is* the Friday we are describing, the ticks write to
    // that day. Otherwise they would silently write to a different date, so
    // they stay read-only — honest rather than clever.
    final open = ref.watch(currentDateProvider);
    final canTick = DateUtils.isSameDay(open, friday);
    final tasks = canTick ? data.roleSpecificTasks : const <String, bool>{};
    final done = fridayDone(tasks);

    final when = isToday
        ? l10n.get('friTodayIs')
        : left < 0
            ? l10n.get('friPast')
            : left == 1
                ? l10n.get('friTomorrow')
                : l10n.get('friDaysLeft').replaceAll('{n}', '$left');

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 0, AppSpace.page, 0),
      child: StickyNote(
        color: paper,
        angle: 0.008,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text('🕌', style: TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    l10n.get('friWeekTitle'),
                    style: context.text.titleLarge?.copyWith(color: ink, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              l10n.get('friWeekSub'),
              style: context.text.labelLarge?.copyWith(color: noteMuted, height: 1.35),
            ),
            const SizedBox(height: 10),
            // The day itself, named and dated.
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: tint,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                '★ $when · ${friday.day}/${friday.month}',
                style: context.text.titleMedium?.copyWith(color: ink, fontWeight: FontWeight.w800),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              l10n.get('friVirtuesTitle'),
              style: context.text.titleMedium?.copyWith(color: ink, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            FridayVirtuesList(ink: noteInk, muted: noteMuted),
            const SizedBox(height: 6),
            Text(
              l10n.get('friSunnahsOf'),
              style: context.text.titleMedium?.copyWith(color: ink, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            for (final k in fridaySunnahKeys)
              TapScale(
                onTap: canTick
                    ? () {
                        HapticFeedback.selectionClick();
                        notifier.updateRoleTask(k, !(data.roleSpecificTasks[k] ?? false));
                      }
                    : () {
                        // Tapping on the wrong day takes her to Friday instead
                        // of quietly doing nothing — and says so, because a
                        // tick that does not tick needs explaining.
                        HapticFeedback.selectionClick();
                        ref.read(currentDateProvider.notifier).state = friday;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(l10n.get('friGoToFriday')),
                            duration: const Duration(seconds: 2),
                          ),
                        );
                      },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      // A tick box is a promise that tapping will tick.
                      // When the open day is not this Friday it cannot, so we
                      // show a "go there" arrow instead of a box that lies.
                      if (canTick)
                        SketchCheckbox(
                          checked: tasks[k] == true,
                          color: CategoryColors.friday,
                          boxColor: ink.withValues(alpha: 0.7),
                          size: 26,
                          seed: k.length,
                        )
                      else
                        // A word, not an arrow: this is the grandmother test,
                        // and "Open" beats a chevron that has to be read in the
                        // right direction on the right platform.
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: ink.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(AppRadius.lg),
                          ),
                          child: Text(
                            l10n.get('friOpenDay'),
                            style: context.text.labelLarge?.copyWith(
                              color: ink,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      const SizedBox(width: 8),
                      Text(fridaySunnahEmoji[k] ?? '•', style: const TextStyle(fontSize: 18)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          l10n.get(k),
                          style: context.text.titleMedium?.copyWith(color: noteInk),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 6),
            Text(
              fridayClosingLine(done, l10n.locale.languageCode),
              style: context.text.bodyMedium?.copyWith(color: noteInk, fontWeight: FontWeight.w700, height: 1.45),
            ),
            const SizedBox(height: 4),
            Text(
              l10n.get('friWindowNote'),
              style: context.text.labelSmall?.copyWith(color: noteMuted, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}
