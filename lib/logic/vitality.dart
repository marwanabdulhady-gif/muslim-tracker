library;

/// A small, honest planning layer for the body, not a medical model.
///
/// Values arrive either typed by the person ([VitalityInputSource.manual])
/// or read from the phone's health store and explicitly confirmed by the
/// person before saving ([VitalityInputSource.platform], see
/// logic/health_source.dart). Nothing is read or saved silently. A zero
/// sleep value means "unknown", never "no sleep".
enum VitalityActivity { walking, stretching, strength }

enum VitalityInputSource { manual, platform, unavailable }

class VitalityDay {
  final int steps;
  final int sleepMinutes;
  final int exerciseMinutes;
  final bool fasting;
  final VitalityInputSource source;

  const VitalityDay({
    this.steps = 0,
    this.sleepMinutes = 0,
    this.exerciseMinutes = 0,
    this.fasting = false,
    this.source = VitalityInputSource.manual,
  });

  static const unavailable = VitalityDay(source: VitalityInputSource.unavailable);

  Map<String, Object> toMap() => <String, Object>{
        'steps': steps,
        'sleepMinutes': sleepMinutes,
        'exerciseMinutes': exerciseMinutes,
        'fasting': fasting,
        'source': source.name,
      };

  static VitalityDay? fromMap(Object? raw) {
    if (raw is! Map) return null;
    int? number(String key) {
      final value = raw[key];
      if (value is! num) return null;
      if (value < 0) return null;
      return value.toInt();
    }

    final steps = number('steps');
    final sleep = number('sleepMinutes');
    final exercise = number('exerciseMinutes');
    if (steps == null || sleep == null || exercise == null) return null;
    final fasting = raw['fasting'];
    if (fasting is! bool) return null;
    final source = switch (raw['source']) {
      'manual' => VitalityInputSource.manual,
      'platform' => VitalityInputSource.platform,
      'unavailable' => VitalityInputSource.unavailable,
      _ => null,
    };
    if (source == null) return null;
    return VitalityDay(
      steps: steps,
      sleepMinutes: sleep,
      exerciseMinutes: exercise,
      fasting: fasting,
      source: source,
    );
  }
}

class VitalitySuggestion {
  final VitalityActivity activity;
  final int minutes;
  final String titleKey;
  final String bodyKey;
  final bool available;

  const VitalitySuggestion({
    required this.activity,
    required this.minutes,
    required this.titleKey,
    required this.bodyKey,
    this.available = true,
  });

  static const unavailable = VitalitySuggestion(
    activity: VitalityActivity.walking,
    minutes: 0,
    titleKey: 'vitalityUnavailable',
    bodyKey: 'vitalityUnavailableBody',
    available: false,
  );
}

/// A gentle suggestion, never a diagnosis or an automatic plan change.
///
/// Fasting or a short known sleep period offers the smallest movement option.
/// Strength is never inferred from a burst of steps or exercise: the person
/// must choose it separately. These are product heuristics, not medical advice.
VitalitySuggestion vitalitySuggestion(VitalityDay day) {
  if (day.source == VitalityInputSource.unavailable) return VitalitySuggestion.unavailable;
  final shortKnownSleep = day.sleepMinutes > 0 && day.sleepMinutes < 360;
  if (day.fasting || shortKnownSleep) {
    return const VitalitySuggestion(
      activity: VitalityActivity.stretching,
      minutes: 3,
      titleKey: 'vitalityStretch',
      bodyKey: 'vitalityStretchBody',
    );
  }
  return const VitalitySuggestion(
    activity: VitalityActivity.walking,
    minutes: 15,
    titleKey: 'vitalityWalk',
    bodyKey: 'vitalityWalkBody',
  );
}

/// The optional strength path is always a separate, explicit choice.
const VitalitySuggestion vitalityStrengthSuggestion = VitalitySuggestion(
  activity: VitalityActivity.strength,
  minutes: 20,
  titleKey: 'vitalityStrength',
  bodyKey: 'vitalityStrengthBody',
);
