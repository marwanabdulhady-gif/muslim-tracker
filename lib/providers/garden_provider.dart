import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/plans.dart';
import '../logic/day_score.dart';
import '../logic/farm.dart';
import '../logic/garden.dart';
import '../logic/light_day.dart';
import '../logic/prayer_schedule.dart' show timeProvider;
import '../logic/rest_plant.dart';
import '../logic/small_step.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'app_providers.dart';
import 'preferences_provider.dart';
import 'rukhsah_provider.dart';

final _todayProvider = Provider<DateTime>((ref) => ref.watch(timeProvider.select(DateUtils.dateOnly)));

/// Every saved page of this user, the open one as it is on the screen.
final _pagesProvider = Provider<List<DailyEntry>>((ref) {
  final open = ref.watch(dailyEntryProvider);
  return [open, for (final e in HistoryRepo.forRole(ref.watch(userRoleProvider))) if (e.id != open.id) e];
});

/// The last four weeks as a garden, oldest first.
final gardenProvider = Provider<List<GardenPlotData>>((ref) {
  final role = ref.watch(userRoleProvider), habits = role == UserRole.child ? null : ref.watch(habitsProvider);
  final today = ref.watch(_todayProvider), pages = ref.watch(_pagesProvider);
  final rest = ref.watch(restDaysProvider);
  ref.watch(lightDaysProvider); // the score asks for less on a light day
  final progress = <DateTime, double>{};
  for (final e in pages) {
    final day = HistoryRepo.dateOf(e);
    if (day == null || today.difference(day).inDays > 29) continue;
    progress.putIfAbsent(DateUtils.dateOnly(day), () => DayScore.of(e, role, habits: habits).progress);
  }
  return buildGarden(today: today, progressByDay: progress, rested: role == UserRole.adultFemale ? rest.touches : null);
});

class SmallStepsNotifier extends StateNotifier<SmallSteps> {
  SmallStepsNotifier() : super(SmallSteps.decode(Hive.box('settings').get(SmallSteps.key)));

  void put(SmallSteps s) {
    state = s;
    Hive.box('settings').put(SmallSteps.key, s.encode());
  }
}

final smallStepsProvider = StateNotifierProvider<SmallStepsNotifier, SmallSteps>((ref) => SmallStepsNotifier());

/// Days done of the step under way.
final stepDoneProvider = Provider<int>((ref) => ref.watch(smallStepsProvider).now?.doneIn(ref.watch(_pagesProvider)) ?? 0);

/// The steps that can be offered now.
final stepChoicesProvider = Provider<List<StepKind>>((ref) {
  final habits = ref.watch(habitsProvider), resting = ref.watch(restingProvider);
  return [
    for (final k in StepKind.values)
      if ((k.habit == null || habits.contains(k.habit)) && !(resting && k.waitsInRest)) k,
  ];
});

/// The plans that are finished, each with the tree that stands for it, in the
/// order they went in. A plan's tree is its own, whatever else comes or goes.
final planTreesProvider = Provider<List<(Plan, GardenTree)>>((ref) {
  final done = [for (final p in ref.watch(plansProvider)) if (p.hasTree) p]..sort((a, b) => a.finishedOn.compareTo(b.finishedOn));
  return [for (final p in done) (p, GardenTree.values[p.id.codeUnits.fold(0, (a, c) => a + c) % GardenTree.values.length])];
});

/// Every tree of the garden: the small steps' first, then the plans'.
final gardenTreesProvider = Provider<List<GardenTree>>((ref) {
  final steps = ref.watch(smallStepsProvider);
  return [for (var i = 0; i < steps.planted.length; i++) steps.treeAt(i), for (final (_, tree) in ref.watch(planTreesProvider)) tree];
});

/// What the room's window looks out on; null for children, who have no garden.
final gardenGlimpseProvider = Provider<GardenGlimpse?>((ref) {
  if (ref.watch(userRoleProvider) == UserRole.child) return null;
  return GardenGlimpse.of(ref.watch(gardenProvider), ref.watch(gardenTreesProvider));
});

/// The land round the house; null for children, who have no garden.
final farmProvider = Provider<Farm?>((ref) {
  if (ref.watch(userRoleProvider) == UserRole.child) return null;
  return Farm.of(
    plots: ref.watch(gardenProvider),
    steps: ref.watch(smallStepsProvider),
    plans: [for (final (_, tree) in ref.watch(planTreesProvider)) tree],
    done: ref.watch(stepDoneProvider),
    brings: ref.watch(stepChoicesProvider).any((k) => k.brings),
  );
});

/// The plant of rest, as it is in the garden.
class RestPlantNotifier extends StateNotifier<RestPlant> {
  RestPlantNotifier() : super(RestPlant(Hive.box('settings').get(RestPlant.key) as int? ?? 0));

  void grow([int by = 1]) {
    state = RestPlant(state.leaves + by);
    Hive.box('settings').put(RestPlant.key, state.leaves);
  }
}

final restPlantProvider = StateNotifierProvider<RestPlantNotifier, RestPlant>((ref) => RestPlantNotifier());
