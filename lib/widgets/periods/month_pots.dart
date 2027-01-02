import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/docs/plans.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/month_page.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/app_providers.dart' show currentDateProvider;
import '../../providers/companion_provider.dart';
import '../../providers/garden_provider.dart';
import '../../screens/plan_screens.dart' show openPlanMaker;
import '../../theme/app_palette.dart';
import '../garden/plan_plants.dart';
import '../illustrations/base.dart' show strokeP;
import '../plans/plan_pages.dart';
import '../plans/what_for.dart' show showSlip;
import '../room/notebook.dart';
import '../room/page_marks.dart';
import '../ui/motion.dart';
import '../ui/undo.dart';

/// At the head of «شهري»: what the month is for, as one pot or two, and at its
/// end what came of them. The calendar and the numbers stay under it.
class MonthPots extends ConsumerWidget {
  final DateTime month;
  const MonthPots({super.key, required this.month});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final m = MonthPlans.of(ref.watch(plansProvider), ref.watch(monthNotesProvider), month, ref.watch(timeProvider));
    final body = switch (m.head) {
      MonthHead.none => null,
      MonthHead.quiet => _Quiet(onPlant: () => _choose(context, ref)),
      MonthHead.begins => _Begins(month),
      MonthHead.grows => _Grows(m, month, onPlant: () => _choose(context, ref)),
      MonthHead.ends => _Ends(m, month),
      MonthHead.gone => _Gone(m, month),
    };
    if (body == null) return const SizedBox(height: 8);
    return Padding(padding: const EdgeInsetsDirectional.only(start: 12, end: 10, top: 6, bottom: 16), child: body);
  }
}

String _name(BuildContext context, DateTime month) => DateFormat.MMMM(Localizations.localeOf(context).languageCode).format(month);

/// «أربع خطوات».
String stepsWord(AppLocalizations l10n, int n) {
  final key = 'mgStep$n', word = l10n.get(key);
  return word == key ? l10n.fmt('mgSteps', {'n': n}) : word;
}

List<Packet> _packets(BuildContext context, WidgetRef ref, List<Plan> all, {VoidCallback? first}) {
  final l10n = AppLocalizations.of(context), messenger = ScaffoldMessenger.of(context), plans = ref.read(plansProvider.notifier);
  return [
    for (final p in all)
      if (p.waiting)
        (
          name: p.title,
          color: PlanSide.of(p.side).color,
          fresh: false,
          onTap: () {
            first?.call();
            HapticFeedback.mediumImpact();
            if (plans.hold(p.id, dayKey(ref.read(timeProvider)))) offerUndo(messenger, l10n, l10n.fmt('mgPlanted', {'t': p.title}), () => plans.put(p));
          },
        ),
    (
      name: l10n.get('mgNew'),
      color: emptyClay,
      fresh: true,
      onTap: () {
        first?.call();
        openPlanMaker(context, hold: true);
      },
    ),
  ];
}

/// The packets on a slip, for the pot that's empty.
void _choose(BuildContext context, WidgetRef ref) => showSlip<void>(context, (sheet) {
      final l10n = AppLocalizations.of(sheet);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.get('mgFromHow', her: ref.read(speaksToHerProvider)), style: penStyle(sheet, 24)),
        const SizedBox(height: 16),
        PacketRow(_packets(context, ref, ref.read(plansProvider), first: () => Navigator.of(sheet).pop())),
      ]);
    });

class _Quiet extends ConsumerWidget {
  final VoidCallback onPlant;
  const _Quiet({required this.onPlant});
  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      Center(child: InkWord(AppLocalizations.of(context).get('mgPlantMonth', her: ref.watch(speaksToHerProvider)), small: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: onPlant));
}

/// The month begins: two empty pots, and the packets to fill them from.
class _Begins extends ConsumerWidget {
  final DateTime month;
  const _Begins(this.month);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), name = ref.watch(companionPrefsProvider).name.trim();
    final early = ref.watch(timeProvider).day <= 7 && name.isNotEmpty, some = ref.watch(plansProvider).any((p) => p.waiting);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Handwritten(early ? l10n.fmt('mgAsk', {'m': _name(context, month), 'n': name}, her: her) : l10n.get('mgAskLate', her: her), color: context.coachInk, size: 23),
      const SizedBox(height: 4),
      const Sill([(clay: emptyClay, growth: null), (clay: emptyClay, growth: null)]),
      const SizedBox(height: 8),
      Text(l10n.get('mgEnough'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: context.pencil)),
      const SizedBox(height: 18),
      if (some) ...[
        Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
          Text(l10n.get('mgFrom', her: her), style: penStyle(context, 20)),
          Text(l10n.get('mgFromHow', her: her), style: context.text.bodyMedium?.copyWith(color: context.pencil)),
        ]),
        const SizedBox(height: 8),
      ],
      PacketRow(_packets(context, ref, ref.watch(plansProvider))),
      const SizedBox(height: 4),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: InkWord(l10n.get('mgLater'), small: true, patch: const Color(0xFF9A8FCB), onTap: () => ref.read(monthNotesProvider.notifier).skip(monthKey(month))),
      ),
    ]);
  }
}

