/// A small, honest planning layer for the body, not a medical model.
///
/// Values arrive either typed by the person ([VitalityInputSource.manual])
/// or read from the phone's health store and explicitly confirmed by the
/// person before saving ([VitalityInputSource.platform], see
/// logic/health_source.dart). Nothing is read or saved silently. A zero
/// sleep value means "unknown", never "no sleep".
library;

import '../l10n/generated/app_localizations_gen.dart';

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

  static const unavailable =
      VitalityDay(source: VitalityInputSource.unavailable);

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

/// Which suggestion this is, as a type — the copy switch in [VitalityCopy]
/// is exhaustive over it, so a new kind cannot ship without its strings in
/// both locales (a missing ARB key is a compile error, nullable-getter:
/// false). This replaces carrying localization keys as string data.
enum VitalitySuggestionKind { unavailable, stretch, walk, strength }

class VitalitySuggestion {
  final VitalityActivity activity;
  final int minutes;
  final VitalitySuggestionKind kind;
  final bool available;

  const VitalitySuggestion({
    required this.activity,
    required this.minutes,
    required this.kind,
    this.available = true,
  });

  static const unavailable = VitalitySuggestion(
    activity: VitalityActivity.walking,
    minutes: 0,
    kind: VitalitySuggestionKind.unavailable,
    available: false,
  );
}

/// Suggestion copy, resolved through the generated localizations (typed
/// gen-l10n, same pattern as FatigueCopy). Wording is unchanged from the
/// legacy map — parity is asserted byte-for-byte in
/// test/l10n_typed_migration_test.dart, baked minute counts included.
class VitalityCopy {
  static String title(VitalitySuggestion s,
          {required AppLocalizationsGen l10n}) =>
      switch (s.kind) {
        VitalitySuggestionKind.unavailable => l10n.vitalityUnavailable,
        VitalitySuggestionKind.stretch => l10n.vitalityStretch,
        VitalitySuggestionKind.walk => l10n.vitalityWalk,
        VitalitySuggestionKind.strength => l10n.vitalityStrength,
      };

  static String body(VitalitySuggestion s,
          {required AppLocalizationsGen l10n}) =>
      switch (s.kind) {
        VitalitySuggestionKind.unavailable => l10n.vitalityUnavailableBody,
        VitalitySuggestionKind.stretch => l10n.vitalityStretchBody,
        VitalitySuggestionKind.walk => l10n.vitalityWalkBody,
        VitalitySuggestionKind.strength => l10n.vitalityStrengthBody,
      };
}

/// A gentle suggestion, never a diagnosis or an automatic plan change.
///
/// Fasting or a short known sleep period offers the smallest movement option.
/// Strength is never inferred from a burst of steps or exercise: the person
/// must choose it separately. These are product heuristics, not medical advice.
VitalitySuggestion vitalitySuggestion(VitalityDay day) {
  if (day.source == VitalityInputSource.unavailable)
    return VitalitySuggestion.unavailable;
  final shortKnownSleep = day.sleepMinutes > 0 && day.sleepMinutes < 360;
  if (day.fasting || shortKnownSleep) {
    return const VitalitySuggestion(
      activity: VitalityActivity.stretching,
      minutes: 3,
      kind: VitalitySuggestionKind.stretch,
    );
  }
  return const VitalitySuggestion(
    activity: VitalityActivity.walking,
    minutes: 15,
    kind: VitalitySuggestionKind.walk,
  );
}

/// The optional strength path is always a separate, explicit choice.
const VitalitySuggestion vitalityStrengthSuggestion = VitalitySuggestion(
  activity: VitalityActivity.strength,
  minutes: 20,
  kind: VitalitySuggestionKind.strength,
);
