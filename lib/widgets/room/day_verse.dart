import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/quran/day_verses.dart';
import '../../data/quran/quran_text.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../screens/mushaf_screen.dart';
import '../../theme/app_palette.dart';
import 'notebook.dart';

/// "The verse of today" at the top of the day's page: a few words from the
/// Quran, where they are, and the mushaf open on them a tap away.
class DayVerseCard extends ConsumerWidget {
  const DayVerseCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final q = ref.watch(quranTextProvider).valueOrNull;
    if (q == null) return const SizedBox.shrink();
    final v = verseFor(ref.watch(currentDateProvider));
    final words = v.of(q.ayah(v.surah, v.ayah));
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.get('verseToday'), style: context.text.titleMedium?.copyWith(color: context.pencil)),
        Text('\uFD3F $words \uFD3E', textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: 'Amiri Quran', fontSize: 24, height: 2.0, color: context.myInk)),
        Text('${q.name(v.surah)}، ${v.part ? l10n.get('verseFrom') : l10n.get('verseAyah')} ${v.ayah}', textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: context.pencil)),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkWord(l10n.get('verseRead'), small: true, on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => MushafScreen.open(context, surah: v.surah, ayah: v.ayah)),
        ),
      ]),
    );
  }
}
