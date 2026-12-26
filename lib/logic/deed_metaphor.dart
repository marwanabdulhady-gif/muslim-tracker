/// Gamification metaphors drawn from verified Qur'an / sunnah texts —
/// the reward system speaks the language of the tradition, not of coins.
///
/// Design rules (from the tazkiyah engineering doc):
/// • Never frame deeds as points that "buy" anything — the counter is
///   for encouragement only; the reward is with Allah.
/// • Growth is non-linear and merciful: a bent ear straightens again
///   (السنبلة), a miss is empty soil, not a dead plant.
/// • Multiplication is a gift (سبعمائة), never a promised score.
///
/// Sources are short, citable phrases the app may show as captions.
/// Full hadith text is NOT bundled as a "verified quote list" beyond
/// these well-known lines (the coach has its own SOURCES list).

/// How far the garden / level has grown — stages of a plant from the texts.
enum GrowthStage {
  /// حبة — seed in the hand (Baqara: حبّة أنبتت سبع سنابل).
  seed,

  /// فسيلة — palm shoot ready to plant (Bukhari Adab al-Mufrad: فسيلة).
  shoot,

  /// خامة / نبتة — young green growth (Bukhari: الخامة من الزرع).
  sprout,

  /// سنبلة — ear of wheat that bends and returns (Muslim/Albani: مثل السنبلة).
  ear,

  /// نخلة — established palm (فسيلة grows into نخلة).
  palm,
}

/// One line of encouragement tied to a stage — short, plain Arabic first.
class DeedMetaphor {
  final GrowthStage stage;
  final String id;
  final String ar;
  final String en;
  final String sourceAr;
  final String sourceEn;

  const DeedMetaphor({
    required this.stage,
    required this.id,
    required this.ar,
    required this.en,
    required this.sourceAr,
    required this.sourceEn,
  });
}

/// Catalog of metaphors the UI may cite (captions, empty states, toasts).
/// The coach does NOT auto-quote these as hadith; the app shows them as
/// "من نصوصنا" with the source line under them.
const List<DeedMetaphor> deedMetaphors = [
  DeedMetaphor(
    stage: GrowthStage.seed,
    id: 'seed_ear',
    ar: 'حبّة أنبتت سبع سنابل… والله يضاعف لمن يشاء',
    en: 'A grain that grew into seven ears — and Allah multiplies more',
    sourceAr: 'البقرة ٢٦١',
    sourceEn: 'Al-Baqarah 261',
  ),
  DeedMetaphor(
    stage: GrowthStage.shoot,
    id: 'fasilah',
    ar: 'إن قامت الساعة وفي يد أحدكم فسيلة — فليغرسها',
    en: 'If the Hour comes and one of you has a shoot — plant it',
    sourceAr: 'صحيح الأدب المفرد · صحيح على شرط مسلم',
    sourceEn: 'Adab al-Mufrad · Sahih on Muslim’s condition',
  ),
  DeedMetaphor(
    stage: GrowthStage.sprout,
    id: 'khamah',
    ar: 'مثل المؤمن كمثل الخامة من الزرع — تفيؤها الريح مرة وتعدلها مرة',
    en: 'Like the young shoot: wind tilts it once and rights it again',
    sourceAr: 'صحيح البخاري ٥٦٤٣',
    sourceEn: 'Sahih Bukhari 5643',
  ),
  DeedMetaphor(
    stage: GrowthStage.ear,
    id: 'sunbulah',
    ar: 'مثل المؤمن مثل السنبلة تستقيم مرة وتخر مرة',
    en: 'Like the ear of wheat: it stands, it bends — and stands again',
    sourceAr: 'صحيح الجامع ٥٨٤٤ · صحيح',
    sourceEn: 'Sahih al-Jami 5844 · Sahih',
  ),
  DeedMetaphor(
    stage: GrowthStage.palm,
    id: 'namlah',
    ar: 'وأحسنوا — إن الله يحب المحسنين',
    en: 'And do good — Allah loves those who do good',
    sourceAr: 'البقرة ١٩٥ · تأسيس لمعنى الغرس الناجح',
    sourceEn: 'Al-Baqarah 195 · the fruit of planting',
  ),
  DeedMetaphor(
    stage: GrowthStage.ear,
    id: 'bend_not_break',
    ar: 'اليوم فاضية… مش يوم ضايع. السنبلة تميل ثم تقوم',
    en: 'An empty day is not a lost day — the ear bends, then stands',
    sourceAr: 'من مثل السنبلة — تطبيق لطيف للابتلاء',
    sourceEn: 'From the ear-of-wheat hadith — gentle slip recovery',
  ),
];

