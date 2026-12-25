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

  const HealthDayReading({this.steps, this.sleepMinutes, this.exerciseMinutes});

  // Same bounds as the add-health deep link (ai_deep_link.dart): a native
  // reply outside them is corrupt, not a value to trust.
  static const maxSteps = 200000;
  static const maxMinutes = 1440;

  bool get isEmpty =>
      steps == null && sleepMinutes == null && exerciseMinutes == null;

  /// Validates an untrusted native reply. Any present-but-invalid field
  /// rejects the whole reading rather than guessing; absent/null fields
  /// stay unknown.
  static HealthDayReading? fromMap(Object? raw) {
    if (raw is! Map) return null;
    var invalid = false;
    int? value(String key, int max) {
      final v = raw[key];
      if (v == null) return null;
      if (v is! num || v < 0 || v > max) {
        invalid = true;
        return null;
      }
      return v.round();
    }

    final reading = HealthDayReading(
      steps: value('steps', maxSteps),
      sleepMinutes: value('sleepMinutes', maxMinutes),
      exerciseMinutes: value('exerciseMinutes', maxMinutes),
    );
    if (invalid || reading.isEmpty) return null;
    return reading;
  }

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
  const HealthProposal(this.status, [this.draft]);
}

/// availability → permission → read, in that order, reading only when the
/// store is actually available and permission was granted. Pure
/// orchestration over [HealthSource] so the gate is unit-testable with a
/// fake; the UI shows the draft for confirmation and saves nothing itself.
Future<HealthProposal> proposeHealthReading(HealthSource source) async {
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
  if (reading == null || reading.isEmpty) {
    return const HealthProposal(HealthProposalStatus.empty);
  }
  return HealthProposal(
    HealthProposalStatus.ready,
    reading.toAssistantDraft(),
  );
}
