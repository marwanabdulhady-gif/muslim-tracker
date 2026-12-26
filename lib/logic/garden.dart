import 'package:flutter/foundation.dart' show listEquals;

import 'small_step.dart' show GardenTree;

/// One day in the garden.
///
/// Grown from Forest's idea, without its punishment: a day that was missed is
/// an empty bed, never a dead tree, and nothing that grew is taken away.
enum GardenPlotState { full, light, empty }

class GardenPlotData {
  final DateTime day;
  final GardenPlotState state;

  /// How much of the day was done, 0 to 1.
  final double growth;
  const GardenPlotData(this.day, this.state, [this.growth = 0]);

  bool get grown => state == GardenPlotState.full || state == GardenPlotState.light;
}

/// The day's own plant, from a seed to a palm with its dates.
enum PlantStage {
  seed('plantSeed'),
  shoot('plantShoot'),
  sprout('plantSprout'),
  palm('plantPalm'),
  fruit('plantFruit');

  final String line; // l10n key
  const PlantStage(this.line);

  static PlantStage of(double growth) => switch (growth) {
        <= 0 => seed,
        < 0.2 => shoot,
        < 0.5 => sprout,
        < 1 => palm,
        _ => fruit,
      };
}

/// The beds of the last [days] days, oldest first: half a day or more is
/// full, anything at all is light, and nothing is an empty bed.
///
/// A day [rested] from prayer with nothing on its page still gets its small
/// plant, so it looks like anyone's light day and says nothing about why.
List<GardenPlotData> buildGarden({
  required DateTime today,
  required Map<DateTime, double> progressByDay,
  int days = 28,
  bool Function(DateTime day)? rested,
}) {
  final last = DateTime(today.year, today.month, today.day);
  return [
    for (var i = days - 1; i >= 0; i--) _plot(DateTime(last.year, last.month, last.day - i), progressByDay, rested),
  ];
}

const _restGrowth = 0.25;

GardenPlotData _plot(DateTime day, Map<DateTime, double> progress, bool Function(DateTime)? rested) {
  final p = progress[day] ?? 0;
  if (p >= 0.5) return GardenPlotData(day, GardenPlotState.full, p);
  if (p > 0) return GardenPlotData(day, GardenPlotState.light, p);
  if (rested?.call(day) ?? false) return GardenPlotData(day, GardenPlotState.light, _restGrowth);
  return GardenPlotData(day, GardenPlotState.empty);
}

/// As much of the garden as shows from the room's window: the last week's
/// beds, today's the nearest, and the newest of the trees that stay.
class GardenGlimpse {
  final List<double?> week; // how far each day grew, today last; null is an empty bed
  final List<GardenTree> trees;
  const GardenGlimpse({this.week = const [], this.trees = const []});

  factory GardenGlimpse.of(List<GardenPlotData> plots, List<GardenTree> trees) => GardenGlimpse(
        week: [for (final p in plots.length > 7 ? plots.sublist(plots.length - 7) : plots) p.grown ? p.growth : null],
        trees: trees.length > 3 ? trees.sublist(trees.length - 3) : trees,
      );

  @override
  bool operator ==(Object other) => other is GardenGlimpse && listEquals(other.week, week) && listEquals(other.trees, trees);

  @override
  int get hashCode => Object.hash(Object.hashAll(week), Object.hashAll(trees));
}
