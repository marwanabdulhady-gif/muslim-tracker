import '../data/cities.dart';

/// Spoken Arabic register derived from the user's city / GPS position.
/// The coach (المرشد) should sound like someone from their own place —
/// not always Egyptian, regardless of where the user lives.
enum Dialect {
  egyptian, // مصر — عامية مصرية
  hijazi, // الحجاز — لهجة حجازية/سعودية
  gulf, // الخليج — خليجية
  levantine, // الشام — شامية
  formal, // فصحى هادئة (fallback / elders)
}

class DialectProfile {
  final Dialect dialect;
  final String cityLabelAr;
  final String cityLabelEn;

  const DialectProfile({
    required this.dialect,
    required this.cityLabelAr,
    required this.cityLabelEn,
  });

  /// Map a picked city (or GPS custom city) to a dialect.
  factory DialectProfile.fromCity(City city) {
    if (city.isCustom) {
      return DialectProfile(
        dialect: _dialectForLatLng(city.lat, city.lng),
        cityLabelAr: city.ar,
        cityLabelEn: city.en,
      );
    }
    return DialectProfile(
      dialect: _dialectForCityId(city.id),
      cityLabelAr: city.ar,
      cityLabelEn: city.en,
    );
  }

  static Dialect _dialectForCityId(String id) {
    switch (id) {
      case 'cairo':
      case 'giza':
      case 'alexandria':
      case 'benha':
      case 'mansoura':
      case 'assiut':
        return Dialect.egyptian;
      case 'makkah':
      case 'jeddah':
      case 'madinah':
      case 'taif':
        return Dialect.hijazi;
      case 'riyadh':
      case 'dammam':
      case 'abha':
      case 'kuwait':
      case 'doha':
      case 'manama':
      case 'muscat':
      case 'dubai':
      case 'abudhabi':
        return Dialect.gulf;
      case 'amman':
        return Dialect.levantine;
      default:
        return Dialect.formal;
    }
  }

  /// Same regional boxes as methodFor() in cities.dart.
  static Dialect _dialectForLatLng(double lat, double lng) {
    bool box(double la1, double la2, double lo1, double lo2) =>
        lat >= la1 && lat <= la2 && lng >= lo1 && lng <= lo2;
    // Egypt
    if (box(22, 31.7, 24.7, 34.9)) return Dialect.egyptian;
    // Hejaz / western Saudi
    if (box(16, 32.5, 34.5, 42.0)) return Dialect.hijazi;
    // Gulf
    if (box(16, 32.5, 42.0, 60.0)) return Dialect.gulf;
    // Levant / Iraq
    if (box(29, 38, 34.0, 42.0)) return Dialect.levantine;
    return Dialect.formal;
  }

  /// Sentence the local coach appends to its system prompt (Arabic path).
  /// English users get a neutral warm English voice.
  String coachVoiceAr() {
    switch (dialect) {
      case Dialect.egyptian:
        return 'رد بالعامية المصرية، بأسلوب أخ كبير طيب، قريب من $cityLabelAr.';
      case Dialect.hijazi:
        return 'رد باللهجة الحجازية/السعودية اللطيفة، بأسلوب أخ كبير طيب، قريب من $cityLabelAr.';
      case Dialect.gulf:
        return 'رد باللهجة الخليجية اللطيفة، بأسلوب أخ كبير طيب، قريب من $cityLabelAr.';
      case Dialect.levantine:
        return 'رد باللهجة الشامية/اللبنانية اللطيفة، بأسلوب أخ كبير طيب، قريب من $cityLabelAr.';
      case Dialect.formal:
        return 'رد بالعربية الفصحى المبسطة الدافئة، بأسلوب أخ كبير طيب.';
    }
  }

  /// Prompt fragment for the cloud coach edge function.
  String coachVoicePrompt({required bool arabic}) {
    if (!arabic) {
      return 'Voice: warm, plain English (user is in $cityLabelEn).';
    }
    return coachVoiceAr();
  }

  String get code => dialect.name;

  /// Short human label for UI chips (Arabic / English).
  String label(String lang) {
    if (lang != 'ar') return dialect.name;
    switch (dialect) {
      case Dialect.egyptian:
        return 'مصرية';
      case Dialect.hijazi:
        return 'حجازية';
      case Dialect.gulf:
        return 'خليجية';
      case Dialect.levantine:
        return 'شامية';
      case Dialect.formal:
        return 'فصحى';
    }
  }
}
