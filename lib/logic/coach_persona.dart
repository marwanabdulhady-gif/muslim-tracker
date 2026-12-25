import 'dialect_profile.dart';
import '../models/user_role.dart';

/// Who the coach is to her, and how they look.
///
/// The user asked for this directly: «تحب أكلمك إزاي — زي صاحبك ولا أخوك الكبير
/// ولا جدّتك؟ تحب يبقى شكلي ولبسي عاملين إزاي؟» — and the research backs her up
/// on both counts.
///
/// **Why the relationship question.** Arabic is not one language when it comes
/// to address; it is a system of relationships. The same sentence changes with
/// who is speaking: a peer says «إنتِ», an older brother says «يا أختي», a
/// grandmother says «يا بنتي», and across the Arab world a woman is more
/// politely addressed by her *kunya* — «أم فلان» — than by her own name. The
/// app had one fixed voice for everybody («بأسلوب أخ كبير طيب») which is wrong
/// for a woman, wrong for an elder, and wrong for anyone who wanted a friend.
///
/// **Why the appearance question.** The research on modest avatars is blunt:
/// "don't add a single 'muslim' preset and call it done". Hijab is not
/// monolithic — shayla, khimar, amira, a plain wrap, or none at all — and dress
/// is regional: a thobe and shemagh in the Gulf, a jellaba in the Maghreb, a
/// galabiya in Egypt. So the looks offered here change with the dialect the app
/// already knows from her city, and "no head cover" is one of the options,
/// because forcing one is as disrespectful as refusing to offer any.
///
/// **Why it is safe to ask at all.** Onboarding research is equally blunt that
/// every extra screen before value costs 10–15% of completions. So these are
/// not extra screens: they are taps inside the existing first step, each with a
/// live preview that changes as she taps. A question whose answer visibly does
/// something earns its place; one that vanishes into a database is a survey.

/// Who the coach is to the user.
enum CoachPerson {
  /// صاحب / صاحبة — a peer. Warm, casual, no hierarchy.
  friend,

  /// أخ كبير / أخت كبيرة — the app's original voice, now a choice not a rule.
  olderSibling,

  /// أب / أم — a parent's register: warm but responsible.
  parent,

  /// جدّ / جدّة — an elder's register: the most affectionate, and the right
  /// answer for the grandmother test this app is built around.
  grandparent,

  /// معلّم / معلّمة — respectful and a little formal. For those who want the
  /// distance.
  teacher,
}

extension CoachPersonX on CoachPerson {
  /// Whether this speaker is a woman. The app needs it twice: for the Arabic
  /// verb endings aimed at the user, and to decide which looks to offer.
  bool isFemaleFor(UserRole user) {
    switch (this) {
      case CoachPerson.friend:
        return user == UserRole.adultFemale;
      case CoachPerson.olderSibling:
        return user == UserRole.adultFemale;
      case CoachPerson.parent:
        return user == UserRole.adultFemale;
      case CoachPerson.grandparent:
        return user == UserRole.adultFemale;
      case CoachPerson.teacher:
        return user == UserRole.adultFemale;
    }
  }

  /// Stable id, used as the Hive value. Never rename one of these — an old
  /// install would silently lose her choice.
  String get id {
    switch (this) {
      case CoachPerson.friend:
        return 'friend';
      case CoachPerson.olderSibling:
        return 'older';
      case CoachPerson.parent:
        return 'parent';
      case CoachPerson.grandparent:
        return 'grandparent';
      case CoachPerson.teacher:
        return 'teacher';
    }
  }

  static CoachPerson fromId(String? id) {
    switch (id) {
      case 'friend':
        return CoachPerson.friend;
      case 'parent':
        return CoachPerson.parent;
      case 'grandparent':
        return CoachPerson.grandparent;
      case 'teacher':
        return CoachPerson.teacher;
      case 'older':
      default:
        return CoachPerson.olderSibling;
    }
  }

  String get labelKey => 'coachPerson_$id';

  String get emoji {
    switch (this) {
      case CoachPerson.friend:
        return '🤝';
      case CoachPerson.olderSibling:
        return '🌿';
      case CoachPerson.parent:
        return '🏡';
      case CoachPerson.grandparent:
        return '🤍';
      case CoachPerson.teacher:
        return '📖';
    }
  }
}

