import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../data/docs/library.dart';
import '../../data/docs/plans.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/month_page.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/garden_provider.dart';
import '../../screens/plan_screens.dart';
import '../../screens/room_home.dart' show RoomHome, roomPageProvider;
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../garden/plan_plants.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../room/notebook.dart';
import '../room/page_marks.dart';
import '../ui/crayon.dart';
import '../ui/inputs.dart';
import '../ui/motion.dart';
import '../ui/undo.dart';
import 'things_shelf.dart';
import 'what_for.dart';

/// Opens a plan's papers: on the desk's own page when the notebook is under
/// [context], on a page of its own anywhere else.
void openPlan(BuildContext context, WidgetRef ref, String id) {
  if (context.findAncestorWidgetOfExactType<RoomHome>() == null) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PlanScreen(id)));
    return;
  }
  ref.read(planOpenProvider.notifier).state = id;
  ref.read(roomPageProvider.notifier).state = 'plans';
}

/// Ticks a plan's step today, and on today's list too if it's there.
void tickStep(WidgetRef ref, String planId, PlanStep step) {
  HapticFeedback.selectionClick();
  if (!step.done) PaperSounds.play(PaperSound.check);
  final now = ref.read(timeProvider), day = ref.read(dailyEntryProvider);
  final open = DateUtils.isSameDay(ref.read(currentDateProvider), now);
  ref.read(plansProvider.notifier).setDone(planId, step.id, !step.done, day: dayKey(now));
  if (open && step.sentOn.isNotEmpty && day.roleSpecificTasks.containsKey(step.text)) {
    ref.read(dailyEntryProvider.notifier).updateRoleTask(step.text, !step.done);
  }
}

/// Takes a plan in hand. With two there already, asks which of them waits.
Future<bool> plantPlan(BuildContext context, WidgetRef ref, String id) async {
  final plans = ref.read(plansProvider.notifier), today = dayKey(ref.read(timeProvider));
  if (!plans.hold(id, today)) {
    final held = [for (final p in ref.read(plansProvider)) if (p.inHand) p];
    final rests = await showSlip<String>(context, (sheet) {
      final l10n = AppLocalizations.of(sheet), her = ref.read(speaksToHerProvider);
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.get('ppWhich', her: her), style: penStyle(sheet, 25)),
        const SizedBox(height: 6),
        Text(l10n.get('ppWhichLine'), style: sheet.text.bodyMedium?.copyWith(color: sheet.pencil)),
        const SizedBox(height: 18),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (final p in held)
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                child: TapScale(
                  onTap: () => Navigator.of(sheet).pop(p.id),
                  child: Column(children: [
                    Pot(clay: PlanSide.of(p.side).clay, growth: p.growth, size: const Size(104, 122), wide: 56),
                    const SizedBox(height: 6),
                    Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: penStyle(sheet, 20)),
                  ]),
                ),
              ),
            ),
        ]),
      ]);
    });
    if (rests == null) return false;
    plans.rest(rests);
    plans.hold(id, today);
  }
  HapticFeedback.mediumImpact();
  PaperSounds.play(PaperSound.check);
  return true;
}

/// «خططي» on the desk: everything, one plan, or the drawer.
class PlansPage extends ConsumerWidget {
  const PlansPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(planOpenProvider);
    void to(String? id) => ref.read(planOpenProvider.notifier).state = id;
    // another paper starts at its own top, wherever the last one was left
    ref.listen(planOpenProvider, (was, now) {
      final at = Scrollable.maybeOf(context)?.position;
      if (at != null && at.pixels > at.minScrollExtent) at.jumpTo(at.minScrollExtent);
    });
    final known = open == null || open == 'drawer' || ref.watch(plansProvider.select((all) => all.any((p) => p.id == open)));
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: switch (known ? open : null) {
        null => PlansHome(onPlan: to, onDrawer: () => to('drawer')),
        'drawer' => DrawerPapers(onAll: () => to(null), onPlan: to),
        final id => PlanPapers(id, key: ValueKey(id), onAll: () => to(null)),
      },
    );
  }
}

