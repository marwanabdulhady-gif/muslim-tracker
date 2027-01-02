import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/bayti_words.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/companion.dart' show pickDaily;
import '../../providers/app_providers.dart';
import '../../providers/bayti_provider.dart';
import '../../screens/baqarah_screen.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart' show bigTitle;
import '../illustrations/base.dart';
import '../illustrations/habit_icons.dart' show homePainter;
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../revelation/mint_note.dart' show noteAct, noteHand;
import '../room/notebook.dart' show InkWord, NotebookInk;
import '../ui/cards.dart';

const baytiColor = Color(0xFFC9688A);
const _rose = Color(0xFF8E2F55), _patch = Color(0xFFD9467A);

/// Offers a married man the home corner, once, over his people. After "no,
/// thanks" only one quiet line stays, at the page's end ([BaytiLater]).
class BaytiInvitation extends ConsumerWidget {
  const BaytiInvitation({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), b = ref.watch(baytiProvider);
    if (b.on || b.asked) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      child: SketchBorder(
        color: baytiColor,
        seed: 12,
        fill: baytiColor.withValues(alpha: 0.06),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
        child: Column(children: [
          const Illustration(painter: homePainter, color: baytiColor, size: 64),
          Text(l10n.get('btAsk'), textAlign: TextAlign.center, style: bigTitle(context, size: 22)),
          const SizedBox(height: 4),
          Text(l10n.get('btAskLine'), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: context.pencil, height: 1.5)),
          const SizedBox(height: 6),
          Wrap(spacing: 22, alignment: WrapAlignment.center, children: [
            InkWord(l10n.get('btYes'), small: true, on: true, color: context.isDark ? null : _rose, patch: _patch, onTap: () => openBayti(context, ref)),
            InkWord(l10n.get('usNo'), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: ref.read(baytiProvider.notifier).notNow),
          ]),
        ]),
      ),
    );
  }
}

void openBayti(BuildContext context, WidgetRef ref) {
  HapticFeedback.lightImpact();
  ref.read(baytiProvider.notifier).open();
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('btOpened')), duration: const Duration(seconds: 3)));
}

/// The one line left after "no, thanks".
class BaytiLater extends ConsumerWidget {
  const BaytiLater({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final b = ref.watch(baytiProvider);
    if (b.on || !b.asked) return const SizedBox.shrink();
    return Center(
      child: TextButton(onPressed: () => openBayti(context, ref), child: Text(AppLocalizations.of(context).get('btOpenLater'), style: context.text.labelLarge?.copyWith(color: context.pencil))),
    );
  }
}

/// Al-Baqarah at home, as a small box: where it stopped, and the way on.
class BaqarahBox extends ConsumerWidget {
  const BaqarahBox({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), b = ref.watch(baytiProvider);
    const green = Color(0xFF6BAA8A);
    return SketchBorder(
      color: green,
      seed: 44,
      fill: green.withValues(alpha: 0.05),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.get('bqTitle'), style: noteHand(context, size: 20, color: context.myInk)),
        Row(children: [
          Expanded(child: Text(baqarahPlace(l10n, b), style: context.text.bodyLarge?.copyWith(color: context.pencil))),
          InkWord(l10n.get(b.begun ? 'bqGoOn' : 'bqBegin'), small: true, on: true, color: context.coachInk, patch: const Color(0xFF5FA98A), onTap: () => BaqarahScreen.open(context)),
        ]),
      ]),
    );
  }
}

/// «بيتي»: one idea of kindness for today, and Al-Baqarah at home. No share of
/// a target, no points, and nothing that leaves this phone.
class BaytiCard extends ConsumerStatefulWidget {
  final int index;
  const BaytiCard({super.key, this.index = 0});

  @override
  ConsumerState<BaytiCard> createState() => _BaytiCardState();
}

class _BaytiCardState extends ConsumerState<BaytiCard> {
  int _turn = 0;

  Future<void> _close() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.get('usClose')),
        content: Text(l10n.get('btCloseLine')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.get('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.get('btClose'))),
        ],
      ),
    );
    if (sure == true) ref.read(baytiProvider.notifier).close();
  }

  @override
  Widget build(BuildContext context) {
    final b = ref.watch(baytiProvider);
    if (!b.on) return const SizedBox.shrink(); // just closed, the page is about to change
    final l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode, day = ref.watch(currentDateProvider), key = dayKey(day);
    final idea = pickDaily(baytiIdeas, day, _turn), at = baytiIdeas.indexOf(idea), picked = b.pickedOn(key).contains(at);
    return SectionCard(
      index: widget.index,
      title: l10n.get('btTitle'),
      illustration: const Illustration(painter: homePainter, color: baytiColor, size: 64),
      color: baytiColor,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Stack(clipBehavior: Clip.none, children: [
          SizedBox(
            width: double.infinity,
            child: StickyNote(
              color: const Color(0xFFFCD3D3),
              angle: 0.008,
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(l10n.get('btIdea'), style: noteHand(context, size: 17, color: const Color(0xFF8A4A5E))),
                const SizedBox(height: 2),
                Text(idea.of(lang), style: noteAct(context)),
                const SizedBox(height: 2),
                Wrap(spacing: 14, children: [
                  InkWord(picked ? '✓ ${l10n.get('btWill')}' : l10n.get('usDoIt'), small: true, on: true, color: _rose, patch: _patch, onTap: () {
                    HapticFeedback.lightImpact();
                    if (!picked) PaperSounds.play(PaperSound.check);
                    ref.read(baytiProvider.notifier).pick(key, at);
                  }),
                  InkWord(l10n.get('usAnother'), small: true, color: const Color(0xFF5A4E30), patch: const Color(0xFF8A7B55), onTap: () => setState(() => _turn++)),
                ]),
              ]),
            ),
          ),
          const PositionedDirectional(top: -9, start: 0, end: 0, child: Center(child: WashiTape(color: Color(0xFFF0D2A0), width: 66, height: 20, angle: -0.05))),
        ]),
        const SizedBox(height: 18),
        const BaqarahBox(),
        const SizedBox(height: 16),
        Text(l10n.get('btPrivate'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.5)),
        Center(child: TextButton(onPressed: _close, child: Text(l10n.get('btClose'), style: context.text.labelLarge?.copyWith(color: context.pencil)))),
      ]),
    );
  }
}
