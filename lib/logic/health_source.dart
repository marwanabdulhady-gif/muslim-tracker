import 'ai_deep_link.dart' show AssistantHealthDraft;
import 'vitality.dart';

/// Native health reading (backlog item 3: "صحة بتتقرأ لوحدها").
///
/// The contract is deliberately narrow and confirmation-first, matching the
/// add-health deep link that already ships: a source may *propose* today's
/// steps / sleep / exercise, the person confirms in-app, and only then is
/// anything saved (with [VitalityInputSource.platform] provenance). Reading
/// happens only after an explicit tap — never in the background, never on
/// app start — and values stay on the phone (vitalityDay is not backed up).
///
/// Implementations: services/platform_health_source.dart (MethodChannel to
/// Health Connect / HealthKit native handlers). Until the native side is
/// wired and entitled, it honestly reports [HealthAvailability.notWired]
/// instead of pretending; manual entry and add-health links keep working.
enum HealthAvailability {
  /// Native store present and readable (permission may still be needed).
  available,

  /// Health Connect provider app is not installed / not usable (Android).
  providerMissing,

  /// Channel exists but the native reader is not wired/entitled yet.
  notWired,

  /// This platform has no health store we read (web, desktop, tests).
  notSupported,

  /// The person said no (or the OS will not say — iOS hides read denial,
  /// which surfaces as an empty reading instead).
  permissionDenied,

  /// Native side answered something we do not understand, or errored.
  unknown,
}

/// One day's aggregate health numbers. Null means "unknown" (the store had
/// no value, or no permission for that type) — never zero.
class HealthDayReading {
  final int? steps;
  final int? sleepMinutes;
  final int? exerciseMinutes;

  /// Local midnight of the day these aggregates describe, and when the
  /// native side read them, when it reports them (optional `dayStartMs` /
  /// `readAtMs` in the channel reply). Null on replies from native handlers
  /// that do not send them yet — those are accepted as before, but a reply
  /// that *does* carry timestamps is held to them: yesterday's aggregate or
  /// a future-dated one must never be proposed as today.
  final DateTime? dayStart;
  final DateTime? readAt;

  const HealthDayReading({
    this.steps,
    this.sleepMinutes,
    this.exerciseMinutes,
    this.dayStart,
    this.readAt,
  });

  /// Clock skew tolerated between the native timestamp and Dart's clock
  /// before a reading counts as future-dated.
  static const maxClockSkew = Duration(minutes: 5);

  /// Cadence ceiling for the elapsed-time plausibility guard: sustained
  /// sprinting is under ~200 steps/min, so more than this since midnight
  /// means the aggregate is not really today's.
  static const maxStepsPerMinute = 300;

  // Same bounds as the add-health deep link (ai_deep_link.dart): a native
  // reply outside them is corrupt, not a value to trust.
  static const maxSteps = 200000;
  static const maxMinutes = 1440;

  bool get isEmpty =>
      steps == null && sleepMinutes == null && exerciseMinutes == null;

