library;

/// The private, three-step recovery flow behind «زَللت الآن».
///
/// This file deliberately contains no AI, network code, free-text note field,
/// or religious scoring. It is a small state machine a person can correct at
/// every step. The labels are things *she chooses*; they are not a diagnosis,
/// and the app never infers one from prayer or habit history.
enum RecoveryStep { containment, cause, action, done }

/// The four ordinary answers offered first. They are intentionally not the
/// eight-obstacle taxonomy: the app must not force a simplistic mapping.
enum RecoveryCause { tired, pressure, worry, other }

/// HALT is a prompt for a moment of care, not a clinical scale.
enum HaltState { hungry, angry, lonely, tired }

/// One user-selectable prophetic-obstacle label.
///
/// `tag` is the stable internal identifier from the product brief. The other
/// two values are localization keys for the label and its single possible
/// replacement action. Nothing here decides that somebody *has* an obstacle.
class PropheticObstacle {
  final String tag;
  final String labelKey;
  final String interventionKey;

  const PropheticObstacle(this.tag, this.labelKey, this.interventionKey);
}

const List<PropheticObstacle> propheticObstacles = <PropheticObstacle>[
  PropheticObstacle('future_worry', 'obstacleFutureWorry', 'recoveryActionToday'),
  PropheticObstacle('past_grief', 'obstaclePastGrief', 'recoveryActionAccept'),
  PropheticObstacle('incapacity', 'obstacleIncapacity', 'recoveryActionReduce'),
  PropheticObstacle('inertia_lazy', 'obstacleInertiaLazy', 'recoveryActionSmallMove'),
  PropheticObstacle('fear_judgment', 'obstacleFearJudgment', 'recoveryActionImperfect'),
  PropheticObstacle('scarcity_hold', 'obstacleScarcityHold', 'recoveryActionGiveSmall'),
  PropheticObstacle('burden_debt', 'obstacleBurdenDebt', 'recoveryActionSimplify'),
  PropheticObstacle('pressure_oppression', 'obstaclePressureOppression', 'recoveryActionHumanSupport'),
];

PropheticObstacle? obstacleByTag(String tag) {
  for (final obstacle in propheticObstacles) {
    if (obstacle.tag == tag) return obstacle;
  }
  return null;
}

String recoveryCauseLabelKey(RecoveryCause cause) => switch (cause) {
      RecoveryCause.tired => 'recoveryCauseTired',
      RecoveryCause.pressure => 'recoveryCausePressure',
      RecoveryCause.worry => 'recoveryCauseWorry',
      RecoveryCause.other => 'recoveryCauseOther',
    };

String haltLabelKey(HaltState state) => switch (state) {
      HaltState.hungry => 'haltHungry',
      HaltState.angry => 'haltAngry',
      HaltState.lonely => 'haltLonely',
      HaltState.tired => 'haltTired',
    };

/// Every action key is a localization key, never a piece of UI copy in logic.
const Set<String> recoveryActionKeys = <String>{
  'recoveryActionRest',
  'recoveryActionEat',
  'recoveryActionPause',
  'recoveryActionReachOut',
  'recoveryActionToday',
  'recoveryActionAccept',
  'recoveryActionReduce',
  'recoveryActionSmallMove',
  'recoveryActionImperfect',
  'recoveryActionGiveSmall',
  'recoveryActionSimplify',
  'recoveryActionHumanSupport',
  'recoveryActionWrite',
};

/// The one replacement action for the current, explicitly chosen labels.
///
/// HALT is considered first only because it is a immediate care need. It is not
/// translated into one of the eight obstacles. If several labels are chosen,
/// the order is deterministic and visible to the caller; there is no hidden
/// inference or ranking of a person's religious behaviour.
String replacementActionKey(RecoveryDraft draft) {
  for (final state in HaltState.values) {
    if (!draft.halt.contains(state)) continue;
    switch (state) {
      case HaltState.hungry:
        return 'recoveryActionEat';
      case HaltState.angry:
        return 'recoveryActionPause';
      case HaltState.lonely:
        return 'recoveryActionReachOut';
      case HaltState.tired:
        return 'recoveryActionRest';
    }
  }
  for (final obstacle in propheticObstacles) {
    if (draft.obstacleTags.contains(obstacle.tag)) return obstacle.interventionKey;
  }
  final cause = draft.cause;
  if (cause == null) return 'recoveryActionWrite';
  return switch (cause) {
    RecoveryCause.tired => 'recoveryActionRest',
    RecoveryCause.pressure => 'recoveryActionSimplify',
    RecoveryCause.worry => 'recoveryActionToday',
    RecoveryCause.other => 'recoveryActionWrite',
  };
}

/// A correctable draft. There is no field for a private note: the flow stores
/// only the labels and the action a person explicitly chose.
class RecoveryDraft {
  final RecoveryStep step;
  final RecoveryCause? cause;
  final Set<String> obstacleTags;
  final Set<HaltState> halt;
  final String? actionKey;

  const RecoveryDraft({
    this.step = RecoveryStep.containment,
    this.cause,
    this.obstacleTags = const <String>{},
    this.halt = const <HaltState>{},
    this.actionKey,
  });

  RecoveryDraft openCause() {
    if (step != RecoveryStep.containment) return this;
    return RecoveryDraft(
      step: RecoveryStep.cause,
      cause: cause,
      obstacleTags: obstacleTags,
      halt: halt,
    );
  }

  RecoveryDraft chooseCause(RecoveryCause value) => RecoveryDraft(
        step: step,
        cause: value,
        obstacleTags: obstacleTags,
        halt: halt,
      );

  RecoveryDraft toggleObstacle(String tag) {
    if (obstacleByTag(tag) == null) return this;
    final next = {...obstacleTags};
    if (!next.add(tag)) next.remove(tag);
    return RecoveryDraft(step: step, cause: cause, obstacleTags: next, halt: halt);
  }

