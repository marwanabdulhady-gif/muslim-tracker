import 'package:flutter/foundation.dart' show immutable, listEquals;

import 'garden.dart';
import 'small_step.dart';

/// What a finished step of movement or family brings, in the order it comes:
/// one at a time, and it stays. Steps of worship grow their tree and bring
/// nothing else, so nothing here is a price for them.
enum FarmThing {
  radio,
  hens,
  pots,
  scarecrow,
  bridge,
  goat,
  hives,
  boat;

  /// It stands in the coach's room; the rest are on the land.
  bool get inRoom => this == radio;
}

/// One day's bed: its week, 3 for this one, its day from Saturday, and how far
/// its plant grew; null is an empty bed.
typedef FarmDay = ({int week, int day, double? grown});

/// The land round the house, as the days and the steps have made it.
@immutable
class Farm {
  static const weeks = 4;
  final List<FarmDay> days;
  final List<GardenTree> trees, plans; // of the finished steps, and of the finished plans
  final int things; // brought so far

  /// A step that brings something can be taken up.
  final bool brings;
  final StepKind? step; // under way
  final int done, goal;
  const Farm({this.days = const [], this.trees = const [], this.plans = const [], this.things = 0, this.brings = false, this.step, this.done = 0, this.goal = 0});

  factory Farm.of({required List<GardenPlotData> plots, required SmallSteps steps, List<GardenTree> plans = const [], int done = 0, bool brings = false}) => Farm(
        days: daysOf(plots),
        trees: [for (var i = 0; i < steps.planted.length; i++) steps.treeAt(i)],
        plans: plans,
        things: steps.planted.where((s) => s.$1.brings).length.clamp(0, FarmThing.values.length),
        brings: brings || (steps.now?.kind.brings ?? false),
        step: steps.now?.kind,
        done: steps.now == null ? 0 : done,
        goal: steps.now?.goal ?? 0,
      );

  /// The next thing, seen in pencil where it will be; null when they are all
  /// here or nothing the user follows brings any.
  FarmThing? get next => brings && things < FarmThing.values.length ? FarmThing.values[things] : null;

  /// What the step under way will bring.
  FarmThing? get coming => step?.brings ?? false ? next : null;
  /// How far the step's own plant is, from a seed in its bed to nearly a tree.
  double get grown => step == null || goal == 0 ? 0 : (done / goal).clamp(0.0, 1.0);
  bool get ready => step != null && done >= goal;
  bool has(FarmThing t) => t.index < things;

  /// What the [i]th finished step brought with its tree, if anything.
  static FarmThing? broughtBy(SmallSteps steps, int i) {
    if (i < 0 || !steps.planted[i].$1.brings) return null;
    final n = steps.planted.take(i).where((s) => s.$1.brings).length;
    return n < FarmThing.values.length ? FarmThing.values[n] : null;
  }

  /// The weeks' rows, from the first day anything was written: what came
  /// before the notebook isn't an empty bed.
  static List<FarmDay> daysOf(List<GardenPlotData> plots) {
    if (plots.isEmpty) return const [];
    final today = plots.last.day, from = plots.indexWhere((p) => p.grown), first = from < 0 ? plots.length - 1 : from;
    int col(DateTime d) => (d.weekday - DateTime.saturday) % 7;
    final start = DateTime(today.year, today.month, today.day - col(today)); // this week's first day
    return [
      for (final p in plots.skip(first))
        if (weeks - 1 + (_days(start, p.day) / 7).floor() case final w when w >= 0) (week: w, day: col(p.day), grown: p.grown ? p.growth : (p.day == today ? 0 : null)),
    ];
  }

  static int _days(DateTime a, DateTime b) => DateTime.utc(b.year, b.month, b.day).difference(DateTime.utc(a.year, a.month, a.day)).inDays;

  @override
  bool operator ==(Object other) => other is Farm && listEquals(other.days, days) && listEquals(other.trees, trees) && listEquals(other.plans, plans) && other.things == things && other.brings == brings && other.step == step && other.done == done && other.goal == goal;

  @override
  int get hashCode => Object.hash(Object.hashAll(days), Object.hashAll(trees), Object.hashAll(plans), things, brings, step, done, goal);
}