  /// Validates an untrusted native reply. Any present-but-invalid field
  /// rejects the whole reading rather than guessing; absent/null fields
  /// stay unknown. [now] is injectable for tests.
  ///
  /// Guards beyond the absolute caps, all rejecting the whole reply:
  /// non-finite numbers (NaN would otherwise throw in `round()`), a
  /// `dayStartMs` that is not today's local midnight (stale or future
  /// day), a `readAtMs` in the future beyond [maxClockSkew] or before the
  /// day started, and — when the window is known — exercise longer than
  /// the day so far or steps faster than [maxStepsPerMinute] sustained.
  /// A zero sleep is "unknown", never "no sleep" (vitality.dart), so it
  /// normalises to null instead of proposing to overwrite a real value.
  static HealthDayReading? fromMap(Object? raw, {DateTime? now}) {
    if (raw is! Map) return null;
    final at = now ?? DateTime.now();
    var invalid = false;
    int? value(String key, int max) {
      final v = raw[key];
      if (v == null) return null;
      if (v is! num || !v.isFinite || v < 0 || v > max) {
        invalid = true;
        return null;
      }
      return v.round();
    }

    DateTime? stamp(String key) {
      final v = raw[key];
      if (v == null) return null;
      if (v is! num || !v.isFinite) {
        invalid = true;
        return null;
      }
      return DateTime.fromMillisecondsSinceEpoch(v.round());
    }

    final dayStart = stamp('dayStartMs');
    final readAt = stamp('readAtMs');
    final today = DateTime(at.year, at.month, at.day);
    if (dayStart != null && dayStart != today) invalid = true;
    if (readAt != null &&
        (readAt.isAfter(at.add(maxClockSkew)) || readAt.isBefore(today))) {
      invalid = true;
    }

    var sleep = value('sleepMinutes', maxMinutes);
    if (sleep == 0) sleep = null;
    final reading = HealthDayReading(
      steps: value('steps', maxSteps),
      sleepMinutes: sleep,
      exerciseMinutes: value('exerciseMinutes', maxMinutes),
      dayStart: dayStart,
      readAt: readAt,
    );
    if (invalid || reading.isEmpty) return null;
    if (readAt != null) {
      final elapsedMinutes =
          readAt.difference(today).inMinutes + maxClockSkew.inMinutes;
      if ((reading.exerciseMinutes ?? 0) > elapsedMinutes) return null;
      if ((reading.steps ?? 0) > elapsedMinutes * maxStepsPerMinute) {
        return null;
      }
    }
    return reading;
  }

  /// True when this reading carries no usable signal: every present field
  /// is zero. Stores report zeros when permission was denied (iOS hides
  /// read denial) or nothing was recorded, so an all-zero aggregate must
  /// not be proposed over values the person already saved.
  bool get isAllZero =>
      !isEmpty &&
      (steps ?? 0) == 0 &&
      (sleepMinutes ?? 0) == 0 &&
      (exerciseMinutes ?? 0) == 0;

  /// True when confirming this reading would change nothing over [saved]:
  /// every present field already equals the saved value, which itself came
  /// from a confirmed platform reading. This is the duplicate-proposal
  /// guard — re-reading the same numbers must not re-ask for confirmation.
  bool isAlreadySavedIn(VitalityDay saved) =>
      saved.source == VitalityInputSource.platform &&
      (steps == null || steps == saved.steps) &&
      (sleepMinutes == null || sleepMinutes == saved.sleepMinutes) &&
      (exerciseMinutes == null || exerciseMinutes == saved.exerciseMinutes);

  @override
  bool operator ==(Object other) =>
      other is HealthDayReading &&
      other.steps == steps &&
      other.sleepMinutes == sleepMinutes &&
      other.exerciseMinutes == exerciseMinutes &&
      other.dayStart == dayStart &&
      other.readAt == readAt;

  @override
  int get hashCode =>
      Object.hash(steps, sleepMinutes, exerciseMinutes, dayStart, readAt);

  /// The same proposal shape the add-health link produces, so both paths
  /// share one confirmation sheet.
  AssistantHealthDraft toAssistantDraft() => AssistantHealthDraft(
        steps: steps,
        sleepMinutes: sleepMinutes,
        exerciseMinutes: exerciseMinutes,
      );

  /// Merges over what is already saved today: unknown fields keep the
  /// current value, and fasting (which no health store knows) is preserved.
  VitalityDay mergedInto(VitalityDay current) => VitalityDay(
        steps: steps ?? current.steps,
        sleepMinutes: sleepMinutes ?? current.sleepMinutes,
        exerciseMinutes: exerciseMinutes ?? current.exerciseMinutes,
        fasting: current.fasting,
        source: VitalityInputSource.platform,
      );
}

/// A source of today's health aggregates. Implementations must not throw:
/// every failure is an availability value, false, or null.
abstract interface class HealthSource {
  Future<HealthAvailability> availability();

  /// Asks the OS for read permission. True means "you may try reading";
  /// on iOS the OS does not reveal read denial, so a true here can still
  /// yield an empty reading.
  Future<bool> requestPermission();

  /// Today's aggregates, or null when unavailable/denied/empty.
  Future<HealthDayReading?> readToday();
}