/// The order the choices are offered in, per role. Four is the ceiling the
/// onboarding research lands on; a fifth is only worth it for the child, whose
/// list is different anyway.
List<CoachPerson> coachPeopleFor(UserRole role) {
  switch (role) {
    case UserRole.adultFemale:
    case UserRole.adultMale:
      return const [
        CoachPerson.friend,
        CoachPerson.olderSibling,
        CoachPerson.parent,
        CoachPerson.grandparent,
        CoachPerson.teacher,
      ];
    case UserRole.child:
      return const [
        CoachPerson.friend,
        CoachPerson.olderSibling,
        CoachPerson.parent,
        CoachPerson.grandparent,
      ];
  }
}

/// How the coach is dressed and how they look.
///
/// [dialect] is null for a look that belongs everywhere. When it is set, the
/// look is only offered in that region — which is the whole point: a woman in
/// Casablanca is shown a jellaba, not a thobe and shemagh.
class CoachLook {
  final String id;
  final String emoji;
  final bool female;

  /// l10n key of the label.
  final String labelKey;

  /// null = offered everywhere; otherwise only in this dialect.
  final Dialect? dialect;

  const CoachLook({
    required this.id,
    required this.emoji,
    required this.female,
    required this.labelKey,
    this.dialect,
  });
}

/// Every look the app knows. Kept small and deliberate — the research warned
/// against both tokenisation (one preset) and a wardrobe nobody can choose from.
const coachLooks = <CoachLook>[
  // ---- women, everywhere ----
  CoachLook(id: 'scarf', emoji: '🧕', female: true, labelKey: 'look_scarf'),
  CoachLook(id: 'khimar', emoji: '🧕‍♀️', female: true, labelKey: 'look_khimar'),
  CoachLook(id: 'amira', emoji: '👳‍♀️', female: true, labelKey: 'look_amira'),
  CoachLook(id: 'plain', emoji: '👩', female: true, labelKey: 'look_plain'),
  // ---- women, regional ----
  CoachLook(id: 'abaya', emoji: '🧕', female: true, labelKey: 'look_abaya', dialect: Dialect.gulf),
  CoachLook(id: 'jalabiya', emoji: '👗', female: true, labelKey: 'look_jalabiya', dialect: Dialect.egyptian),
  CoachLook(id: 'jellabaF', emoji: '👘', female: true, labelKey: 'look_jellabaF', dialect: Dialect.moroccan),
  CoachLook(id: 'qaftan', emoji: '🥻', female: true, labelKey: 'look_qaftan', dialect: Dialect.moroccan),
  CoachLook(id: 'blousa', emoji: '👗', female: true, labelKey: 'look_blousa', dialect: Dialect.algerian),
  CoachLook(id: 'jebba', emoji: '👘', female: true, labelKey: 'look_jebba', dialect: Dialect.tunisian),
  CoachLook(id: 'libyanDress', emoji: '👗', female: true, labelKey: 'look_libyanDress', dialect: Dialect.libyan),
  CoachLook(id: 'thob', emoji: '👗', female: true, labelKey: 'look_thob', dialect: Dialect.hijazi),
  CoachLook(id: 'shawl', emoji: '🧣', female: true, labelKey: 'look_shawl', dialect: Dialect.levantine),

  // ---- men, everywhere ----
  CoachLook(id: 'plainM', emoji: '👨', female: false, labelKey: 'look_plainM'),
  CoachLook(id: 'beard', emoji: '🧔', female: false, labelKey: 'look_beard'),
  // ---- men, regional ----
  CoachLook(id: 'thobeShemagh', emoji: '🧑‍🦱', female: false, labelKey: 'look_thobeShemagh', dialect: Dialect.gulf),
  CoachLook(id: 'thobeGhutra', emoji: '🧑', female: false, labelKey: 'look_thobeGhutra', dialect: Dialect.hijazi),
  CoachLook(id: 'galabiya', emoji: '🥼', female: false, labelKey: 'look_galabiya', dialect: Dialect.egyptian),
  CoachLook(id: 'jellabaM', emoji: '🧥', female: false, labelKey: 'look_jellabaM', dialect: Dialect.moroccan),
  CoachLook(id: 'gandora', emoji: '🧥', female: false, labelKey: 'look_gandora', dialect: Dialect.algerian),
  CoachLook(id: 'jebbaM', emoji: '🧥', female: false, labelKey: 'look_jebbaM', dialect: Dialect.tunisian),
  CoachLook(id: 'libyanM', emoji: '🧥', female: false, labelKey: 'look_libyanM', dialect: Dialect.libyan),
  CoachLook(id: 'shemagh', emoji: '🧑', female: false, labelKey: 'look_shemagh', dialect: Dialect.levantine),
  CoachLook(id: 'imama', emoji: '👳', female: false, labelKey: 'look_imama', dialect: null),
];