/// What's in hand, what waits for its time, and the drawer.
class PlansHome extends ConsumerWidget {
  final ValueChanged<String> onPlan;
  final VoidCallback onDrawer;
  const PlansHome({super.key, required this.onPlan, required this.onDrawer});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), plans = ref.watch(plansProvider);
    final held = [for (final p in plans) if (p.inHand) p], waiting = [for (final p in plans) if (p.waiting) p];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      PenHead(l10n.get('ppHand')),
      const SizedBox(height: 6),
      if (held.isEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(l10n.get(plans.isEmpty ? 'plNone' : 'ppNoHand', her: her), style: context.text.bodyLarge?.copyWith(color: context.pencil, height: 1.5))),
      for (final p in held)
        Semantics(
          container: true,
          button: true,
          child: TapScale(
            onTap: () => onPlan(p.id),
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Pot(clay: PlanSide.of(p.side).clay, growth: p.growth, size: const Size(74, 88), wide: 42),
                const SizedBox(width: 12),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(p.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: penStyle(context, 22)),
                      const SizedBox(height: 5),
                      Text(p.next == null ? l10n.get('mgFirstStep') : l10n.fmt('plNext', {'t': p.next!.text}), maxLines: 3, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.4)),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ),
      const SizedBox(height: 12),
      if (waiting.isNotEmpty) ...[PenHead(l10n.get('ppWait')), const SizedBox(height: 8)],
      PacketRow([
        for (final p in waiting) (name: p.title, color: PlanSide.of(p.side).color, fresh: false, onTap: () => onPlan(p.id)),
        (name: l10n.get('plNew'), color: emptyClay, fresh: true, onTap: () => openPlanMaker(context)),
      ]),
      if (plans.any((p) => p.inDrawer)) ...[
        const SizedBox(height: 26),
        Semantics(container: true, button: true, child: TapScale(onTap: onDrawer, child: ShutDrawer(l10n.get('ppDrawer')))),
      ],
    ]);
  }
}

typedef Packet = ({String name, Color color, bool fresh, VoidCallback onTap});

/// Packets side by side, as many to a row as fit.
class PacketRow extends StatelessWidget {
  final List<Packet> packets;
  const PacketRow(this.packets, {super.key});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final n = ((box.maxWidth + 3) / (SeedPacket.size.width + 3)).floor().clamp(1, 5), gap = n < 2 ? 0.0 : ((box.maxWidth - n * SeedPacket.size.width) / (n - 1)).clamp(0.0, 26.0);
        return Wrap(spacing: gap, runSpacing: 14, children: [
          for (final p in packets) Semantics(container: true, button: true, label: p.name, excludeSemantics: true, child: TapScale(onTap: p.onTap, child: SeedPacket(p.name, p.color, fresh: p.fresh))),
        ]);
      });
}

/// "23 March", with the same digits as the rest of the app.
String planDay(BuildContext context, DateTime d) => '${d.day} ${DateFormat.MMMM(Localizations.localeOf(context).languageCode).format(d)}';

/// The papers of one plan: its plant, its stages and steps, and its things.
class PlanPapers extends ConsumerStatefulWidget {
  final String id;

  /// Back to all of them; null where the page has a way back of its own.
  final VoidCallback? onAll;

  /// Its name isn't written here when the page has it at its top.
  final bool named;
  const PlanPapers(this.id, {super.key, this.onAll, this.named = true});

  @override
  ConsumerState<PlanPapers> createState() => _PlanPapersState();
}

class _PlanPapersState extends ConsumerState<PlanPapers> {
  final _turned = <String>{}; // stages opened or folded by hand

  PlansNotifier get _plans => ref.read(plansProvider.notifier);

  void _menu(Plan plan, String what) {
    final l10n = AppLocalizations.of(context), messenger = ScaffoldMessenger.of(context);
    switch (what) {
      case 'rest':
        _plans.rest(plan.id);
        offerUndo(messenger, l10n, l10n.get('mgSaidWaits'), () => _plans.put(plan));
      case 'drawer':
        _plans.letGo(plan.id);
        offerUndo(messenger, l10n, l10n.get('mgSaidLeft', her: ref.read(speaksToHerProvider)), () => _plans.put(plan));
      case 'delete':
        _delete(plan);
    }
  }

