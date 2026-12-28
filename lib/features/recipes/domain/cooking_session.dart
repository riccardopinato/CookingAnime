class CookingSession {
  const CookingSession({
    required this.stepId,
    this.completedStepIds = const [],
    this.timerStepId,
    this.remainingSeconds,
    this.deadlineEpochMs,
  });

  final String stepId;
  final List<String> completedStepIds;
  final String? timerStepId;
  final int? remainingSeconds;
  final int? deadlineEpochMs;

  int? remainingAt(int nowEpochMs) {
    final remaining = remainingSeconds;
    if (remaining == null) return null;
    if (deadlineEpochMs == null) return remaining;
    final left = ((deadlineEpochMs! - nowEpochMs) / 1000).ceil();
    return left.clamp(0, remaining).toInt();
  }

  Map<String, dynamic> toJson() => {
    'stepId': stepId,
    'completedStepIds': completedStepIds,
    if (timerStepId != null) 'timerStepId': timerStepId,
    if (remainingSeconds != null) 'remainingSeconds': remainingSeconds,
    if (deadlineEpochMs != null) 'deadlineEpochMs': deadlineEpochMs,
  };

  static int? _nonnegativeInt(Object? value) {
    if (value is! num || !value.isFinite || value < 0) return null;
    final integer = value.toInt();
    return integer >= 0 && integer == value ? integer : null;
  }

  factory CookingSession.fromJson(Map<String, dynamic> json) {
    final completed = json['completedStepIds'];
    final rawTimerId = json['timerStepId'];
    final timerId = rawTimerId is String ? rawTimerId : null;
    final remaining = _nonnegativeInt(json['remainingSeconds']);
    final rawDeadline = json['deadlineEpochMs'];
    final deadline = _nonnegativeInt(rawDeadline);
    // Timer corruption is independent of valid step/completion history.
    // A malformed deadline must not silently become a paused timer.
    final validTimer = timerId != null && timerId.isNotEmpty &&
        remaining != null && (rawDeadline == null || deadline != null);
    return CookingSession(
      stepId: json['stepId'] is String ? json['stepId'] as String : '',
      completedStepIds: completed is List
          ? completed.whereType<String>().toList(growable: false)
          : const [],
      timerStepId: validTimer ? timerId : null,
      remainingSeconds: validTimer ? remaining : null,
      deadlineEpochMs: validTimer ? deadline : null,
    );
  }
}
