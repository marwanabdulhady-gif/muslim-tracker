import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/recovery_engine.dart';

void main() {
  final now = DateTime(2026, 12, 25, 14, 30);

  RecoveryDraft ready(RecoveryCause cause) => RecoveryDraft()
      .openCause()
      .chooseCause(cause)
      .showAction();

  group('the eight labels are choices, not a diagnosis', () {
    test('the brief has exactly eight stable tags', () {
      expect(propheticObstacles, hasLength(8));
      expect(
        propheticObstacles.map((obstacle) => obstacle.tag).toSet(),
        <String>{
          'future_worry',
          'past_grief',
          'incapacity',
          'inertia_lazy',
          'fear_judgment',
          'scarcity_hold',
          'burden_debt',
          'pressure_oppression',
        },
      );
      expect(propheticObstacles.map((obstacle) => obstacle.labelKey).toSet(), hasLength(8));
      expect(propheticObstacles.map((obstacle) => obstacle.interventionKey).toSet(), hasLength(8));
    });

    test('an unknown label is ignored rather than invented', () {
      final draft = const RecoveryDraft().toggleObstacle('not_a_real_obstacle');
      expect(draft.obstacleTags, isEmpty);
      expect(obstacleByTag('not_a_real_obstacle'), isNull);
    });

    test('a chosen label can be rejected or changed', () {
      var draft = const RecoveryDraft().toggleObstacle('future_worry');
      expect(draft.obstacleTags, contains('future_worry'));
      draft = draft.toggleObstacle('future_worry');
      expect(draft.obstacleTags, isEmpty);
      draft = draft.toggleObstacle('past_grief').clearInterpretation();
      expect(draft.obstacleTags, isEmpty);
      expect(draft.cause, isNull);
      expect(draft.halt, isEmpty);
    });
  });

  group('the recovery is three steps and can be corrected', () {
    test('warm containment comes before the cause question', () {
      final draft = const RecoveryDraft();
      expect(draft.step, RecoveryStep.containment);
      expect(draft.openCause().step, RecoveryStep.cause);
      expect(draft.openCause().cause, isNull);
    });

    test('a cause leads to exactly one action, and back changes it', () {
      var draft = ready(RecoveryCause.pressure);
      expect(draft.step, RecoveryStep.action);
      expect(draft.actionKey, 'recoveryActionSimplify');
      draft = draft.back().chooseCause(RecoveryCause.worry).showAction();
      expect(draft.actionKey, 'recoveryActionToday');
      expect(draft.complete().step, RecoveryStep.done);
    });

    test('skipping the cause still offers a small action, never a lecture', () {
      final draft = const RecoveryDraft().openCause().showAction();
      expect(draft.step, RecoveryStep.action);
      expect(draft.actionKey, 'recoveryActionWrite');
      expect(recoveryActionKeys, contains(draft.actionKey));
    });

    test('an incomplete draft cannot be recorded as a completed recovery', () {
      expect(() => RecoveryEvent.fromDraft(const RecoveryDraft(), now: now), throwsArgumentError);
      expect(const RecoveryDraft().complete().step, RecoveryStep.containment);
    });
  });

  group('HALT and the obstacles remain separate', () {
    test('each HALT state has its own care action', () {
      final expected = <HaltState, String>{
        HaltState.hungry: 'recoveryActionEat',
        HaltState.angry: 'recoveryActionPause',
        HaltState.lonely: 'recoveryActionReachOut',
        HaltState.tired: 'recoveryActionRest',
      };
      for (final state in HaltState.values) {
        final draft = const RecoveryDraft().toggleHalt(state).openCause().showAction();
        expect(draft.actionKey, expected[state]);
      }
    });

    test('each obstacle maps to its documented intervention concept', () {
      for (final obstacle in propheticObstacles) {
        final draft = const RecoveryDraft()
            .toggleObstacle(obstacle.tag)
            .openCause()
            .showAction();
        expect(draft.actionKey, obstacle.interventionKey);
        expect(recoveryActionKeys, contains(obstacle.interventionKey));
      }
    });

    test('there is no forced one-to-one HALT/obstacle translation', () {
      // A hungry person is not labelled with an obstacle. The two sets are
      // stored independently so a future correction cannot erase that boundary.
      final draft = const RecoveryDraft()
          .toggleHalt(HaltState.hungry)
          .toggleObstacle('future_worry')
          .openCause()
          .showAction();
      expect(draft.halt, contains(HaltState.hungry));
      expect(draft.obstacleTags, contains('future_worry'));
      expect(draft.actionKey, 'recoveryActionEat');
    });
  });

  group('a recovery record is private by construction', () {
    test('it has no note, location, AI payload, or religious score', () {
      final event = RecoveryEvent.fromDraft(ready(RecoveryCause.other), now: now);
      final map = event.toMap();
      expect(event.isPrivate, isTrue);
      expect(map['private'], isTrue);
      for (final key in ['note', 'reflection', 'location', 'ai', 'score', 'streak']) {
        expect(map.containsKey(key), isFalse, reason: 'a private recovery must not carry $key');
      }
    });

    test('the map round-trips without trusting a private=false value', () {
      final event = RecoveryEvent.fromDraft(
        const RecoveryDraft()
            .toggleObstacle('incapacity')
            .openCause()
            .chooseCause(RecoveryCause.tired)
            .showAction(),
        now: now,
        id: 'recovery-1',
      );
      final copy = RecoveryEvent.fromMap({...event.toMap(), 'private': false});
      expect(copy, isNotNull);
      expect(copy!.isPrivate, isTrue);
      expect(copy.toMap(), event.toMap());
    });

    test('corrupt records are discarded instead of becoming a prompt', () {
      expect(RecoveryEvent.fromMap(null), isNull);
      expect(RecoveryEvent.fromMap(const {'at': 'not-a-date', 'actionKey': 'recoveryActionRest'}), isNull);
      expect(RecoveryEvent.fromMap(const {'at': '2026-12-25T14:30:00', 'actionKey': 'unknown'}), isNull);
      expect(RecoveryLog.fromMap('not a map').events, isEmpty);
    });
  });

  group('the local log is small and idempotent', () {
    test('adding the same event twice does not write it twice', () {
      final event = RecoveryEvent.fromDraft(ready(RecoveryCause.other), now: now, id: 'same');
      final log = const RecoveryLog().add(event);
      expect(log.add(event), same(log));
      expect(log.events, hasLength(1));
    });

    test('the history is bounded and can be deleted', () {
      var log = const RecoveryLog();
      for (var i = 0; i < kRecoveryLogLimit + 5; i++) {
        final event = RecoveryEvent.fromDraft(
          ready(RecoveryCause.other),
          now: now.add(Duration(minutes: i)),
          id: 'event-$i',
        );
        log = log.add(event);
      }
      expect(log.events, hasLength(kRecoveryLogLimit));
      final first = log.events.first;
      log = log.remove(first.id);
      expect(log.events.any((event) => event.id == first.id), isFalse);
      expect(log.clear().events, isEmpty);
    });

    test('a saved log restores only valid private events', () {
      final event = RecoveryEvent.fromDraft(ready(RecoveryCause.worry), now: now, id: 'saved');
      final restored = RecoveryLog.fromMap(RecoveryLog(events: [event]).toMap());
      expect(restored.events, hasLength(1));
      expect(restored.events.single.id, 'saved');
      expect(restored.isPrivate, isTrue);
    });
  });
}