  Future<void> _delete(Plan plan) async {
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.get('plDelete')),
        content: Text([l10n.get('plDeleteSub'), if (plan.hasTree) l10n.get('ppDeleteTree')].join(' ')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('delete'))),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final plans = _plans;
    widget.onAll == null ? Navigator.of(context).pop() : widget.onAll!();
    plans.remove(plan.id);
  }

  Future<void> _takeBack(Plan plan) async {
    final l10n = AppLocalizations.of(context), messenger = ScaffoldMessenger.of(context);
    _plans.takeOut(plan.id);
    if (!await plantPlan(context, ref, plan.id) && mounted) messenger.showSnackBar(SnackBar(content: Text(l10n.get('ppBackWait'))));
  }

  Future<void> _pickSide(Plan plan) => showSlip<void>(context, (sheet) {
        final l10n = AppLocalizations.of(sheet);
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get('ppSideAsk', her: ref.read(speaksToHerProvider)), style: penStyle(sheet, 25)),
          const SizedBox(height: 20),
          SideTabs(
            on: PlanSide.of(plan.side),
            onPick: (s) {
              HapticFeedback.selectionClick();
              PaperSounds.play(PaperSound.rustle);
              _plans.setSide(plan.id, s.name);
              Navigator.of(sheet).pop();
            },
          ),
          const SizedBox(height: 10),
        ]);
      });

  /// When it should be over, or when it was.
  String _when(Plan plan, AppLocalizations l10n, bool her) {
    final over = plan.hasTree ? DateTime.tryParse(plan.finishedOn) : null;
    if (over != null) return l10n.fmt('ppDoneIn', {'m': DateFormat.MMMM(Localizations.localeOf(context).languageCode).format(over)});
    if (plan.inDrawer) return plan.away == PlanAway.left ? l10n.get('ppLeft', her: her) : '';
    return plan.due == null ? l10n.get('ppSlow', her: her) : l10n.fmt('plUntil', {'d': planDay(context, plan.due!)});
  }

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(plansProvider).where((p) => p.id == widget.id).firstOrNull;
    if (plan == null) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), today = dayKey(ref.watch(timeProvider));
    final side = PlanSide.of(plan.side), next = plan.next;
    final tree = ref.watch(planTreesProvider).where((t) => t.$1.id == plan.id).firstOrNull?.$2;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (widget.onAll != null) Align(alignment: AlignmentDirectional.centerStart, child: InkWord(l10n.get('ppAll'), small: true, patch: const Color(0xFF6BAA8A), onTap: widget.onAll!)),
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        if (plan.inDrawer && tree != null) PlantedTree(tree, size: const Size(100, 112)) else Pot(clay: side.clay, growth: plan.waiting && plan.doneCount == 0 ? null : plan.growth, size: const Size(100, 122), wide: 58),
        const SizedBox(width: 12),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              if (widget.named) ...[Text(plan.title, maxLines: 4, style: penStyle(context, plan.title.length > 22 ? 24 : 29)), const SizedBox(height: 10)],
              Wrap(spacing: 10, runSpacing: 16, crossAxisAlignment: WrapCrossAlignment.center, children: [
                Semantics(
                  container: true,
                  button: true,
                  child: TapScale(
                    onTap: () => _pickSide(plan),
                    child: CustomPaint(
                      painter: TabPaper(Color.lerp(side.color, const Color(0xFFFFF8E6), 0.15)!, true),
                      child: Padding(padding: const EdgeInsets.fromLTRB(11, 7, 11, 5), child: Text(side.label(l10n), style: context.text.labelLarge?.copyWith(color: const Color(0xFF2A3350)))),
                    ),
                  ),
                ),
                Text(_when(plan, l10n, her), style: context.text.bodyMedium?.copyWith(color: context.pencil)),
              ]),
            ]),
          ),
        ),
        PopupMenuButton<String>(
          tooltip: l10n.get('ppMore'),
          icon: Doodle(Icons.more_vert_rounded, color: context.pencil),
          onSelected: (v) => _menu(plan, v),
          itemBuilder: (_) => [
            if (plan.inHand) PopupMenuItem(value: 'rest', child: Text(l10n.get('ppToWait'))),
            if (!plan.inDrawer) PopupMenuItem(value: 'drawer', child: Text(l10n.get('ppToDrawer', her: her))),
            PopupMenuItem(value: 'delete', child: Text(l10n.get('delete'))),
          ],
        ),
      ]),
      const SizedBox(height: 8),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: plan.inDrawer
            ? InkWord(l10n.get('ppBack'), color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => _takeBack(plan))
            : plan.waiting
                ? InkWord(l10n.get('ppPlant'), on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => plantPlan(context, ref, plan.id))
                : const SizedBox.shrink(),
      ),
      const SizedBox(height: 10),
      for (final g in plan.stages) ..._stage(plan, g, next, today),
      const SizedBox(height: 16),
      PlanThings(plan),
    ]);
  }

  List<Widget> _stage(Plan plan, PlanStage g, PlanStep? next, String today) {
    final l10n = AppLocalizations.of(context), now = next != null && g.steps.contains(next);
    final open = (now || (next == null && !plan.inDrawer && g == plan.stages.last)) != _turned.contains(g.id);
    return [
      Semantics(
        container: true,
        button: true,
        expanded: open,
        child: InkWell(
          onTap: () => setState(() => _turned.contains(g.id) ? _turned.remove(g.id) : _turned.add(g.id)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Row(children: [
              Flexible(
                child: CustomPaint(
                  painter: now ? SwashPainter(const Color(0x55E9A93C), seed: 5, rtl: l10n.isRtl) : null,
                  child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2), child: Text(g.title, style: penStyle(context, 20, color: now ? null : context.pencil))),
                ),
              ),
              if (g.due != null && !g.done && !plan.inDrawer) Padding(padding: const EdgeInsetsDirectional.only(start: 6), child: Text(l10n.fmt('plUntil', {'d': planDay(context, g.due!)}), style: context.text.bodySmall?.copyWith(color: context.pencil))),
              const Spacer(),
              if (g.done) SketchCheckbox(checked: true, color: context.coachInk, boxColor: Colors.transparent, size: 22) else Icon(open ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded, color: context.pencil, size: 24),
            ]),
          ),
        ),
      ),
      if (open) ...[
        for (final s in g.steps) _step(plan, s, s.id == next?.id, today),
        if (!plan.inDrawer) Padding(padding: const EdgeInsetsDirectional.only(start: 10, top: 2, bottom: 8), child: AddItemField(hint: l10n.get('plAddStep'), color: context.coachInk, onSubmitted: (t) => _plans.addStep(plan.id, g.id, t))),
      ],
    ];
  }

  Widget _step(Plan plan, PlanStep s, bool next, String today) {
    final l10n = AppLocalizations.of(context);
    return Dismissible(
      key: ValueKey('${s.id} ${s.text}'),
      onDismissed: (_) {
        _plans.removeStep(plan.id, s.id);
        offerUndo(ScaffoldMessenger.of(context), l10n, l10n.get('ppStepGone'), () => _plans.put(plan));
      },
      background: Container(alignment: AlignmentDirectional.centerStart, padding: const EdgeInsets.symmetric(horizontal: 18), child: Doodle(Icons.delete_outline_rounded, color: context.palette.margin)),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Semantics(
            container: true,
            button: true,
            checked: s.done,
            child: TapScale(
              scale: 0.98,
              onTap: () => tickStep(ref, plan.id, s),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(children: [
                  SketchCheckbox(checked: s.done, color: context.coachInk, boxColor: context.myInk, size: 22, seed: s.id.hashCode % 9),
                  const SizedBox(width: 10),
                  Expanded(child: Text(s.text, style: context.text.titleMedium?.copyWith(color: s.done ? context.pencil : context.myInk, height: 1.35, fontWeight: next ? FontWeight.w700 : FontWeight.w500))),
                ]),
              ),
            ),
          ),
          // only the next step offers itself, so there is one thing to do
          if (next && !plan.inDrawer)
            Padding(
              padding: const EdgeInsetsDirectional.only(start: 24),
              child: plan.inHand
                  ? Padding(padding: const EdgeInsetsDirectional.only(start: 9, bottom: 6), child: Text(l10n.get('ppOnDay', her: ref.watch(speaksToHerProvider)), style: context.text.bodyMedium?.copyWith(color: context.coachInk)))
                  : s.sentOn == today
                      ? Padding(padding: const EdgeInsetsDirectional.only(start: 9, bottom: 6), child: Text(l10n.get('plOnToday'), style: context.text.bodyMedium?.copyWith(color: context.coachInk)))
                      : InkWord(
                          l10n.get('plToday'),
                          small: true,
                          color: context.coachInk,
                          patch: const Color(0xFF6BAA8A),
                          onTap: () {
                            if (!sendStepToToday(ref, plan.id, s.id)) return;
                            PaperSounds.play(PaperSound.check);
                            ScaffoldMessenger.of(context)
                              ..hideCurrentSnackBar()
                              ..showSnackBar(SnackBar(content: Text(l10n.get('plSentToday'))));
                          },
                        ),
            ),
        ]),
      ),
    );
  }
}