  RecoveryDraft toggleHalt(HaltState value) {
    final next = {...halt};
    if (!next.add(value)) next.remove(value);
    return RecoveryDraft(step: step, cause: cause, obstacleTags: obstacleTags, halt: next);
  }

  /// A person can reject the interpretation without abandoning the recovery.
  RecoveryDraft clearInterpretation() => RecoveryDraft(step: step);

  RecoveryDraft showAction() {
    if (step != RecoveryStep.cause) return this;
    return RecoveryDraft(
      step: RecoveryStep.action,
      cause: cause,
      obstacleTags: obstacleTags,
      halt: halt,
      actionKey: replacementActionKey(this),
    );
  }

  RecoveryDraft back() {
    if (step == RecoveryStep.action || step == RecoveryStep.done) {
      return RecoveryDraft(
        step: RecoveryStep.cause,
        cause: cause,
        obstacleTags: obstacleTags,
        halt: halt,
      );
    }
    return this;
  }

  RecoveryDraft complete() {
    if (step != RecoveryStep.action || actionKey == null) return this;
    return RecoveryDraft(
      step: RecoveryStep.done,
      cause: cause,
      obstacleTags: obstacleTags,
      halt: halt,
      actionKey: actionKey,
    );
  }
}

/// A local recovery event. `private` is a constant fact about the record, not
/// a switch that a caller can turn off. No note, location, or AI payload exists
/// in this type.
class RecoveryEvent {
  final String id;
  final DateTime at;
  final RecoveryCause? cause;
  final List<String> obstacleTags;
  final List<HaltState> halt;
  final String actionKey;

  const RecoveryEvent({
    required this.id,
    required this.at,
    this.cause,
    this.obstacleTags = const <String>[],
    this.halt = const <HaltState>[],
    required this.actionKey,
  });

  bool get isPrivate => true;

  factory RecoveryEvent.fromDraft(RecoveryDraft draft, {required DateTime now, String? id}) {
    final action = draft.actionKey;
    if (action == null || !recoveryActionKeys.contains(action)) {
      throw ArgumentError.value(draft, 'draft', 'a recovery action must be chosen before it is recorded');
    }
    return RecoveryEvent(
      id: id ?? now.microsecondsSinceEpoch.toString(),
      at: now,
      cause: draft.cause,
      obstacleTags: List<String>.unmodifiable(draft.obstacleTags),
      halt: List<HaltState>.unmodifiable(draft.halt),
      actionKey: action,
    );
  }

  Map<String, dynamic> toMap() => <String, dynamic>{
        'id': id,
        'at': at.toIso8601String(),
        'cause': cause?.name,
        'obstacleTags': obstacleTags,
        'halt': [for (final state in halt) state.name],
        'actionKey': actionKey,
        // This is intentionally not read back as a preference. Private stays
        // private even if an old or hand-edited record says otherwise.
        'private': true,
      };

  static RecoveryEvent? fromMap(Object? raw) {
    if (raw is! Map) return null;
    final rawAt = raw['at'];
    final action = raw['actionKey'];
    if (rawAt is! String || action is! String || !recoveryActionKeys.contains(action)) return null;
    final at = DateTime.tryParse(rawAt);
    if (at == null) return null;

    RecoveryCause? cause;
    final rawCause = raw['cause'];
    if (rawCause is String) {
      for (final value in RecoveryCause.values) {
        if (value.name == rawCause) cause = value;
      }
    }

    final tags = <String>[];
    final rawTags = raw['obstacleTags'];
    if (rawTags is List) {
      for (final tag in rawTags) {
        if (tag is String && obstacleByTag(tag) != null && !tags.contains(tag)) tags.add(tag);
      }
    }

    final states = <HaltState>[];
    final rawHalt = raw['halt'];
    if (rawHalt is List) {
      for (final name in rawHalt) {
        if (name is! String) continue;
        for (final state in HaltState.values) {
          if (state.name == name && !states.contains(state)) states.add(state);
        }
      }
    }

    final rawId = raw['id'];
    return RecoveryEvent(
      id: rawId is String && rawId.isNotEmpty ? rawId : at.microsecondsSinceEpoch.toString(),
      at: at,
      cause: cause,
      obstacleTags: tags,
      halt: states,
      actionKey: action,
    );
  }
}

const int kRecoveryLogLimit = 20;

/// A short, local history. It is not a streak, a score, or a public ledger.
class RecoveryLog {
  final List<RecoveryEvent> events;

  const RecoveryLog({this.events = const <RecoveryEvent>[]});

  bool get isPrivate => true;

  /// Adding the same id twice is a no-op: recovery is not a write loop.
  RecoveryLog add(RecoveryEvent event) {
    if (events.any((existing) => existing.id == event.id)) return this;
    return RecoveryLog(events: <RecoveryEvent>[event, ...events].take(kRecoveryLogLimit).toList());
  }

  RecoveryLog remove(String id) => RecoveryLog(
        events: events.where((event) => event.id != id).toList(),
      );

  RecoveryLog clear() => const RecoveryLog();

  Map<String, dynamic> toMap() => <String, dynamic>{
        'private': true,
        'events': [for (final event in events) event.toMap()],
      };

  static RecoveryLog fromMap(Object? raw) {
    if (raw is! Map) return const RecoveryLog();
    final rawEvents = raw['events'];
    if (rawEvents is! List) return const RecoveryLog();
    final events = <RecoveryEvent>[];
    for (final item in rawEvents) {
      final event = RecoveryEvent.fromMap(item);
      if (event != null) events.add(event);
    }
    return RecoveryLog(events: events.take(kRecoveryLogLimit).toList());
  }
}
