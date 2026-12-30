import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/encouragement.dart';
import '../../data/gentle_words.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/companion.dart';
import '../../logic/prayer_schedule.dart' show isSameDay;
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart' show bigTitle;
import '../ui/paper_button.dart';
import '../ui/quote_card.dart';

/// A warm word for hijab ([her]) or for lowering the gaze: a verse or a
/// hadith, a line from the coach, and one small thing to do. New every day.
class GentleWords extends ConsumerStatefulWidget {
  final bool her;
  final Color color;
  const GentleWords({super.key, required this.her, required this.color});

  @override
  ConsumerState<GentleWords> createState() => _GentleWordsState();
}

class _GentleWordsState extends ConsumerState<GentleWords> {
  int _turn = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette, c = widget.color, her = widget.her;
    final lang = ref.watch(localeProvider).languageCode, day = ref.watch(currentDateProvider);
    final quote = pickDaily(her ? hijabWords : gazeWords, day, _turn);
    final line = pickDaily(her ? hijabLines : gazeLines, day, _turn).of(lang, her: her);
    final step = pickDaily(her ? hijabSteps : gazeSteps, day, _turn).of(lang, her: her);
    final added = ref.watch(dailyEntryProvider).roleSpecificTasks.containsKey(step);
    final today = isSameDay(day, DateTime.now());

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(children: [
        Text(line, textAlign: TextAlign.center, style: bigTitle(context, color: c, size: 23)),
        const SizedBox(height: 12),
        QuoteCard(quote, color: c, lang: lang),
        const SizedBox(height: 14),
        Text(l10n.get('gentleStep'), style: context.text.labelLarge?.copyWith(color: p.muted)),
        Text(step, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.4)),
        const SizedBox(height: 8),
        Wrap(spacing: 10, runSpacing: 8, alignment: WrapAlignment.center, children: [
          if (today)
            PaperButton(
              label: added ? '✓ ${l10n.get('gentleAdded')}' : '＋ ${l10n.get('gentleAdd')}',
              color: c,
              filled: !added,
              onTap: () {
                if (!added) ref.read(dailyEntryProvider.notifier).updateRoleTask(step, false);
              },
            ),
          PaperButton(label: l10n.get('gentleMore'), color: p.muted, onTap: () => setState(() => _turn++)),
        ]),
      ]),
    );
  }
}
