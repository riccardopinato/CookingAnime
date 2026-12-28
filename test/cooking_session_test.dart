import 'package:flutter_test/flutter_test.dart';
import 'package:animekitchen/features/recipes/domain/cooking_session.dart';

void main() {
  test('session persists stable step IDs and completed state', () {
    const session = CookingSession(
      stepId: 'wash_rice', completedStepIds: ['wash_rice'],
      timerStepId: 'boil', remainingSeconds: 180, deadlineEpochMs: 200000,
    );
    final decoded = CookingSession.fromJson(session.toJson());
    expect(decoded.stepId, 'wash_rice');
    expect(decoded.completedStepIds, ['wash_rice']);
    expect(decoded.timerStepId, 'boil');
    expect(decoded.remainingAt(50000), 150);
    expect(decoded.remainingAt(210000), 0);
  });

  test('paused timers retain the remaining seconds', () {
    const session = CookingSession(
      stepId: 'one', remainingSeconds: 42, timerStepId: 'one',
    );
    expect(session.remainingAt(90000000), 42);
  });

  test('corrupt timer fields preserve independent step and completion state', () {
    final valid = <String, dynamic>{
      'stepId': 'cook',
      'completedStepIds': ['wash'],
      'timerStepId': 'cook',
      'remainingSeconds': 30,
      'deadlineEpochMs': 100000,
    };
    for (final invalid in <Map<String, dynamic>>[
      {'timerStepId': 7},
      {'timerStepId': ''},
      {'remainingSeconds': '30'},
      {'remainingSeconds': -1},
      {'remainingSeconds': 1.5},
      {'remainingSeconds': double.infinity},
      {'deadlineEpochMs': '100000'},
      {'deadlineEpochMs': -1},
      {'deadlineEpochMs': double.nan},
    ]) {
      final session = CookingSession.fromJson({...valid, ...invalid});
      expect(session.stepId, 'cook', reason: '$invalid');
      expect(session.completedStepIds, ['wash'], reason: '$invalid');
      expect(session.timerStepId, isNull, reason: '$invalid');
      expect(session.remainingSeconds, isNull, reason: '$invalid');
      expect(session.deadlineEpochMs, isNull, reason: '$invalid');
    }
  });

  test('whole numeric legacy timer and paused timer remain compatible', () {
    final session = CookingSession.fromJson({
      'stepId': 'cook', 'timerStepId': 'cook', 'remainingSeconds': 30.0,
    });
    expect(session.timerStepId, 'cook');
    expect(session.remainingSeconds, 30);
    expect(session.remainingAt(100000), 30);
    expect(session.deadlineEpochMs, isNull);
  });

  test('historic/corrupt progress never invents steps', () {
    final session = CookingSession.fromJson({
      'stepId': '', 'completedStepIds': ['step_1', 42, null],
    });
    expect(session.completedStepIds, ['step_1']);
    expect(session.remainingAt(0), isNull);
  });
}
