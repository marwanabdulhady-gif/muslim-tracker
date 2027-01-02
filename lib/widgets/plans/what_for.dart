import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/library.dart';
import '../../data/docs/plans.dart';
import '../../l10n/app_localizations.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../garden/plan_plants.dart';
import '../journal/paper.dart';
import '../knowledge/lib_objects.dart';
import '../room/notebook.dart';
import '../ui/crayon.dart';
import '../ui/motion.dart';

/// A slip of the notebook's paper, slid up from the bottom.
Future<T?> showSlip<T>(BuildContext context, Widget Function(BuildContext context) build) => showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (sheet) => ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: PaperBackground(
          margin: false,
          spacing: 30,
          child: SafeArea(
            top: false,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(sheet).height * 0.86),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 10, 22, 26),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: Container(width: 44, height: 4, decoration: BoxDecoration(color: sheet.pencil.withValues(alpha: 0.4), borderRadius: BorderRadius.circular(2)))),
                  const SizedBox(height: 16),
                  Builder(builder: build),
                ]),
              ),
            ),
          ),
        ),
      ),
    );

/// The corners of life as small tabs, the one that's [on] standing out.
class SideTabs extends StatelessWidget {
  final PlanSide? on;
  final ValueChanged<PlanSide> onPick;
  const SideTabs({super.key, this.on, required this.onPick});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return FittedBox(
      fit: BoxFit.scaleDown,
      // the one it's on stands taller, as the open tab of the notebook does
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (final s in PlanSide.values)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 3),
            child: Semantics(
              container: true,
              button: true,
              selected: s == on,
              child: TapScale(
                onTap: () => onPick(s),
                child: CustomPaint(
                  painter: TabPaper(Color.lerp(s.color, const Color(0xFFFFF8E6), s == on ? 0 : 0.3)!, s == on),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(minHeight: s == on ? 60 : 46),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(9, 12, 9, 6),
                      child: Text(s.label(l10n), style: context.text.labelLarge?.copyWith(color: const Color(0xFF2A3350), fontWeight: s == on ? FontWeight.w800 : FontWeight.w600)),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// «الكتاب ده لإيه؟»: one of the plans, a corner of life, or reading it and no
/// more. One choice, and it can be changed.
Future<void> showWhatFor(BuildContext context, WidgetRef ref, LibItem item) {
  final notes = ref.read(libraryProvider.notifier);
  void pick(BuildContext sheet, String to) {
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.check);
    final now = ref.read(libraryProvider).where((e) => e.id == item.id).firstOrNull;
    if (now != null) notes.edit(now.copyWith(forWhat: to));
    Navigator.of(sheet).pop();
  }

  return showSlip<void>(context, (sheet) {
    final l10n = AppLocalizations.of(sheet), plans = [for (final p in ref.read(plansProvider)) if (!p.inDrawer) p]..sort((a, b) => a.inHand == b.inHand ? 0 : (a.inHand ? -1 : 1));
    Widget head(String key) => Padding(padding: const EdgeInsets.only(top: 20, bottom: 8), child: Text(l10n.get(key), style: penStyle(sheet, 19, color: sheet.pencil)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        LibObject(item, height: item.type == LibType.book || item.type == LibType.course ? 104 : 74),
        const SizedBox(width: 16),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.get('forAsk_${item.type.name}'), style: penStyle(sheet, 27)),
            const SizedBox(height: 7),
            Text(l10n.get('forOnce'), style: sheet.text.bodyMedium?.copyWith(color: sheet.pencil)),
          ]),
        ),
      ]),
      if (plans.isNotEmpty) ...[
        head('forPlan'),
        Wrap(alignment: WrapAlignment.spaceEvenly, runSpacing: 10, children: [
          for (final p in plans)
            Semantics(
              container: true,
              button: true,
              selected: item.forWhat == 'plan:${p.id}',
              child: TapScale(
                onTap: () => pick(sheet, 'plan:${p.id}'),
                child: SizedBox(
                  width: 142,
                  child: Column(children: [
                    if (p.inHand) Pot(clay: PlanSide.of(p.side).clay, growth: p.growth, size: const Size(84, 88), wide: 42) else Pot(clay: PlanSide.of(p.side).clay, size: const Size(84, 40), wide: 42),
                    const SizedBox(height: 4),
                    CustomPaint(
                      painter: item.forWhat == 'plan:${p.id}' ? SwashPainter(const Color(0x66E9A93C), seed: 9, rtl: l10n.isRtl) : null,
                      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2), child: Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: penStyle(sheet, 19))),
                    ),
                  ]),
                ),
              ),
            ),
        ]),
      ],
      head('forSide'),
      SideTabs(on: item.forWhat.startsWith('side:') ? PlanSide.of(item.forWhat.substring(5)) : null, onPick: (s) => pick(sheet, 'side:${s.name}')),
      const SizedBox(height: 14),
      Center(child: InkWord(l10n.get('forJust_${item.type.name}'), on: item.forWhat.isEmpty, color: sheet.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => pick(sheet, ''))),
    ]);
  });
}

/// What an item is for, in one small line under its name; a tap changes it.
/// Nothing when it's only for reading.
class ForWhatLine extends ConsumerWidget {
  final LibItem item;
  const ForWhatLine(this.item, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), to = item.forWhat;
    final plan = to.startsWith('plan:') ? ref.watch(plansProvider).where((p) => p.id == to.substring(5)).firstOrNull : null;
    final side = to.startsWith('side:') ? PlanSide.of(to.substring(5)) : null;
    if (plan == null && side == null) return const SizedBox.shrink();
    final name = plan?.title ?? side!.label(l10n);
    return Semantics(
      container: true,
      button: true,
      child: TapScale(
        onTap: () => showWhatFor(context, ref, item),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (plan != null)
              Pot(clay: PlanSide.of(plan.side).clay, growth: plan.growth, size: const Size(22, 28), wide: 14)
            else
              CustomPaint(size: const Size(20, 14), painter: TabPaper(side!.color, true)),
            const SizedBox(width: 6),
            Flexible(child: Text(l10n.fmt('forLine', {'t': name}), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelLarge?.copyWith(color: context.pencil))),
          ]),
        ),
      ),
    );
  }
}
