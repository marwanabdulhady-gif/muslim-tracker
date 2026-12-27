import 'package:flutter/material.dart' show DateUtils;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/daily_entry.dart';
import '../../providers/app_providers.dart';
import 'library.dart' show newId;
import 'synced_doc.dart';

/// A project is broken down into parts; a goal is a road to walk.
enum PlanKind { project, goal }

/// One small thing to do.
class PlanStep {
  final String id;
  final String text;
  final bool done;
  final String sentOn; // the last day it was put on the to-do list, or ''

  const PlanStep({required this.id, required this.text, this.done = false, this.sentOn = ''});

  PlanStep copyWith({String? text, bool? done, String? sentOn}) =>
      PlanStep(id: id, text: text ?? this.text, done: done ?? this.done, sentOn: sentOn ?? this.sentOn);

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
class Plan {
  final String id;
  final PlanKind kind;
  final String title;
  final DateTime createdAt;
  final DateTime? due;
  final List<PlanStage> stages;

  const Plan({required this.id, required this.kind, required this.title, required this.createdAt, this.due, this.stages = const []});

  Iterable<PlanStep> get steps => stages.expand((s) => s.steps);
  int get total => steps.length;
  int get doneCount => steps.where((s) => s.done).length;
  double get progress => total == 0 ? 0 : doneCount / total;
  bool get finished => total > 0 && doneCount == total;
  PlanStep? get next => steps.where((s) => !s.done).firstOrNull;

  Plan copyWith({String? title, List<PlanStage>? stages}) =>
      Plan(id: id, kind: kind, title: title ?? this.title, createdAt: createdAt, due: due, stages: stages ?? this.stages);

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

/// The plan to suggest steps from: the newest one that isn't finished.
Plan? activePlan(List<Plan> plans) => plans.where((p) => p.next != null).firstOrNull;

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
  PlansNotifier() : super('plans', const []);

  @override
  List<Plan> decode(Map<String, dynamic> json) => [for (final p in (json['items'] as List? ?? const [])) Plan.fromJson(p as Map)];

  @override
  Map<String, dynamic> encode(List<Plan> value) => {'items': [for (final p in value) p.toJson()]};

  Plan? byId(String id) => state.where((p) => p.id == id).firstOrNull;

  void add(Plan plan) => save([plan, ...state]);
  void remove(String id) => save([for (final p in state) if (p.id != id) p]);

  void _edit(String id, Plan Function(Plan) change) => save([for (final p in state) p.id == id ? change(p) : p]);

  void setDone(String id, String stepId, bool done) => _edit(id, (p) => p.withStep(stepId, (s) => s.copyWith(done: done)));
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
    final next = [
      for (final p in state)
        p.copyWith(stages: [
          for (final g in p.stages)
            g.copyWith(steps: [
              for (final s in g.steps)
                if (s.sentOn.isNotEmpty && changed[s.text] != null && changed[s.text] != s.done)
                  () {
                    touched = true;
                    return s.copyWith(done: changed[s.text]);
                  }()
                else
                  s,
            ]),
        ]),
    ];
    if (touched) save(next);
  }
}

final plansProvider = StateNotifierProvider<PlansNotifier, List<Plan>>((ref) {
  ref.watch(authUserIdProvider); // reload when the account changes
  final plans = PlansNotifier();
  ref.listen<DailyEntry>(dailyEntryProvider, plans.followDay);
  return plans;
});
