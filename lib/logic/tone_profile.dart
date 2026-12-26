import '../models/user_role.dart';

/// Age band from the tone guides (دليل النبرة الحوارية — كراستي).
/// Four bands with different message length, humor ratio and anchors.
enum AgeGroup {
  teen, // 13–17 — ناشئ ومراهق
  youngAdult, // 18–29 — شاب/شابة في البداية
  adult, // 30–49 — رب أسرة / أم وسيدة بيت
  mature, // 50+ — ناضج وحكيم
}

/// Tone dimensions from both guides (men + women).
enum ToneKind {
  warmth, // دفء وحنان
  incitement, // ترغيب
  firmLove, // حزم محب
  wakingWarning, // ترهيب موقظ + توبة
  gentleHumor, // خفة ظل
}

/// Resolved voice for coach messages and nudges.
class ToneProfile {
  final AgeGroup age;
  final bool isFemale;
  final bool rukhsahActive; // women: menstruation/rest days (local only)

  const ToneProfile({
    required this.age,
    required this.isFemale,
    this.rukhsahActive = false,
  });

  /// Derive from the app's UserRole (child ≈ teen band).
  factory ToneProfile.fromRole(UserRole role, {bool rukhsahActive = false}) {
    switch (role) {
      case UserRole.child:
        return ToneProfile(age: AgeGroup.teen, isFemale: false, rukhsahActive: rukhsahActive);
      case UserRole.adultFemale:
        return ToneProfile(age: AgeGroup.adult, isFemale: true, rukhsahActive: rukhsahActive);
      case UserRole.adultMale:
        return ToneProfile(age: AgeGroup.adult, isFemale: false, rukhsahActive: rukhsahActive);
    }
  }

  /// Preferred message length in "lines" (1 = one short sentence).
  int get maxLines {
    switch (age) {
      case AgeGroup.teen:
        return 1;
      case AgeGroup.youngAdult:
        return 2;
      case AgeGroup.adult:
        return 2;
      case AgeGroup.mature:
        return 3;
    }
  }

  /// Humor share 0…1 ( guides: teen high, mature very low ).
  double get humorShare {
    switch (age) {
      case AgeGroup.teen:
        return 0.35;
      case AgeGroup.youngAdult:
        return 0.25;
      case AgeGroup.adult:
        return 0.12;
      case AgeGroup.mature:
        return 0.05;
    }
  }

  /// Whether the waking-warning register is appropriate (avoid scare for mature).
  bool get allowFirmWarning => age != AgeGroup.mature;

  /// Rukhsah (legal excuse) reframes worship — never a red streak screen.
  bool get reframesWorshipDuringRukhsah => isFemale && rukhsahActive;

  /// Tone kinds to prefer for this profile, strongest first.
  List<ToneKind> get preferredTones {
    switch (age) {
      case AgeGroup.teen:
        return const [ToneKind.warmth, ToneKind.gentleHumor, ToneKind.firmLove, ToneKind.incitement, ToneKind.wakingWarning];
      case AgeGroup.youngAdult:
        return const [ToneKind.incitement, ToneKind.warmth, ToneKind.firmLove, ToneKind.gentleHumor, ToneKind.wakingWarning];
      case AgeGroup.adult:
        return const [ToneKind.warmth, ToneKind.firmLove, ToneKind.incitement, ToneKind.gentleHumor, ToneKind.wakingWarning];
      case AgeGroup.mature:
        return const [ToneKind.warmth, ToneKind.incitement, ToneKind.firmLove, ToneKind.wakingWarning, ToneKind.gentleHumor];
    }
  }

  /// Pick a tone for a daily nudge: rotates by day-of-year so messages vary
  /// but stay inside the preferred list.
  ToneKind toneForDay(DateTime day) {
    final prefs = preferredTones;
    final idx = day.difference(DateTime(day.year)).inDays % prefs.length;
    return prefs[idx < 0 ? idx + prefs.length : idx];
  }

  /// Whether a given register is allowed (guards against scare language for
  /// elders and playful teasing during rukhsah).
  bool allows(ToneKind kind) {
    if (kind == ToneKind.wakingWarning && !allowFirmWarning) return false;
    if (rukhsahActive && kind == ToneKind.wakingWarning) return false;
    if (age == AgeGroup.mature && kind == ToneKind.gentleHumor) return false;
    return true;
  }

  Map<String, Object?> debugMap() => {
        'age': age.name,
        'female': isFemale,
        'rukhsah': rukhsahActive,
        'maxLines': maxLines,
        'humor': humorShare,
      };
}