/// The drawer, open: what was finished, kept as it was.
class DrawerPapers extends ConsumerWidget {
  final VoidCallback? onAll;
  final ValueChanged<String> onPlan;
  const DrawerPapers({super.key, this.onAll, required this.onPlan});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), lang = Localizations.localeOf(context).languageCode;
    final away = [for (final p in ref.watch(plansProvider)) if (p.inDrawer) p]..sort((a, b) => a.finishedOn.compareTo(b.finishedOn));
    final read = [for (final b in ref.watch(libraryProvider)) if (b.finished) b];
    String note(Plan p) {
      if (p.away == PlanAway.left) return l10n.get('ppLeft', her: her);
      final day = DateTime.tryParse(p.finishedOn);
      return day == null ? '' : DateFormat.MMMM(lang).format(day);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (onAll != null) ...[
        Align(alignment: AlignmentDirectional.centerStart, child: InkWord(l10n.get('ppAll'), small: true, patch: const Color(0xFF6BAA8A), onTap: onAll!)),
        const SizedBox(height: 8),
        Text(l10n.get('ppDrawer'), style: penStyle(context, 28)),
        const SizedBox(height: 6),
      ],
      Text(l10n.get(away.isEmpty ? 'ppDrawerNone' : 'ppDrawerLine', her: her), style: context.text.bodyMedium?.copyWith(color: context.pencil)),
      const SizedBox(height: 20),
      if (away.isNotEmpty) OpenDrawer(l10n.get('ppDrawerShort'), [for (final p in away) (title: p.title, note: note(p), color: PlanSide.of(p.side).color, onTap: () => onPlan(p.id))]),
      if (read.isNotEmpty) ...[
        const SizedBox(height: 30),
        PenHead(l10n.get('ppBooks', her: her)),
        const SizedBox(height: 2),
        ThingsShelf(read, high: 96),
      ],
    ]);
  }
}