/// The pots in hand, on their sill.
class _Grows extends ConsumerWidget {
  final MonthPlans m;
  final DateTime month;
  final VoidCallback onPlant;
  const _Grows(this.m, this.month, {required this.onPlant});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), today = dayKey(ref.watch(timeProvider)), room = m.held.length < Plan.mostHeld;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (m.carried) ...[
        Handwritten(l10n.fmt(room ? 'mgCarried' : 'mgCarriedFull', {'m': _name(context, month), 't': m.held.first.title}, her: her), color: context.coachInk, size: 22),
        const SizedBox(height: 4),
      ],
      Sill([for (final p in m.held) (clay: PlanSide.of(p.side).clay, growth: p.growth), if (room) (clay: emptyClay, growth: null)], onTap: (i) => i < m.held.length ? openPlan(context, ref, m.held[i].id) : onPlant()),
      const SizedBox(height: 6),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final p in m.held)
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              child: TapScale(
                onTap: () => openPlan(context, ref, p.id),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Column(children: [
                    Text(p.title, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: penStyle(context, 21)),
                    const SizedBox(height: 5),
                    Text(
                      p.next == null ? l10n.get('mgFirstStep') : (p.stepFor(today)!.done ? l10n.get('mgLeafToday') : p.next!.text),
                      textAlign: TextAlign.center,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.35),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        if (room) Expanded(child: Center(child: InkWord(l10n.get('mgPlant', her: her), small: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: onPlant))),
      ]),
      if (m.closesLast)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Center(
            child: InkWord(l10n.fmt('mgClose', {'m': _name(context, DateTime(month.year, month.month - 1))}), small: true, patch: const Color(0xFF9A8FCB), onTap: () => ref.read(currentDateProvider.notifier).state = DateTime(month.year, month.month, 0)),
          ),
        ),
    ]);
  }
}

/// One plan with its plant beside it, and a line on what came of it.
class _Came extends StatelessWidget {
  final Widget plant;
  final String title, line;
  final VoidCallback? onTap;
  const _Came(this.plant, this.title, this.line, {this.onTap});

  @override
  Widget build(BuildContext context) => TapScale(
        onTap: onTap,
        child: Row(children: [
          plant,
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, maxLines: 3, overflow: TextOverflow.ellipsis, style: penStyle(context, 23)),
              const SizedBox(height: 5),
              Text(line, style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.45)),
            ]),
          ),
        ]),
      );
}

class _Line extends StatelessWidget {
  const _Line();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: CustomPaint(size: const Size(double.infinity, 2), painter: CrayonDrawing((c, s) => c.drawLine(Offset(s.width * 0.2, 1), Offset(s.width * 0.8, 1), strokeP(const Color(0x55A08A6A), 1.4)))),
      );
}

List<Widget> _trees(BuildContext context, WidgetRef ref, List<Plan> finished) {
  final l10n = AppLocalizations.of(context);
  return [
    for (final (p, tree) in ref.watch(planTreesProvider))
      if (finished.any((f) => f.id == p.id)) _Came(PlantedTree(tree), p.title, l10n.get('mgToGarden'), onTap: () => openPlan(context, ref, p.id)),
  ];
}

List<Widget> _apart(List<Widget> rows) => [for (final (i, r) in rows.indexed) ...[if (i > 0) const _Line(), r]];

