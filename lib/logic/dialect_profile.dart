import '../data/cities.dart';

/// Spoken Arabic register derived from the user's city / GPS position.
/// The coach (المرشد) should sound like someone from their own place —
/// not always Egyptian, regardless of where the user lives.
enum Dialect {
  egyptian, // مصر — عامية مصرية
  hijazi, // الحجاز — لهجة حجازية/سعودية
  gulf, // الخليج — خليجية
  levantine, // الشام — شامية
  algerian, // الجزائر — دارجة جزائرية
  moroccan, // المغرب — دارجة مغربية
  tunisian, // تونس — لهجة تونسية
  libyan, // ليبيا — لهجة ليبية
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
      case 'algiers':
      case 'oran':
        return Dialect.algerian;
      case 'casablanca':
      case 'rabat':
      case 'marrakech':
        return Dialect.moroccan;
      case 'tunis':
      case 'sfax':
        return Dialect.tunisian;
      case 'tripoli':
      case 'benghazi':
        return Dialect.libyan;
      default:
        return Dialect.formal;
    }
  }

  /// Same regional boxes as methodFor() in cities.dart (plus Maghreb splits).
  /// Order matters: smaller country boxes first so Oran ≠ Casablanca.
  static Dialect _dialectForLatLng(double lat, double lng) {
    bool box(double la1, double la2, double lo1, double lo2) =>
        lat >= la1 && lat <= la2 && lng >= lo1 && lng <= lo2;
    // Gaza, inside the Egyptian box
    if (box(31.2, 31.7, 34.25, 34.9)) return Dialect.levantine;
    // Egypt
    if (box(22, 31.7, 24.7, 34.9)) return Dialect.egyptian;
    // Libya (east of Tunisia, west of Egypt)
    if (box(19.5, 33.5, 11.7, 24.6)) return Dialect.libyan;
    // Tunisia (narrow Mediterranean strip)
    if (box(30.0, 37.6, 7.5, 11.7)) return Dialect.tunisian;
    // Morocco (west, incl. Atlantic coast) — before Algeria because of overlap
    if (box(27.5, 36.1, -13.2, -1.0)) return Dialect.moroccan;
    // Algeria (between Morocco and Tunisia)
    if (box(18.9, 37.5, -8.7, 7.5)) return Dialect.algerian;
    // Palestine and western Jordan, then Lebanon and Syria: before Hejaz,
    // whose box reaches over them
    if (box(29.4, 33.4, 34.2, 36.3) || box(32.0, 37.4, 34.9, 42.0)) return Dialect.levantine;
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
      case Dialect.algerian:
        return 'رد بالدارجة الجزائرية اللطيفة، بأسلوب أخ كبير طيب، قريب من $cityLabelAr. كلمات بسيطة مثل: لاباس، بزاف، دابا، واش، شنو، كاين.';
      case Dialect.moroccan:
        return 'رد بالدارجة المغربية اللطيفة، بأسلوب أخ كبير طيب، قريب من $cityLabelAr. كلمات بسيطة مثل: لاباس، بزاف، دابا، واش، شنو، صحة.';
      case Dialect.tunisian:
        return 'رد باللهجة التونسية اللطيفة، بأسلوب أخ كبير طيب، قريب من $cityLabelAr. كلمات بسيطة مثل: لاباس، برشا، توّا، شنوة، فمّة.';
      case Dialect.libyan:
        return 'رد باللهجة الليبية اللطيفة، بأسلوب أخ كبير طيب، قريب من $cityLabelAr. كلمات بسيطة مثل: لاباس، توّا، شنو، هكي.';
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
      case Dialect.algerian:
        return 'جزائرية';
      case Dialect.moroccan:
        return 'مغربية';
      case Dialect.tunisian:
        return 'تونسية';
      case Dialect.libyan:
        return 'ليبية';
      case Dialect.formal:
        return 'فصحى';
    }
  }

  /// Home-page greeting in the local register (falls back to فصحى labels).
  String greetingFor(DateTime now, String lang) {
    if (lang != 'ar') {
      final hr = now.hour;
      if (hr < 12) return 'Good morning';
      if (hr < 17) return 'Good afternoon';
      return 'Good evening';
    }
    final hr = now.hour;
    final period = hr < 12 ? 0 : (hr < 17 ? 1 : 2);
    switch (dialect) {
      case Dialect.algerian:
      case Dialect.moroccan:
        return const [
          'صباح الخير، لاباس؟',
          'طاب نهارك، لاباس؟',
          'مساء الخير، لاباس؟',
        ][period];
      case Dialect.tunisian:
        return const [
          'صباح الخير، لاباس؟',
          'نهارك مبروك، لاباس؟',
          'مساء الخير، لاباس؟',
        ][period];
      case Dialect.libyan:
        return const [
          'صباح الخير',
          'نهارك مبروك',
          'مساء الخير',
        ][period];
      case Dialect.egyptian:
      case Dialect.hijazi:
      case Dialect.gulf:
      case Dialect.levantine:
      case Dialect.formal:
        return const ['صباح الخير', 'طاب يومك', 'مساء الخير'][period];
    }
  }

  /// Mood question in the local register (grandmother-plain, one line).
  String moodAsk(String lang, {bool short = false}) {
    if (lang != 'ar') {
      return short ? 'How are you feeling?' : 'How are you feeling? Tap one for each part of the day.';
    }
    switch (dialect) {
      case Dialect.egyptian:
        return short ? 'عامل إيه النهارده؟' : 'عامل إيه؟ اختار وش لكل جزء من اليوم.';
      case Dialect.hijazi:
        return short ? 'كيف كان يومك؟' : 'كيف كان يومك؟ اختر وجهاً لكل جزء من اليوم.';
      case Dialect.gulf:
        return short ? 'شلون كان يومك؟' : 'شلون كان يومك؟ اختر وجهاً لكل جزء من اليوم.';
      case Dialect.levantine:
        return short ? 'كيف كان نهارك؟' : 'كيف كان نهارك؟ اختر وجهاً لكل جزء من اليوم.';
      case Dialect.algerian:
        return short ? 'لاباس على نهارك؟' : 'لاباس؟ اختار وش لكل جزء من النهار.';
      case Dialect.moroccan:
        return short ? 'لاباس على نهارك؟' : 'لاباس؟ اختار وش لكل جزء من النهار.';
      case Dialect.tunisian:
        return short ? 'شنوة أحوال نهارك؟' : 'شنوة أحوال نهارك؟ اختار وجه لكل جزء من النهار.';
      case Dialect.libyan:
        return short ? 'كيف كان نهارك؟' : 'لاباس؟ اختار وش لكل جزء من النهار.';
      case Dialect.formal:
        return short ? 'كيف حالك اليوم؟' : 'كيف كان يومك؟ اختر وجهًا لكل جزء من اليوم.';
    }
  }
}
