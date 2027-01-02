import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/quran/quran_text.dart';
import '../data/revelation.dart';
import '../l10n/app_localizations.dart';
import '../logic/room_map.dart';
import '../providers/bayti_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart' show bigTitle;
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/journal/cover.dart' show InkButton;
import '../widgets/journal/paper.dart';
import '../widgets/revelation/mint_note.dart';
import '../widgets/revelation/room_round.dart';
import 'mushaf_screen.dart';

/// Where the home stopped, said the way the corner and the page say it.
String baqarahPlace(AppLocalizations l10n, Bayti b) => b.finished
    ? l10n.get('bqDone')
    : b.begun
        ? l10n.fmt('bqAt', {'n': b.ayah})
        : l10n.get('bqNew');

/// Surat Al-Baqarah at home: where the two stopped, and the mushaf open from
/// there. Its place is its own; the reader's own place in the mushaf isn't
/// touched.
class BaqarahScreen extends ConsumerWidget {
  const BaqarahScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BaqarahScreen()));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), p = context.palette, b = ref.watch(baytiProvider), q = ref.watch(quranTextProvider).valueOrNull;
    void turned(int page) {
      final on = q!.pages[page - 1].where((r) => r.surah == 2).firstOrNull;
      final note = ref.read(baytiProvider.notifier);
      if (on != null) return note.stopAt(on.from);
      if (page > q.pageOf(2, 286)) note.finish();
    }

    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              const BackButton(),
              Expanded(child: Text(l10n.get('bqTitle'), textAlign: TextAlign.center, style: bigTitle(context, size: 24))),
              const SizedBox(width: 48),
            ]),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(28, 8, 28, 12),
                  child: Column(children: [
                    RoomRound(RoomNook.counter, CoachMood.care, size: (MediaQuery.sizeOf(context).height * 0.25).clamp(120.0, 216.0)),
                    const SizedBox(height: 18),
                    if (baqarahWord.shows && q != null)
                      MintNote(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          WordText(baqarahWord, q, size: 22),
                          Text(wordSource(l10n, baqarahWord, q), textAlign: TextAlign.center, style: noteHand(context)),
                        ]),
                      ),
                    const SizedBox(height: 14),
                    Text(baqarahPlace(l10n, b), textAlign: TextAlign.center, style: bigTitle(context, size: 24)),
                    const SizedBox(height: 4),
                    Text(l10n.get('bqHow'), textAlign: TextAlign.center, style: noteHand(context, size: 18, color: p.muted)),
                  ]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
              child: InkButton(
                label: l10n.get('bqOpen'),
                onPressed: q == null
                    ? null
                    : () {
                        if (!b.begun) ref.read(baytiProvider.notifier).stopAt(b.ayah);
                        MushafScreen.open(context, surah: 2, ayah: b.ayah, onPage: turned);
                      },
              ),
            ),
            SizedBox(height: 48, child: b.begun && b.ayah > 1 ? TextButton(onPressed: ref.read(baytiProvider.notifier).restart, child: Text(l10n.get('bqRestart'), style: context.text.titleSmall?.copyWith(color: p.pen))) : null),
          ]),
        ),
      ),
    );
  }
}