/// The month ends. What's finished is in the garden; what isn't goes on, or
/// waits, or isn't needed. None of them is a failure, so nothing says so.
class _Ends extends ConsumerWidget {
  final MonthPlans m;
  final DateTime month;
  const _Ends(this.m, this.month);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), said = ref.watch(monthNotesProvider).of(m.month);
    final name = _name(context, month), next = _name(context, DateTime(month.year, month.month + 1));
    final going = [...m.held, ...m.set], asks = going.where((p) => !said.containsKey(p.id)).length;
    void say(Plan p, MonthSaid what) {
      HapticFeedback.selectionClick();
      final plans = ref.read(plansProvider.notifier), notes = ref.read(monthNotesProvider.notifier);
      notes.say(m.month, p.id, what);
      if (what == MonthSaid.waits) plans.rest(p.id);
      if (what == MonthSaid.left) plans.letGo(p.id);
      offerUndo(ScaffoldMessenger.of(context), l10n, l10n.fmt('mgSaid${switch (what) { MonthSaid.goesOn => 'On', MonthSaid.waits => 'Waits', MonthSaid.left => 'Left' }}', {'m': next}, her: her), () {
        plans.put(p);
        notes.say(m.month, p.id, null);
      });
    }

    Widget one(Plan p) {
      final n = p.doneIn(m.month), now = said[p.id], grew = n == 0 ? l10n.get('mgStill') : l10n.fmt('mgGrew', {'s': stepsWord(l10n, n), 'm': name});
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        _Came(
          SizedBox(width: 104, height: 112, child: Center(child: Pot(clay: PlanSide.of(p.side).clay, growth: p.growth, size: const Size(96, 110), wide: 52))),
          p.title,
          switch (now) {
            null => grew,
            MonthSaid.goesOn => l10n.fmt('mgSaidOn', {'m': next}, her: her),
            MonthSaid.waits => l10n.get('mgSaidWaits'),
            MonthSaid.left => l10n.get('mgSaidLeft', her: her),
          },
          onTap: () => openPlan(context, ref, p.id),
        ),
        if (now == null) ...[
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: [
              InkWord(l10n.get('mgGoesOn'), on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => say(p, MonthSaid.goesOn)),
              const SizedBox(width: 14),
              InkWord(l10n.get('mgWaits'), onTap: () => say(p, MonthSaid.waits)),
              const SizedBox(width: 14),
              InkWord(l10n.get('mgLeave', her: her), patch: const Color(0xFF9A8FCB), onTap: () => say(p, MonthSaid.left)),
            ]),
          ),
        ],
      ]);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Handwritten(l10n.fmt(asks == 0 ? 'mgClosed' : 'mgEnds', {'m': name}, her: her), key: ValueKey(asks == 0), color: context.coachInk, size: 23),
      const SizedBox(height: 10),
      ..._apart([..._trees(context, ref, m.finished), for (final p in going) one(p)]),
      if (asks > 0) Padding(padding: const EdgeInsets.only(top: 6), child: Text(l10n.get('mgIfLeft', her: her), textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: context.pencil))),
    ]);
  }
}

/// A month that's gone: what grew in it.
class _Gone extends ConsumerWidget {
  final MonthPlans m;
  final DateTime month;
  const _Gone(this.m, this.month);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), name = _name(context, month);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.fmt('mgGone', {'m': name}), style: penStyle(context, 22)),
      const SizedBox(height: 8),
      ..._apart([
        ..._trees(context, ref, m.finished),
        for (final p in m.held)
          _Came(SizedBox(width: 104, height: 96, child: Center(child: Pot(clay: PlanSide.of(p.side).clay, growth: p.growth, size: const Size(84, 94), wide: 44))), p.title, l10n.fmt('mgGrewDone', {'s': stepsWord(l10n, p.doneIn(m.month)), 'm': name}), onTap: () => openPlan(context, ref, p.id)),
      ]),
    ]);
  }
}

/// Pots side by side on a sill of wood.
class Sill extends StatelessWidget {
  final List<({Color clay, double? growth})> pots;
  final ValueChanged<int>? onTap;
  const Sill(this.pots, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final high = pots.any((p) => p.growth != null) ? 142.0 : 84.0;
    return SizedBox(
      height: high,
      child: Stack(children: [
        Positioned(left: 10, right: 10, bottom: 2, height: 11, child: CustomPaint(painter: CrayonDrawing((c, s) => drawBoard(c, Offset.zero & s)))),
        Positioned.fill(
          bottom: 10,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (final (i, p) in pots.indexed)
              Expanded(child: Center(child: GestureDetector(behavior: HitTestBehavior.opaque, excludeFromSemantics: true, onTap: onTap == null ? null : () => onTap!(i), child: Pot(clay: p.clay, growth: p.growth, size: Size(96, high - 10), wide: 66)))),
          ]),
        ),
      ]),
    );
  }
}
