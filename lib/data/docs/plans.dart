import 'dart:convert';

import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/daily_entry.dart';
import '../../providers/app_providers.dart';
import 'library.dart' show newId;
import 'month.dart';
import 'synced_doc.dart';

export 'month.dart' show PlanAway;

/// A project is broken down into parts; a goal is a road to walk.
enum PlanKind { project, goal }

/// One small thing to do.
class PlanStep {
  final String id;
  final String text;
  final bool done;
  final String sentOn; // the last day it was put on the to-do list, or ''
  final String doneOn; // the day it was ticked, or '' when that isn't known

  const PlanStep({required this.id, required this.text, this.done = false, this.sentOn = '', this.doneOn = ''});

  PlanStep copyWith({String? text, bool? done, String? sentOn, String? doneOn}) =>
      PlanStep(id: id, text: text ?? this.text, done: done ?? this.done, sentOn: sentOn ?? this.sentOn, doneOn: doneOn ?? this.doneOn);

  Map<String, dynamic> toJson() => {'id': id, 'text': text, 'done': done, if (sentOn.isNotEmpty) 'sentOn': sentOn};
  static PlanStep fromJson(Map j) =>
      PlanStep(id: '${j['id']}', text: '${j['text'] ?? ''}', done: j['done'] == true, sentOn: '${j['sentOn'] ?? ''}');
}

/// A part of the plan with its steps, and when it should be over.
class PlanStage {
  final String id;
  final String title;
  final DateTime? due;
  final List<PlanStep> steps;

  const PlanStage({required this.id, required this.title, this.due, this.steps = const []});

  int get doneCount => steps.where((s) => s.done).length;
  bool get done => steps.isNotEmpty && doneCount == steps.length;

  PlanStage copyWith({String? title, DateTime? due, List<PlanStep>? steps}) =>
      PlanStage(id: id, title: title ?? this.title, due: due ?? this.due, steps: steps ?? this.steps);

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        if (due != null) 'due': dayKey(due!),
        'steps': [for (final s in steps) s.toJson()],
      };
  static PlanStage fromJson(Map j) => PlanStage(
        id: '${j['id']}',
        title: '${j['title'] ?? ''}',
        due: DateTime.tryParse('${j['due'] ?? ''}'),
        steps: [for (final s in (j['steps'] as List? ?? const [])) PlanStep.fromJson(s as Map)],
      );
}

/// A project or a goal the user agreed on with the coach.
///
/// It is a plant: a packet of seeds while it waits, a pot while it's in hand,
/// and a tree in the garden once it's finished.
class Plan {
  final String id;
  final PlanKind kind;
  final String title;
  final DateTime createdAt;
  final DateTime? due;
  final List<PlanStage> stages;

  /// The corner of life it belongs to, as the name of its tab; '' is the desk.
  final String side;

  /// The day it was taken in hand, or '' while it waits for its time.
  final String heldFrom;

  /// Null until it's known; a plan finished before there was a drawer is in it.
  final PlanAway? away;

  /// The day its last step was ticked. It stays when the plan is taken out of
  /// the drawer again, for a tree isn't pulled up.
  final String finishedOn;

  const Plan({required this.id, required this.kind, required this.title, required this.createdAt, this.due, this.stages = const [], this.side = '', this.heldFrom = '', this.away, this.finishedOn = ''});

  /// [finishedOn] of one that was finished before days were kept.
  static const someDay = '-';

  /// What is kept of it as a plant, apart from the plan itself.
  Plant get plant => Plant(side: side, heldFrom: heldFrom, finishedOn: finishedOn, away: away, days: {for (final s in steps) if (s.done && s.doneOn.isNotEmpty) s.id: s.doneOn});

  /// The same plan as the plant it is. Its steps may have been ticked since by a
  /// version of the app that knows nothing of plants.
  Plan as(Plant plant) {
    final now = Plan(id: id, kind: kind, title: title, createdAt: createdAt, due: due, side: plant.side, heldFrom: plant.heldFrom, away: plant.away, finishedOn: plant.finishedOn, stages: [
      for (final g in stages) g.copyWith(steps: [for (final s in g.steps) s.copyWith(doneOn: s.done ? plant.days[s.id] ?? '' : '')]),
    ]);
    if (now.finished && now.away == PlanAway.out && now.finishedOn.isEmpty) {
      final days = [...plant.days.values]..sort();
      return now.copyWith(away: PlanAway.done, finishedOn: days.lastOrNull ?? someDay);
    }
    if (!now.finished && now.away == PlanAway.done) return now.copyWith(away: PlanAway.out);
    return now;
  }

  /// How many can be in hand: two pots, and the rest have their time.
  static const mostHeld = 2;