/// The looks to offer this user: the ones that belong everywhere, plus the ones
/// of her own region. Never another region's — showing a woman in Jeddah a
/// jellaba would say "we did not actually look at where you are".
List<CoachLook> coachLooksFor({required bool female, required Dialect dialect}) {
  final universal = coachLooks.where((l) => l.female == female && l.dialect == null).toList();
  final local = coachLooks.where((l) => l.female == female && l.dialect == dialect).toList();
  return [...local, ...universal];
}

/// The look used before she has chosen anything. Her own region's first, so the
/// default is already local rather than generic.
CoachLook defaultLookFor({required bool female, required Dialect dialect}) {
  final options = coachLooksFor(female: female, dialect: dialect);
  return options.first;
}

CoachLook? lookById(String? id) {
  if (id == null) return null;
  for (final l in coachLooks) {
    if (l.id == id) return l;
  }
  return null;
}

// ---------------------------------------------------------------- the voice

/// How the coach addresses her, per relationship and per dialect.
///
/// Arabic is gendered and dialect-split, and the app used to get both wrong:
/// «عامل إيه؟» was shown to women in Egypt, where the feminine is «عاملة إيه؟»,
/// and «بأسلوب أخ كبير» was the voice for everybody. The Gulf feminine is
/// «شلونِش؟», Levantine «كيفِك؟», Maghrebi Darija «لاباس عليكِ؟» — these are not
/// decoration, they are the difference between being spoken to and being spoken
/// *at*.
String addressTerm({
  required CoachPerson person,
  required UserRole user,
  required bool userIsFemale,
  required Dialect dialect,
}) {
  // A grandmother or grandfather speaking to an adult woman.
  switch (person) {
    case CoachPerson.friend:
      return userIsFemale ? 'يا صاحبتي' : 'يا صاحبي';
    case CoachPerson.olderSibling:
      if (userIsFemale) {
        return dialect == Dialect.gulf || dialect == Dialect.hijazi ? 'يا أختي' : 'يا أختي';
      }
      return 'يا أخوي';
    case CoachPerson.parent:
      return userIsFemale ? 'يا بنتي' : 'يا ولدي';
    case CoachPerson.grandparent:
      return userIsFemale ? 'يا بنتي' : 'يا ولدي';
    case CoachPerson.teacher:
      return userIsFemale ? 'يا بنتي' : 'يا بُنيّ';
  }
}

/// How the coach would open a sentence in this register and this dialect — the
/// line shown live while she is still tapping the choice. This is the piece the
/// onboarding research says makes the question worth asking: she sees the
/// answer change the words, immediately, before she has committed to anything.
String previewLine({
  required CoachPerson person,
  required UserRole user,
  required bool userIsFemale,
  required Dialect dialect,
  required String? kunya,
}) {
  final you = addressTerm(person: person, user: user, userIsFemale: userIsFemale, dialect: dialect);
  final greeting = _howAreYou(dialect, userIsFemale);

  // The kunya is the most respectful address there is for a woman in Arab
  // custom — «أم فلان» is warmer and more honoured than her own name. If she
  // has given one, it leads.
  final call = (kunya != null && kunya.trim().isNotEmpty) ? 'يا ${kunya.trim()}' : you;

  switch (person) {
    case CoachPerson.friend:
      return '$call، $greeting';
    case CoachPerson.olderSibling:
      return '$call، $greeting';
    case CoachPerson.parent:
      return '$call، $greeting';
    case CoachPerson.grandparent:
      return '$call، $greeting';
    case CoachPerson.teacher:
      return '$call، $greeting';
  }
}

