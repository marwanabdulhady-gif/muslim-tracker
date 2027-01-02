import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/gentle_words.dart';
import '../l10n/app_localizations.dart';
import '../logic/prayer_schedule.dart' show timeProvider;
import '../logic/farm.dart';
import '../logic/rest_plant.dart';
import '../logic/small_step.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/garden_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/garden/garden_card.dart';
import '../widgets/garden/garden_scene.dart';
import '../widgets/garden/plan_plants.dart' show Pot;
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/garden_plants.dart';
import '../widgets/illustrations/room.dart' show FarmThingPainter;
import '../widgets/journal/paper.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/ui/paper_button.dart';
import '../widgets/ui/picture_card.dart';
import '../widgets/ui/quote_card.dart';
import '../widgets/ui/undo.dart';

/// The plant of rest: a leaf for each ten minutes the phone was put down.
class RestPot extends ConsumerWidget {
  const RestPot({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), p = context.palette, plant = ref.watch(restPlantProvider);
    // Just full grown, it still stands there with its flower.
    final now = plant.now == 0 ? RestPlant.full : plant.now, grown = plant.now == 0 ? plant.grown - 1 : plant.grown;
    return MergeSemantics(
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        Pot(clay: RestPlant.clay, growth: RestPlant.growthOf(now), size: const Size(74, 92), wide: 42),
        const SizedBox(width: 14),
        Flexible(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.get('restPlant'), style: context.text.titleLarge?.copyWith(color: p.ink)),
            const SizedBox(height: 2),
            Text(l10n.get('restPlantLine'), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4)),
            Text(
              [l10n.fmt('restPlantOne', {'n': '$now', 'g': '${RestPlant.full}'}), if (grown > 0) l10n.fmt('restPlantGrown', {'n': '$grown'})].join('، '),
              style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// «مزرعتك»: what the days have grown, the small step under way, and the
/// trees of the steps that are finished.
class GardenScreen extends ConsumerStatefulWidget {
  /// A tree that has just gone in; the page then opens on it.
  final StepKind? planted;

  /// Came out through the window of the room that is the app's home.
  final bool fromRoom;
  const GardenScreen({super.key, this.planted, this.fromRoom = false});

  static Future<void> open(BuildContext context, {StepKind? planted, bool fromRoom = false}) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => GardenScreen(planted: planted, fromRoom: fromRoom)));

  @override
  ConsumerState<GardenScreen> createState() => _GardenScreenState();
}

class _GardenScreenState extends ConsumerState<GardenScreen> {
  late StepKind? _planted = widget.planted;
  bool _choosing = false;