  Iterable<PlanStep> get steps => stages.expand((s) => s.steps);
  int get total => steps.length;
  int get doneCount => steps.where((s) => s.done).length;
  double get progress => total == 0 ? 0 : doneCount / total;
  bool get finished => total > 0 && doneCount == total;
  PlanStep? get next => steps.where((s) => !s.done).firstOrNull;

  bool get inDrawer => away == null ? finished : away != PlanAway.out;
  bool get inHand => heldFrom.isNotEmpty && !inDrawer;
  bool get waiting => heldFrom.isEmpty && !inDrawer;
  bool get hasTree => finishedOn.isNotEmpty || (away == null && finished);

  /// How far its plant has grown: a seed has a little of its leaf out already.
  double get growth => progress == 0 ? 0.08 : progress;

  /// Steps ticked in [month], a `yyyy-MM`.
  int doneIn(String month) => steps.where((s) => s.done && s.doneOn.startsWith(month)).length;

  /// Its one step for [day]: the one ticked that day, or the next one.
  PlanStep? stepFor(String day) => steps.where((s) => s.done && s.doneOn == day).lastOrNull ?? next;

  Plan copyWith({String? title, List<PlanStage>? stages, String? side, String? heldFrom, PlanAway? away, String? finishedOn}) => Plan(
      id: id,
      kind: kind,
      title: title ?? this.title,
      createdAt: createdAt,
      due: due,
      stages: stages ?? this.stages,
      side: side ?? this.side,
      heldFrom: heldFrom ?? this.heldFrom,
      away: away ?? this.away,
      finishedOn: finishedOn ?? this.finishedOn);

  /// The same plan with [change] made to one step (null removes it).
  Plan withStep(String stepId, PlanStep? Function(PlanStep) change) => copyWith(stages: [
        for (final g in stages)
          g.copyWith(steps: [
            for (final s in g.steps)
              if (s.id != stepId) s else if (change(s) case final changed?) changed,
          ]),
      ]);

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind.name,
        'title': title,
        'createdAt': createdAt.toIso8601String(),
        if (due != null) 'due': dayKey(due!),
        'stages': [for (final s in stages) s.toJson()],
      };
  static Plan fromJson(Map j) => Plan(
        id: '${j['id']}',
        kind: PlanKind.values.asNameMap()[j['kind']] ?? PlanKind.project,
        title: '${j['title'] ?? ''}',
        createdAt: DateTime.tryParse('${j['createdAt'] ?? ''}') ?? DateTime.now(),
        due: DateTime.tryParse('${j['due'] ?? ''}'),
        stages: [for (final s in (j['stages'] as List? ?? const [])) PlanStage.fromJson(s as Map)],
      );
}

/// The plan to suggest steps from: one in hand, or else the newest one that
/// isn't finished.
Plan? activePlan(List<Plan> plans) {
  final open = plans.where((p) => p.next != null && !p.inDrawer);
  return open.where((p) => p.inHand).firstOrNull ?? open.firstOrNull;
}

/// Shares the days between [from] and [due] among the stages, by how many
/// steps each one has. The app does the dates; the model never does.
List<PlanStage> spreadDates(List<PlanStage> stages, DateTime from, DateTime? due) {
  if (due == null || stages.isEmpty) return stages;
  final start = DateUtils.dateOnly(from);
  final days = DateUtils.dateOnly(due).difference(start).inHours / 24;
  int size(PlanStage s) => s.steps.isEmpty ? 1 : s.steps.length;
  final all = stages.fold(0, (a, s) => a + size(s));
  var soFar = 0;
  return [
    for (final s in stages) s.copyWith(due: DateUtils.addDaysToDate(start, (days * (soFar += size(s)) / all).round())),
  ];
}

class PlansNotifier extends SyncedDocNotifier<List<Plan>> {
  final MonthNotesNotifier month;
  late final void Function() _unlisten;

  /// [month] keeps what a plan is as a plant.
  PlansNotifier({MonthNotesNotifier? month})
      : month = month ?? MonthNotesNotifier(),
        super('plans', const []) {
    _unlisten = this.month.addListener((notes) {
      if (mounted) state = _joined(state, notes);
    }, fireImmediately: false);
  }

  @override
  void dispose() {
    _unlisten();
    super.dispose();
  }

  static List<Plan> _joined(List<Plan> plans, MonthNotes notes) => [for (final p in plans) p.as(notes.plants[p.id] ?? Plant.none)];

  @override
  List<Plan> decode(Map<String, dynamic> json) => _joined([for (final p in (json['items'] as List? ?? const [])) Plan.fromJson(p as Map)], month.state);

  @override
  Map<String, dynamic> encode(List<Plan> value) => {'items': [for (final p in value) p.toJson()]};

