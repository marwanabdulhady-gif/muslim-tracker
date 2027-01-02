import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/quran/day_verses.dart';
import '../../data/quran/quran_text.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/app_providers.dart';
import '../../screens/mushaf_screen.dart';
import '../../theme/app_palette.dart';
import '../journal/decor.dart';
import '../ui/motion.dart';
import '../revelation/mint_note.dart' show EvenLines;
import 'verse_act.dart';

/// "The verse of today" at the top of the day's page: a few words from the
/// Quran, where they are, and the mushaf open on them a tap away, with
/// one question under it: what will you do with it today?
class DayVerseCard extends ConsumerWidget {
  const DayVerseCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final q = ref.watch(quranTextProvider).valueOrNull;
    if (q == null) return const SizedBox.shrink();
    final v = verseFor(ref.watch(currentDateProvider));
    final words = v.of(q.ayah(v.surah, v.ayah));
    void read() => MushafScreen.open(context, surah: v.surah, ayah: v.ayah);
    const ink = Color(0xFF2E2614);
    const pencil = Color(0xFF6A5C38);
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 14, 6, 6),
      child: Stack(clipBehavior: Clip.none, children: [
        StickyNote(
          color: const Color(0xFFCFE3CF),
          angle: -0.012,
          edge: NoteEdge.torn,
          padding: const EdgeInsets.fromLTRB(14, 16, 14, 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Semantics(
              button: true,
              label: l10n.get('verseRead'),
              child: TapScale(
                onTap: read,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Text(l10n.get('verseToday'), style: const TextStyle(fontFamily: 'Aref Ruqaa', fontSize: 18, color: pencil)),
                  EvenLines('\uFD3F $words \uFD3E', style: const TextStyle(fontFamily: 'Amiri Quran', fontSize: 23, height: 2.0, color: ink)),
                  Row(children: [
                    Expanded(child: Text('${q.name(v.surah)} \u00B7 ${v.part ? l10n.get('verseFrom') : l10n.get('verseAyah')} ${v.ayah}', style: const TextStyle(fontFamily: 'Aref Ruqaa', fontSize: 16, color: pencil))),
                    const Icon(Icons.menu_book_outlined, size: 16, color: pencil),
                    const SizedBox(width: 4),
                    Text(l10n.get('mushafOpen'), style: const TextStyle(fontFamily: 'Aref Ruqaa', fontSize: 16, color: pencil)),
                  ]),
                ]),
              ),
            ),
            // from the verse to one small thing, on today's page only
            if (DateUtils.isSameDay(ref.watch(currentDateProvider), ref.watch(timeProvider))) VerseActPart(v, key: ValueKey('act ${v.surah}:${v.ayah}')),
          ]),
        ),
        PositionedDirectional(top: -10, start: 0, end: 0, child: Center(child: WashiTape(color: context.palette.tapes.first, width: 70, height: 20, angle: 0.05))),
      ]),
    );
  }
}