DeedMetaphor? metaphorById(String id) {
  for (final m in deedMetaphors) {
    if (m.id == id) return m;
  }
  return null;
}

/// Level (1-based, 200 XP each — see GamificationStats) → growth stage.
/// Deliberately slow: the plant does not become a palm overnight.
GrowthStage stageForLevel(int level) {
  if (level <= 1) return GrowthStage.seed;
  if (level <= 3) return GrowthStage.shoot;
  if (level <= 6) return GrowthStage.sprout;
  if (level <= 12) return GrowthStage.ear;
  return GrowthStage.palm;
}

/// Short AR/EN caption under the level ring / XP bar.
String stageCaption(GrowthStage stage, String lang) {
  final ar = lang != 'en';
  switch (stage) {
    case GrowthStage.seed:
      return ar ? 'حبّة في يدك — ازرعها اليوم' : 'A seed in your hand — plant it today';
    case GrowthStage.shoot:
      return ar ? 'فسيلة — الغرس مهما قربت الساعة' : 'A shoot — plant even if the Hour is near';
    case GrowthStage.sprout:
      return ar ? 'نبتة غضة — الريح تعدلها' : 'A young shoot — the wind rights it';
    case GrowthStage.ear:
      return ar ? 'سنبلة — تميل ثم تقوم' : 'An ear of wheat — bends, then stands';
    case GrowthStage.palm:
      return ar ? 'نخلة — أعمرها بالعمل الصالح' : 'A palm — keep it alive with good deeds';
  }
}

/// Empty-plot / missed-day caption (never shame, never "you lost").
String emptyDayCaption(String lang) {
  return lang == 'en'
      ? 'Empty soil — not a failed day. The path continues.'
      : 'أرض فاضية — مش يوم ضايع. المسار ماشي.';
}

/// A gentle toast after a good deed — metaphor + source, no points language.
String deedToast({required String lang, required int deeds}) {
  final ar = lang != 'en';
  if (deeds <= 0) return ar ? 'كل حسنة باب' : 'Every good deed is a door';
  if (deeds < 7) {
    return ar ? 'حبّة… والله يضاعف لمن يشاء' : 'A grain… and Allah multiplies for whom He wills';
  }
  if (deeds < 70) {
    return ar ? 'سبع سنابل في كل سنبلة مئة' : 'Seven ears — a hundred grains each';
  }
  return ar ? 'مثل حبّة أنبتت سبع سنابل — والبقرة ٢٦١' : 'Like a grain of seven ears — Al-Baqarah 261';
}

/// Whether a badge id is a growth-stage badge (for Settings / Insights).
bool isStageBadge(String badgeId) => badgeId.startsWith('stage_');

/// Badge ids unlocked when crossing growth stages (stored in
/// GamificationStats.badges jsonb — no schema migration needed).
String stageBadgeId(GrowthStage stage) => 'stage_${stage.name}';

/// Progress 0..1 inside the current growth band, for a thin vine under XP.
/// [level] and [xpInLevel] (0..199) come from GamificationStats.
double stageProgress(int level, double levelProgress) {
  // Map level bands to 0..1 across the whole plant life.
  const edges = [1, 3, 6, 12, 20]; // seed | shoot | sprout | ear | palm+
  final l = level < 1 ? 1 : level;
  for (var i = 0; i < edges.length - 1; i++) {
    if (l < edges[i + 1]) {
      final span = (edges[i + 1] - edges[i]).toDouble();
      final within = (l - edges[i]).toDouble() + levelProgress.clamp(0.0, 1.0);
      return ((i + within / span) / (edges.length - 1)).clamp(0.0, 1.0);
    }
  }
  return 1.0;
}