  @override
  void save(List<Plan> value) {
    final was = state, ids = {for (final p in value) p.id};
    // only what a plan is as a plant changed: its own document has nothing new
    final same = jsonEncode(encode(value)) == jsonEncode(encode(was));
    state = value;
    month.keepPlants({for (final p in value) p.id: p.plant}, gone: [for (final p in was) if (!ids.contains(p.id)) p.id]);
    if (!same) super.save(value);
  }

  Plan? byId(String id) => state.where((p) => p.id == id).firstOrNull;

  void add(Plan plan) => save([plan, ...state]);
  void remove(String id) => save([for (final p in state) if (p.id != id) p]);

  void _edit(String id, Plan Function(Plan) change, {String? day}) => save([for (final p in state) p.id == id ? _settled(p, change(p), day ?? dayKey(DateTime.now())) : p]);

  /// Its last step ticked, a plan goes to the garden and the drawer by itself;
  /// unticked the same day, it's as if it hadn't.
  static Plan _settled(Plan was, Plan now, String day) {
    if (now.finished && !was.finished) return now.copyWith(away: PlanAway.done, finishedOn: now.finishedOn.isEmpty ? day : null);
    if (!now.finished && was.finished && was.away != PlanAway.left) return now.copyWith(away: PlanAway.out, finishedOn: was.finishedOn == day ? '' : null);
    return now;
  }

  /// Puts the whole of [plan] back as it was, to undo.
  void put(Plan plan) => save([for (final p in state) p.id == plan.id ? plan : p]);

  void setSide(String id, String side) => _edit(id, (p) => p.copyWith(side: side));

  /// Takes it in hand, while there's a pot free. False when there isn't.
  bool hold(String id, String day) {
    final p = byId(id);
    if (p == null || p.inHand) return p != null;
    if (state.where((x) => x.inHand).length >= Plan.mostHeld) return false;
    _edit(id, (p) => p.copyWith(heldFrom: day, away: PlanAway.out));
    return true;
  }

  /// Back in its packet, with nothing lost.
  void rest(String id) => _edit(id, (p) => p.copyWith(heldFrom: ''));

  /// Into the drawer unfinished.
  void letGo(String id) => _edit(id, (p) => p.copyWith(heldFrom: '', away: PlanAway.left));

  /// Out of the drawer, to wait for its time.
  void takeOut(String id) => _edit(id, (p) => p.copyWith(heldFrom: '', away: PlanAway.out, finishedOn: p.hasTree && p.finishedOn.isEmpty ? Plan.someDay : null));

  /// [day] is when it was ticked; today unless told.
  void setDone(String id, String stepId, bool done, {String? day}) {
    final on = day ?? dayKey(DateTime.now());
    _edit(id, (p) => p.withStep(stepId, (s) => s.copyWith(done: done, doneOn: done ? on : '')), day: on);
  }

  void markSent(String id, String stepId, String day) => _edit(id, (p) => p.withStep(stepId, (s) => s.copyWith(sentOn: day)));
  void removeStep(String id, String stepId) => _edit(id, (p) => p.withStep(stepId, (_) => null));
  void addStep(String id, String stageId, String text) => _edit(
        id,
        (p) => p.copyWith(stages: [
          for (final g in p.stages) g.id == stageId ? g.copyWith(steps: [...g.steps, PlanStep(id: newId(), text: text)]) : g,
        ]),
      );

  /// A plan step that was put on the to-do list is ticked in both places.
  /// Only a tick made on the same page counts, not opening another day.
  void followDay(DailyEntry? before, DailyEntry after) {
    if (before == null || before.id != after.id) return;
    final changed = {
      for (final e in after.roleSpecificTasks.entries)
        if ((before.roleSpecificTasks[e.key] ?? false) != e.value) e.key: e.value,
    };
    if (changed.isEmpty) return;
    var touched = false;
    final on = after.id.split('_').first;
    final next = [
      for (final p in state)
        _settled(p, p.copyWith(stages: [
          for (final g in p.stages)
            g.copyWith(steps: [
              for (final s in g.steps)
                if (s.sentOn.isNotEmpty && changed[s.text] != null && changed[s.text] != s.done)
                  () {
                    touched = true;
                    return s.copyWith(done: changed[s.text], doneOn: changed[s.text]! ? on : '');
                  }()
                else
                  s,
            ]),
        ]), on),
    ];
    if (touched) save(next);
  }
}

final plansProvider = StateNotifierProvider<PlansNotifier, List<Plan>>((ref) {
  ref.watch(authUserIdProvider); // reload when the account changes
  final plans = PlansNotifier(month: ref.watch(monthNotesProvider.notifier));
  ref.listen<DailyEntry>(dailyEntryProvider, plans.followDay);
  return plans;
});