/// For platforms with no health store (and as a safe default in tests).
class UnavailableHealthSource implements HealthSource {
  const UnavailableHealthSource();

  @override
  Future<HealthAvailability> availability() async =>
      HealthAvailability.notSupported;

  @override
  Future<bool> requestPermission() async => false;

  @override
  Future<HealthDayReading?> readToday() async => null;
}

enum HealthProposalStatus { ready, unavailable, permissionDenied, empty }

/// Result of one user-initiated read attempt. Only [HealthProposalStatus.ready]
/// carries a draft, and that draft still requires human confirmation.
class HealthProposal {
  final HealthProposalStatus status;
  final AssistantHealthDraft? draft;

  /// The reading is identical to what is already saved today from a
  /// confirmed platform reading, so there is nothing new to confirm. The
  /// draft is still carried (status stays [HealthProposalStatus.ready]) so
  /// existing callers keep working; a caller that checks this flag can say
  /// "already up to date" instead of re-opening the confirmation sheet.
  final bool isDuplicate;

  const HealthProposal(this.status, [this.draft]) : isDuplicate = false;

  const HealthProposal.duplicate(this.draft)
      : status = HealthProposalStatus.ready,
        isDuplicate = true;
}

/// availability → permission → read, in that order, reading only when the
/// store is actually available and permission was granted. Pure
/// orchestration over [HealthSource] so the gate is unit-testable with a
/// fake; the UI shows the draft for confirmation and saves nothing itself.
/// In-flight proposals, keyed weakly by source: a double tap (or two
/// callers at once) shares one availability → permission → read run
/// instead of firing the OS permission prompt and the read twice.
final _inFlight = Expando<Future<HealthProposal>>('healthProposalInFlight');

/// [alreadySaved] is today's saved day, when the caller has it: a reading
/// identical to it comes back flagged [HealthProposal.isDuplicate].
/// [now] is injectable for tests.
Future<HealthProposal> proposeHealthReading(
  HealthSource source, {
  VitalityDay? alreadySaved,
  DateTime? now,
}) {
  final running = _inFlight[source];
  if (running != null) return running;
  final future = _propose(source, alreadySaved: alreadySaved, now: now);
  _inFlight[source] = future;
  // Clear only our own entry, and never let the cleanup future surface an
  // unhandled error (the caller owns the original future's result).
  void clear() {
    if (identical(_inFlight[source], future)) _inFlight[source] = null;
  }

  future.then((_) => clear(), onError: (_) => clear());
  return future;
}

Future<HealthProposal> _propose(
  HealthSource source, {
  VitalityDay? alreadySaved,
  DateTime? now,
}) async {
  final availability = await source.availability();
  if (availability == HealthAvailability.permissionDenied) {
    return const HealthProposal(HealthProposalStatus.permissionDenied);
  }
  if (availability != HealthAvailability.available) {
    return const HealthProposal(HealthProposalStatus.unavailable);
  }
  if (!await source.requestPermission()) {
    return const HealthProposal(HealthProposalStatus.permissionDenied);
  }
  final reading = await source.readToday();
  if (reading == null || reading.isEmpty || reading.isAllZero) {
    return const HealthProposal(HealthProposalStatus.empty);
  }
  // A reading that names a different day (stale cache, timezone slip in a
  // native handler, a fake in a test) is not today's numbers, whatever its
  // values: proposing it would save yesterday as today. Same for a
  // future-dated read.
  final at = now ?? DateTime.now();
  final dayStart = reading.dayStart;
  if (dayStart != null && dayStart != DateTime(at.year, at.month, at.day)) {
    return const HealthProposal(HealthProposalStatus.empty);
  }
  if (reading.readAt != null &&
      reading.readAt!.isAfter(at.add(HealthDayReading.maxClockSkew))) {
    return const HealthProposal(HealthProposalStatus.empty);
  }
  final draft = reading.toAssistantDraft();
  if (alreadySaved != null && reading.isAlreadySavedIn(alreadySaved)) {
    return HealthProposal.duplicate(draft);
  }
  return HealthProposal(HealthProposalStatus.ready, draft);
}