/// «How are you?» in her own dialect, in the right gender. The masculine and
/// feminine forms genuinely differ, and using the wrong one is the fastest way
/// to sound like a stranger.
String _howAreYou(Dialect d, bool female) {
  switch (d) {
    case Dialect.egyptian:
      return female ? 'عاملة إيه النهارده؟' : 'عامل إيه النهارده؟';
    case Dialect.hijazi:
      return female ? 'كيفك اليوم؟' : 'كيفك اليوم؟';
    case Dialect.gulf:
      return female ? 'شلونِش اليوم؟' : 'شلونَك اليوم؟';
    case Dialect.levantine:
      return female ? 'كيفِك اليوم؟' : 'كيفَك اليوم؟';
    case Dialect.algerian:
      return female ? 'لاباس عليكِ اليوم؟' : 'لاباس عليك اليوم؟';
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

/// The same phrase on its own — used by the dialect greetings elsewhere so
/// there is one table, not two that drift apart.
String howAreYouIn(Dialect d, {required bool female}) => _howAreYou(d, female);

/// The sentence handed to the AI coach so it speaks in the chosen register
/// rather than the one fixed voice the app used to have. Arabic only; the
/// English path keeps its own warm neutral voice.
String coachPersonaPromptAr({
  required CoachPerson person,
  required bool userIsFemale,
  required Dialect dialect,
  required String cityLabelAr,
  required String? kunya,
}) {
  final who = _whoPhrase(person, userIsFemale);
  final place = cityLabelAr.isEmpty ? '' : ' قريب من $cityLabelAr';
  final name = (kunya != null && kunya.trim().isNotEmpty)
      ? ' نادها «يا ${kunya.trim()}» فهذه أحبّ ما يُنادى به.'
      : '';
  return 'رد ${_dialectPhrase(dialect)}، $who.$place$name';
}

String _whoPhrase(CoachPerson p, bool userIsFemale) {
  final her = userIsFemale;
  switch (p) {
    case CoachPerson.friend:
      return her ? 'بأسلوب صاحبة قريبة ودودة، بلا رسميات' : 'بأسلوب صاحب قريب ودود، بلا رسميات';
    case CoachPerson.olderSibling:
      return her ? 'بأسلوب أخت كبيرة حنونة' : 'بأسلوب أخ كبير طيب';
    case CoachPerson.parent:
      return her ? 'بأسلوب أم حنونة' : 'بأسلوب أب حنون';
    case CoachPerson.grandparent:
      return her ? 'بأسلوب جدّة حنونة، كلامها قليل ودافي' : 'بأسلوب جدّ حنون، كلامه قليل ودافي';
    case CoachPerson.teacher:
      return her ? 'بأسلوب معلّمة هادئة ومحترمة' : 'بأسلوب معلّم هادئ ومحترم';
  }
}

String _dialectPhrase(Dialect d) {
  switch (d) {
    case Dialect.egyptian:
      return 'بالعامية المصرية';
    case Dialect.hijazi:
      return 'باللهجة الحجازية اللطيفة';
    case Dialect.gulf:
      return 'باللهجة الخليجية اللطيفة';
    case Dialect.levantine:
      return 'باللهجة الشامية اللطيفة';
    case Dialect.algerian:
      return 'بالدارجة الجزائرية اللطيفة، بكلمات بسيطة مثل: لاباس، بزاف، دابا، واش، شنو';
    case Dialect.moroccan:
      return 'بالدارجة المغربية اللطيفة، بكلمات بسيطة مثل: لاباس، بزاف، دابا، واش، شنو، صحة';
    case Dialect.tunisian:
      return 'باللهجة التونسية اللطيفة، بكلمات بسيطة مثل: لاباس، برشا، توّا، شنوة';
    case Dialect.libyan:
      return 'باللهجة الليبية اللطيفة، بكلمات بسيطة مثل: لاباس، توّا، شنو، هكي';
    case Dialect.formal:
      return 'بالعربية الفصحى المبسطة الدافئة';
  }
}

/// The default relationship, before she has chosen. An elder gets the
/// grandparent, a child gets the older sibling, everyone else the older sibling
/// the app has always used — so nothing changes for someone who skips.
CoachPerson defaultPersonFor(UserRole role, {required bool elderly}) {
  if (elderly && role != UserRole.child) return CoachPerson.grandparent;
  return CoachPerson.olderSibling;
}

/// l10n key for what the coach is *called*, as opposed to how the choice is
/// worded in the picker.
///
/// «زي صاحبك» is a way of offering the option; «صاحبك» is what goes on the
/// button. Using the first as a label would have read as an instruction rather
/// than a name, which is exactly the kind of thing that makes an older user
/// stop and squint.
String coachNameKey(CoachPerson person, {required bool coachIsFemale}) {
  final f = coachIsFemale;
  switch (person) {
    case CoachPerson.friend:
      return f ? 'coachNameFriendF' : 'coachNameFriendM';
    case CoachPerson.olderSibling:
      return f ? 'coachNameOlderF' : 'coachNameOlderM';
    case CoachPerson.parent:
      return f ? 'coachNameParentF' : 'coachNameParentM';
    case CoachPerson.grandparent:
      return f ? 'coachNameGrandF' : 'coachNameGrandM';
    case CoachPerson.teacher:
      return f ? 'coachNameTeacherF' : 'coachNameTeacherM';
  }
}