  // with nothing under way, what there is to choose from is in sight
  late final _scroll = ScrollController(initialScrollOffset: widget.planted == null && !widget.fromRoom && ref.read(smallStepsProvider).now == null ? GardenScene.heightFor(MediaQuery.sizeOf(context).width) - 40 : 0);

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _begin(StepKind k) {
    HapticFeedback.selectionClick();
    final notifier = ref.read(smallStepsProvider.notifier), was = ref.read(smallStepsProvider), l10n = AppLocalizations.of(context);
    notifier.put(was.begin(k, ref.read(timeProvider)));
    if (was.now != null) offerUndo(ScaffoldMessenger.of(context), l10n, l10n.get('stepChanged'), () => notifier.put(was));
    setState(() {
      _planted = null;
      _choosing = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    final her = ref.watch(speaksToHerProvider), steps = ref.watch(smallStepsProvider);
    final planTrees = ref.watch(planTreesProvider);
    Text line(String text) => Text(text, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5));
    Text head(String key) => Text(l10n.get(key, her: her), textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: p.ink));

    final justPlanted = _planted != null && steps.now == null && steps.planted.isNotEmpty;
    return Scaffold(
      appBar: widget.fromRoom
          ? AppBar(
              automaticallyImplyLeading: false,
              title: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Flexible(flex: 3, child: FittedBox(fit: BoxFit.scaleDown, child: PaperButton(label: l10n.get('roomBack', her: her), onTap: () => Navigator.of(context).pop()))),
                const SizedBox(width: 12),
                Flexible(
                  flex: 2,
                  child: FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerEnd, child: Text(l10n.get('gardenTitle'), style: context.text.titleLarge?.copyWith(color: p.ink))),
                ),
              ]),
            )
          : AppBar(title: Text(l10n.get('gardenTitle'))),
      body: Airy(child: SingleChildScrollView(
        controller: _scroll,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (!justPlanted) const GardenScene(),
          PaperBackground(
          kind: PaperKind.ruled,
          margin: false,
          child: Container(
            constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height),
            padding: const EdgeInsets.fromLTRB(AppSpace.page, 12, AppSpace.page, 60),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (justPlanted)
                ..._justPlanted(_planted!, steps, line)
              else ...[
                Text(gardenCount(l10n, ref.watch(gardenProvider)), textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: p.ink)),
                const SizedBox(height: 4),
                line(l10n.get('gardenHint')),
                if (ref.watch(restPlantProvider).leaves > 0) ...[const SizedBox(height: 26), const RestPot()],
                const SizedBox(height: 30),
                head('stepTitle'),
                const SizedBox(height: 12),
                if (steps.now != null && !_choosing) ..._underWay(steps, line) else ..._choices(steps, line),
              ],
              if (steps.planted.isNotEmpty || planTrees.isNotEmpty) ...[
                const SizedBox(height: 34),
                head('gardenTrees'),
                const SizedBox(height: 12),
                Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 14, children: [
                  for (final (i, (kind, goal)) in steps.planted.indexed)
                    SizedBox(
                      width: 100,
                      child: Column(children: [
                        Illustration(painter: gardenTreePainter(steps.treeAt(i)), color: gardenColor, size: 84, period: const Duration(seconds: 6)),
                        const SizedBox(height: 6),
                        Text(l10n.get('step_${kind.name}'), textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.25)),
                        Text(l10n.fmt(goal > 10 ? 'stepDaysMany' : 'stepDays', {'n': '$goal'}), style: context.text.labelMedium?.copyWith(color: p.muted)),
                      ]),
                    ),
                  // and the plans that were finished
                  for (final (plan, tree) in planTrees)
                    SizedBox(
                      width: 100,
                      child: Column(children: [
                        Illustration(painter: gardenTreePainter(tree), color: gardenColor, size: 84, period: const Duration(seconds: 6)),
                        const SizedBox(height: 6),
                        Text(plan.title, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.25)),
                      ]),
                    ),
                ]),
              ],
              const SizedBox(height: 34),
              Text(l10n.get('gardenNote'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
            ]),
          ),
        ),
        ]),
      )),
    );
  }

  List<Widget> _underWay(SmallSteps steps, Text Function(String) line) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider);
    return [
      StepStrip(onPlanted: (k) => setState(() => _planted = k)),
      const SizedBox(height: 10),
      line(l10n.get('stepNoReset')),
      const SizedBox(height: 14),
      Center(
        child: PaperButton(label: l10n.get('stepChange', her: her), color: context.palette.muted, onTap: () => setState(() => _choosing = true)),
      ),
    ];
  }

  List<Widget> _choices(SmallSteps steps, Text Function(String) line) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider);
    return [
      line(l10n.get('stepLine', her: her)),
      const SizedBox(height: 14),
      PicturePairs([
        for (final k in ref.watch(stepChoicesProvider))
          PictureCard(
            look: stepLook(k, her),
            seed: k.index,
            size: 84,
            label: l10n.get('step_${k.name}'),
            line: _then(l10n, k, _days(l10n, steps.now?.kind == k ? steps.now!.goal : steps.sizeFor(k))),
            on: steps.now?.kind == k,
            // the one under way goes on from where it is
            onTap: () => steps.now?.kind == k ? setState(() => _choosing = false) : _begin(k),
          ),
      ]),
      if (steps.now != null) ...[
        const SizedBox(height: 14),
        Center(
          child: PaperButton(
            label: l10n.get('stepLeave', her: her),
            color: context.palette.muted,
            onTap: () {
              final notifier = ref.read(smallStepsProvider.notifier);
              notifier.put(steps.leave());
              setState(() => _choosing = false);
              offerUndo(ScaffoldMessenger.of(context), l10n, l10n.get('stepLeft'), () => notifier.put(steps));
            },
          ),
        ),
      ],
    ];
  }

  List<Widget> _justPlanted(StepKind kind, SmallSteps steps, Text Function(String) line) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), i = steps.planted.length - 1, next = steps.sizeFor(kind);
    return [
      Row(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
        const CoachPicture(CoachScene.hello, size: 160, doing: CoachMood.pour),
        Illustration(painter: gardenTreePainter(steps.treeAt(i)), color: gardenColor, size: 160, period: const Duration(seconds: 6)),
      ]),
      const SizedBox(height: 12),
      Text(l10n.get('tree_${steps.treeAt(i).name}'), textAlign: TextAlign.center, style: bigTitle(context)),
      const SizedBox(height: 6),
      line(l10n.get('treeStays')),
      // and what came to the house with it
      if (Farm.broughtBy(steps, i) case final thing?) ...[
        const SizedBox(height: 14),
        Center(child: SizedBox(width: 128, height: 92, child: CustomPaint(painter: FarmThingPainter(thing, pencil: false)))),
        const SizedBox(height: 4),
        Text(l10n.get('farmCame_${thing.name}'), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: context.palette.ink, height: 1.4)),
      ],
      const SizedBox(height: 18),
      QuoteCard(stepWords[i % stepWords.length], color: gardenColor, lang: ref.watch(localeProvider).languageCode),
      const SizedBox(height: 24),
      if (ref.watch(stepChoicesProvider).contains(kind)) ...[
        Center(child: PaperButton(label: '${l10n.get('stepAgain', her: her)}: ${_days(l10n, next)}', color: gardenColor, filled: true, onTap: () => _begin(kind))),
        const SizedBox(height: 10),
      ],
      Center(child: PaperButton(label: l10n.get('stepOther', her: her), color: gardenColor, onTap: () => setState(() => _planted = null))),
      const SizedBox(height: 10),
      Center(child: PaperButton(label: l10n.get('stepEnough'), color: context.palette.muted, onTap: () => Navigator.of(context).pop())),
    ];
  }

  /// The days of a step, and what it will bring, if it brings anything.
  String _then(AppLocalizations l10n, StepKind k, String days) {
    final next = k.brings ? ref.watch(farmProvider)?.next : null;
    return next == null ? days : l10n.fmt('farmThen_${next.name}', {'days': days});
  }

  static String _days(AppLocalizations l10n, int n) => l10n.fmt(n > 10 ? 'stepDaysMany' : 'stepDays', {'n': '$n'});
}