/// On the day's page: one small step from each plan in hand. Left undone, it's
/// the same line tomorrow; they never pile up.
class DaySteps extends ConsumerWidget {
  const DaySteps({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(timeProvider), today = dayKey(now);
    if (!DateUtils.isSameDay(ref.watch(currentDateProvider), now)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final rows = [
      for (final p in ref.watch(plansProvider))
        // one finished today stays to the day's end
        if (p.heldFrom.isNotEmpty && (p.inHand || p.finishedOn == today))
          if (p.stepFor(today) case final s?) (p, s),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    final grew = rows.where((r) => r.$2.done).lastOrNull?.$1;
    return Padding(
      padding: const EdgeInsetsDirectional.only(top: 8, start: 2, end: 4),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (p, s) in rows)
          Row(children: [
            Expanded(
              child: Semantics(
                container: true,
                button: true,
                checked: s.done,
                child: TapScale(
                  scale: 0.98,
                  onTap: () => tickStep(ref, p.id, s),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 50),
                    child: Row(children: [
                      Padding(padding: const EdgeInsets.all(8), child: SketchCheckbox(checked: s.done, color: context.coachInk, boxColor: context.myInk, size: 24, seed: p.id.hashCode % 9)),
                      const SizedBox(width: 2),
                      Expanded(child: Text(s.text, maxLines: 2, overflow: TextOverflow.ellipsis, style: penStyle(context, 20, color: s.done ? context.pencil : null, weight: FontWeight.w400))),
                    ]),
                  ),
                ),
              ),
            ),
            Semantics(
              container: true,
              button: true,
              label: p.title,
              child: TapScale(onTap: () => openPlan(context, ref, p.id), child: Pot(clay: PlanSide.of(p.side).clay, growth: p.growth, size: const Size(56, 64), wide: 31)),
            ),
          ]),
        if (grew != null) Padding(padding: const EdgeInsets.only(top: 4), child: Handwritten(l10n.fmt(grew.finished ? 'dsDone' : 'dsLeaf', {'t': grew.title}), key: ValueKey('${grew.id} ${grew.doneCount}'), color: context.coachInk, size: 22)),
      ]),
    );
  }
}
