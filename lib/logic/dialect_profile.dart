import '../data/cities.dart';
import 'customs.dart';

/// How the coach (المرشد) speaks Arabic. The user picks it in Settings;
/// Egyptian until they do. Where someone lives doesn't tell how they talk, so
/// the city only decides which one is offered first after it.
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

  /// The dialect the user picked, wherever they are.
  const DialectProfile.of(this.dialect)
      : cityLabelAr = '',
        cityLabelEn = '';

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
  ///
  /// The example words were checked against people's own speech, not guessed:
  /// Algiers and Damascus in the PADIC corpus, the dictionary
  /// awras/algerian-darija-dictionary-v1, a ledger approved by a native Libyan
  /// speaker (it rejects كيفاش and وقتاش), and published word lists for the rest.
  String coachVoiceAr({bool her = false}) {
    final who = her ? 'بأسلوب أخت كبيرة طيبة، وكلّمها بصيغة المؤنث' : 'بأسلوب أخ كبير طيب، وكلّمه بصيغة المذكر';
    final voice = switch (dialect) {
      Dialect.egyptian => 'رد بالعامية المصرية، $who. كلمات مثل: إيه، ليه، دلوقتي، أوي، كويس، عايز.',
      Dialect.hijazi => 'رد باللهجة الحجازية اللطيفة، $who. كلمات مثل: إيش، ليش، فين، دحين، مرّة (بمعنى جدًا)، أبغى.',
      Dialect.gulf => 'رد باللهجة الخليجية اللطيفة، $who. كلمات مثل: شلونك، ليش، وين، وايد، زين، أبي.',
      Dialect.levantine => 'رد باللهجة الشامية اللطيفة، $who. كلمات مثل: شو، ليش، هلّق، كتير، منيح، بدّي.',
      Dialect.algerian => 'رد بالدارجة الجزائرية اللطيفة، $who. كلمات مثل: واش، علاش، كيفاش، ضرك (الآن)، بزاف، مليح، كاين. لا تستعمل كلمات مغربية مثل: دابا، شنو.',
      Dialect.moroccan => 'رد بالدارجة المغربية اللطيفة، $who. كلمات مثل: شنو، علاش، دابا، بزاف، مزيان، واخا.',
      Dialect.tunisian => 'رد باللهجة التونسية اللطيفة، $who. كلمات مثل: شنوّة، علاش، توّا، برشا، باهي، يعيشك.',
      Dialect.libyan => 'رد باللهجة الليبية اللطيفة، $who. كلمات مثل: شنو، علاش، توّا، هلبة، باهي، على خاطر، نبي. لا تستعمل: كيفاش، وقتاش، زادة، برشا.',
      Dialect.formal => 'رد بالعربية الفصحى المبسطة الدافئة، $who.',
    };
    return '$voice ${Customs.of(dialect).forCoach}';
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
  String moodAsk(String lang, {bool short = false, bool her = false}) {
    final said = _moodAsk(lang, short: short);
    if (!her || lang != 'ar') return said;
    return said.replaceFirst('عامل ', 'عاملة ').replaceFirst('واش راك ', 'واش راكي ').replaceFirst('كيداير ', 'كيدايرة ').replaceFirst(RegExp('اختا?ر '), 'اختاري ');
  }

  String _moodAsk(String lang, {required bool short}) {
    if (lang != 'ar') {
      return short ? 'How are you feeling?' : 'How are you feeling? Tap one for each part of the day.';
    }
    switch (dialect) {
      case Dialect.egyptian:
        return short ? 'عامل إيه النهارده؟' : 'عامل إيه؟ اختار وش لكل جزء من اليوم.';
      case Dialect.hijazi:
        return short ? 'كيف كان يومك؟' : 'كيف كان يومك؟ اختار وجه لكل جزء من اليوم.';
      case Dialect.gulf:
        return short ? 'شلون كان يومك؟' : 'شلون كان يومك؟ اختار وجه لكل جزء من اليوم.';
      case Dialect.levantine:
        return short ? 'كيف كان نهارك؟' : 'كيف كان نهارك؟ اختار وجه لكل جزء من اليوم.';
      case Dialect.algerian:
        return short ? 'واش راك اليوم؟' : 'واش راك اليوم؟ لاباس؟ اختار وجه لكل جزء من النهار.';
      case Dialect.moroccan:
        return short ? 'كيداير اليوم؟' : 'كيداير اليوم؟ لاباس؟ اختار وجه لكل جزء من النهار.';
      case Dialect.tunisian:
        return short ? 'شنوة أحوال نهارك؟' : 'شنوة أحوال نهارك؟ اختار وجه لكل جزء من النهار.';
      case Dialect.libyan:
        return short ? 'كيف كان نهارك؟' : 'كيف كان نهارك؟ اختار وجه لكل جزء من النهار.';
      case Dialect.formal:
        return short ? 'كيف حالك اليوم؟' : 'كيف كان يومك؟ اختر وجهًا لكل جزء من اليوم.';
    }
  }
}
