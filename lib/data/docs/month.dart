import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// Whether a plan's papers are in the drawer: finished, or let go of. [out] is
/// for one that was taken back out.
enum PlanAway { out, done, left }

/// What was said of a plan when its month ended.
enum MonthSaid { goesOn, waits, left }

/// What a plan is as a plant, kept here under its id. It isn't in the plan's own
/// document, which an older version of the app on another phone writes whole.
class Plant {
  final String side, heldFrom, finishedOn;
  final PlanAway? away;

  /// The day each of its steps was ticked, by the step's id.
  final Map<String, String> days;
  const Plant({this.side = '', this.heldFrom = '', this.finishedOn = '', this.away, this.days = const {}});

  static const none = Plant();

  // all of it is written, even what's empty: a copy combined with an older one
  // takes from that whatever is missing here
  Map<String, dynamic> toJson() => {'side': side, 'heldFrom': heldFrom, 'finishedOn': finishedOn, 'away': away?.name ?? '', 'days': days};
  static Plant fromJson(Map j) => Plant(
        side: '${j['side'] ?? ''}',
        heldFrom: '${j['heldFrom'] ?? ''}',
        finishedOn: '${j['finishedOn'] ?? ''}',
        away: PlanAway.values.asNameMap()[j['away']],
        days: {for (final e in (j['days'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'},
      );

  @override
  bool operator ==(Object other) => other is Plant && side == other.side && heldFrom == other.heldFrom && finishedOn == other.finishedOn && away == other.away && mapEquals(days, other.days);
  @override
  int get hashCode => Object.hash(side, heldFrom, finishedOn, away, days.length);
}

/// All that «شهري», the shelf of a plan and the drawer remember, in a document of
/// their own that points at plans and library items by id.
class MonthNotes {
  final String month; // the month that was closed, or is being
  final Map<String, MonthSaid> said; // by the plan's id
  final String skipped; // a month asked to begin with no pot
  final Map<String, Plant> plants; // by the plan's id
  final Map<String, String> things; // what each library item is for, by its id
  const MonthNotes({this.month = '', this.said = const {}, this.skipped = '', this.plants = const {}, this.things = const {}});

  MonthNotes copyWith({String? month, Map<String, MonthSaid>? said, String? skipped, Map<String, Plant>? plants, Map<String, String>? things}) =>
      MonthNotes(month: month ?? this.month, said: said ?? this.said, skipped: skipped ?? this.skipped, plants: plants ?? this.plants, things: things ?? this.things);

  Map<String, dynamic> toJson() => {
        'month': month,
        // each under its month, so that two copies combined don't mix two months
        'said': {for (final e in said.entries) '$month/${e.key}': e.value.name},
        'skipped': skipped,
        'plants': {for (final e in plants.entries) e.key: e.value.toJson()},
        'things': things,
      };

  static MonthNotes fromJson(Map<String, dynamic> j) {
    final names = MonthSaid.values.asNameMap(), month = '${j['month'] ?? ''}', at = '$month/';
    return MonthNotes(
      month: month,
      said: {
        for (final e in (j['said'] as Map? ?? const {}).entries)
          if ('${e.key}'.startsWith(at))
            if (names[e.value] case final s?) '${e.key}'.substring(at.length): s,
      },
      skipped: '${j['skipped'] ?? ''}',
      plants: {for (final e in (j['plants'] as Map? ?? const {}).entries) if (e.value is Map) '${e.key}': Plant.fromJson(e.value as Map)},
      things: {for (final e in (j['things'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'},
    );
  }

  Map<String, MonthSaid> of(String month) => month == this.month ? said : const {};
}

class MonthNotesNotifier extends SyncedDocNotifier<MonthNotes> {
  MonthNotesNotifier() : super('month', const MonthNotes());

  @override
  MonthNotes decode(Map<String, dynamic> json) => MonthNotes.fromJson(json);

  @override
  Map<String, dynamic> encode(MonthNotes value) => value.toJson();

  void say(String month, String plan, MonthSaid? said) =>
      save(state.copyWith(month: month, said: {for (final e in state.of(month).entries) if (e.key != plan) e.key: e.value, if (said != null) plan: said}));

  void skip(String month) => save(state.copyWith(skipped: month));

  /// Keeps [plants]. Those of plans that aren't among them stay, unless they are
  /// [gone]: this phone may not have been told of the plan yet.
  void keepPlants(Map<String, Plant> plants, {Iterable<String> gone = const []}) {
    final now = {...state.plants};
    gone.forEach(now.remove);
    for (final e in plants.entries) {
      if (e.value != (now[e.key] ?? Plant.none)) now[e.key] = e.value;
    }
    if (!mapEquals(now, state.plants)) save(state.copyWith(plants: now));
  }

  void keepThings(Map<String, String> things, {Iterable<String> gone = const []}) {
    final now = {...state.things};
    gone.forEach(now.remove);
    for (final e in things.entries) {
      if (e.value != (now[e.key] ?? '')) now[e.key] = e.value;
    }
    if (!mapEquals(now, state.things)) save(state.copyWith(things: now));
  }
}

final monthNotesProvider = StateNotifierProvider<MonthNotesNotifier, MonthNotes>((ref) {
  ref.watch(authUserIdProvider); // reload when the account changes
  return MonthNotesNotifier();
});
