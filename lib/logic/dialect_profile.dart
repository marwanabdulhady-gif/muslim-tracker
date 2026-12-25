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
    // Hejaz / western Saudi
    if (box(16, 32.5, 34.5, 42.0)) return Dialect.hijazi;
    // Gulf
    if (box(16, 32.5, 42.0, 60.0)) return Dialect.gulf;
    // Levant / Iraq
    if (box(29, 38, 34.0, 42.0)) return Dialect.levantine;
    return Dialect.formal;
  }

  /// Sentence the local coach appends to its system prompt (Arabic path).
  ///
  /// [persona] is the relationship she chose in onboarding. It used to be
  /// hardcoded to «بأسلوب أخ كبير طيب» — "in the manner of a kind older
  /// brother" — for every user of the app, which is wrong for a woman, wrong
  /// for an elder, and wrong for anyone who wanted a friend. The dialect and
  /// the relationship are now separate and both hers.
  String coachVoiceAr({String? persona, bool female = false}) {
    final who = persona ??
        (female ? 'بأسلوب أخت كبيرة حنونة' : 'بأسلوب أخ كبير طيب');
    switch (dialect) {
      case Dialect.egyptian:
        return 'رد بالعامية المصرية، $who، قريب من $cityLabelAr.';
      case Dialect.hijazi:
        return 'رد باللهجة الحجازية/السعودية اللطيفة، $who، قريب من $cityLabelAr.';
      case Dialect.gulf:
        return 'رد باللهجة الخليجية اللطيفة، $who، قريب من $cityLabelAr.';
      case Dialect.levantine:
        return 'رد باللهجة الشامية/اللبنانية اللطيفة، $who، قريب من $cityLabelAr.';
      case Dialect.algerian:
        return 'رد بالدارجة الجزائرية اللطيفة، $who، قريب من $cityLabelAr. كلمات بسيطة مثل: لاباس، بزاف، دابا، واش، شنو، كاين.';
      case Dialect.moroccan:
        return 'رد بالدارجة المغربية اللطيفة، $who، قريب من $cityLabelAr. كلمات بسيطة مثل: لاباس، بزاف، دابا، واش، شنو، صحة.';
      case Dialect.tunisian:
        return 'رد باللهجة التونسية اللطيفة، $who، قريب من $cityLabelAr. كلمات بسيطة مثل: لاباس، برشا، توّا، شنوة، فمّة.';
      case Dialect.libyan:
        return 'رد باللهجة الليبية اللطيفة، $who، قريب من $cityLabelAr. كلمات بسيطة مثل: لاباس، توّا، شنو، هكي.';
      case Dialect.formal:
        return 'رد بالعربية الفصحى المبسطة الدافئة، $who.';
    }
  }

  /// Prompt fragment for the cloud coach edge function.
  ///
  /// Carries her chosen relationship too, so the coach she talks to online is
  /// the same one she met on the first screen. Previously this took no account
  /// of anything but the city.
  String coachVoicePrompt({required bool arabic, String? persona, bool female = false}) {
    if (!arabic) {
      return 'Voice: warm, plain English (user is in $cityLabelEn).';
    }
    return coachVoiceAr(persona: persona, female: female);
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

  /// Home-page greeting in the local register.
  ///
  /// This used to give the same «صباح الخير» to Egyptian, Hijazi, Gulf,
  /// Levantine and formal alike — five of the nine dialects identical, which
  /// is the clearest possible way of saying we did not actually look at where
  /// she is. Greetings are the first words she reads every day, and they are
  /// also the ones that differ most: an Egyptian says «نوّرت», a Gulf host
  /// says «يا هلا», a Levantine «يا أهلا وسهلا», a Moroccan «مرحبا بيك», and a
  /// Maghrebi morning greeting is not the Levantine one.
  ///
  /// [female] decides the second-person ending, which Arabic requires and which
  /// the app used to ignore.
  String greetingFor(DateTime now, String lang, {bool female = false}) {
    if (lang != 'ar') {
      final hr = now.hour;
      if (hr < 12) return 'Good morning';
      if (hr < 17) return 'Good afternoon';
      return 'Good evening';
    }
    final hr = now.hour;
    final period = hr < 12 ? 0 : (hr < 17 ? 1 : 2);
    switch (dialect) {
      case Dialect.egyptian:
        return const ['صباح الفل', 'نهارك سعيد', 'مساء الفل'][period];
      case Dialect.hijazi:
        return const ['صباح الخير', 'طاب يومك', 'مساء الخير'][period];
      case Dialect.gulf:
        return const ['صباح الله بالخير', 'الله يسعد يومك', 'مساك الله بالخير'][period];
      case Dialect.levantine:
        return const ['صباح النور', 'نهارك سعيد', 'مساء النور'][period];
      case Dialect.algerian:
        return const ['صباح الخير، لاباس؟', 'طاب نهارك، لاباس؟', 'مساء الخير، لاباس؟'][period];
      case Dialect.moroccan:
        return const ['صباح الخير، لاباس عليك؟', 'نهارك مبروك، لاباس عليك؟', 'مساء الخير، لاباس عليك؟'][period];
      case Dialect.tunisian:
        return const ['صباح الخير، عالسلامة؟', 'نهارك زين', 'مساء الخير'][period];
      case Dialect.libyan:
        return const ['صباح الخير، شن حالك؟', 'نهارك مبروك', 'مساء الخير'][period];
      case Dialect.formal:
        return const ['صباح الخير', 'طاب يومك', 'مساء الخير'][period];
    }
  }

  /// The welcome a host would give her where she lives — used when the coach
  /// speaks for the first time.
  String welcomeAr({bool female = false}) {
    switch (dialect) {
      case Dialect.egyptian:
        return female ? 'نوّرتي' : 'نوّرت';
      case Dialect.hijazi:
        return 'حيّاك الله';
      case Dialect.gulf:
        return 'يا هلا والله';
      case Dialect.levantine:
        return 'يا أهلا وسهلا';
      case Dialect.algerian:
      case Dialect.moroccan:
      case Dialect.tunisian:
      case Dialect.libyan:
        return 'مرحبا بيك';
      case Dialect.formal:
        return 'أهلاً وسهلاً';
    }
  }

  /// The same greeting as a full first line: welcome, then how she is.
  String firstGreetingAr({bool female = false}) =>
      '${welcomeAr(female: female)}، ${howAreYouAr(female: female)}';

  /// «How are you?» in this dialect and this gender, on its own.
  String howAreYouAr({bool female = false}) {
    switch (dialect) {
      case Dialect.egyptian:
        return female ? 'عاملة إيه النهارده؟' : 'عامل إيه النهارده؟';
      case Dialect.hijazi:
        return 'كيفك اليوم؟';
      case Dialect.gulf:
        return female ? 'شلونِش اليوم؟' : 'شلونَك اليوم؟';
      case Dialect.levantine:
        return female ? 'كيفِك اليوم؟' : 'كيفَك اليوم؟';
      case Dialect.algerian:
      case Dialect.moroccan:
        return female ? 'لاباس عليكِ اليوم؟' : 'لاباس عليك اليوم؟';
      case Dialect.tunisian:
        return female ? 'شنوة أحوالكِ اليوم؟' : 'شنوة أحوالك اليوم؟';
      case Dialect.libyan:
        return female ? 'كيف حالكِ اليوم؟' : 'كيف حالك اليوم؟';
      case Dialect.formal:
        return female ? 'كيف حالكِ اليوم؟' : 'كيف حالك اليوم؟';
    }
  }

  /// The word for "thank you" where she lives. Politeness formulas are among
  /// the sharpest markers of a place, and one right word beats any amount of
  /// generic warmth.
  String thanksAr() {
    switch (dialect) {
      case Dialect.egyptian:
        return 'ميرسي';
      case Dialect.hijazi:
        return 'الله يعطيك العافية';
      case Dialect.gulf:
      case Dialect.libyan:
        return 'مشكور';
      case Dialect.levantine:
        return 'يسلمو';
      case Dialect.algerian:
        return 'صحيت';
      case Dialect.moroccan:
        return 'بارك الله فيك';
      case Dialect.tunisian:
        return 'يعيشك';
      case Dialect.formal:
        return 'جزاك الله خيرًا';
    }
  }

  /// Mood question in the local register (grandmother-plain, one line).
  ///
  /// [female] matters and used to be ignored. Arabic is gendered in the second
  /// person, and every one of these lines was written in the masculine and
  /// shown to everybody: an Egyptian woman read «عامل إيه؟» where her own
  /// speech is «عاملة إيه؟», a Gulf woman read «شلونك؟» where hers is
  /// «شلونِش؟». It is a small thing that tells her the app was not written
  /// with her in mind.
  String moodAsk(String lang, {bool short = false, bool female = false}) {
    if (lang != 'ar') {
      return short ? 'How are you feeling?' : 'How are you feeling? Tap one for each part of the day.';
    }
    switch (dialect) {
      case Dialect.egyptian:
        return short
            ? (female ? 'عاملة إيه النهارده؟' : 'عامل إيه النهارده؟')
            : (female ? 'عاملة إيه؟ اختارى وش لكل جزء من اليوم.' : 'عامل إيه؟ اختار وش لكل جزء من اليوم.');
      case Dialect.hijazi:
        return short
            ? (female ? 'كيف كان يومكِ؟' : 'كيف كان يومك؟')
            : (female ? 'كيف كان يومكِ؟ اختاري وجهًا لكل جزء من اليوم.' : 'كيف كان يومك؟ اختر وجهاً لكل جزء من اليوم.');
      case Dialect.gulf:
        return short
            ? (female ? 'شلون كان يومكِ؟' : 'شلون كان يومك؟')
            : (female ? 'شلونكِ؟ اختاري وجه لكل جزء من اليوم.' : 'شلونك؟ اختر وجهاً لكل جزء من اليوم.');
      case Dialect.levantine:
        return short
            ? (female ? 'كيف كان نهاركِ؟' : 'كيف كان نهارك؟')
            : (female ? 'كيفِك؟ اختاري وش لكل جزء من النهار.' : 'كيفَك؟ اختر وجهاً لكل جزء من اليوم.');
      case Dialect.algerian:
        return short
            ? (female ? 'لاباس عليكِ اليوم؟' : 'لاباس عليك اليوم؟')
            : (female ? 'لاباس عليكِ؟ اختاري وش لكل جزء من النهار.' : 'لاباس عليك؟ اختار وش لكل جزء من النهار.');
      case Dialect.moroccan:
        return short
            ? (female ? 'لاباس عليكِ اليوم؟' : 'لاباس عليك اليوم؟')
            : (female ? 'لاباس عليكِ؟ اختاري وش لكل جزء من النهار.' : 'لاباس عليك؟ اختار وش لكل جزء من النهار.');
      case Dialect.tunisian:
        return short
            ? (female ? 'شنوة أحوالكِ اليوم؟' : 'شنوة أحوالك اليوم؟')
            : (female ? 'شنوة أحوالكِ؟ اختاري وجه لكل جزء من النهار.' : 'شنوة أحوالك؟ اختار وجه لكل جزء من النهار.');
      case Dialect.libyan:
        return short
            ? (female ? 'كيف حالكِ اليوم؟' : 'كيف حالك اليوم؟')
            : (female ? 'لاباس عليكِ؟ اختاري وش لكل جزء من النهار.' : 'لاباس عليك؟ اختار وش لكل جزء من النهار.');
      case Dialect.formal:
        return short
            ? (female ? 'كيف حالكِ اليوم؟' : 'كيف حالك اليوم؟')
            : (female ? 'كيف كان يومكِ؟ اختاري وجهًا لكل جزء من اليوم.' : 'كيف كان يومك؟ اختر وجهًا لكل جزء من اليوم.');
    }
  }

}
