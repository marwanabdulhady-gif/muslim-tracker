import '../providers/preferences_provider.dart';

/// Which kind of nudge.
enum Nudge { water, exercise, silat }

/// One light, friendly message (title + body), per language.
class NudgeText {
  final String titleAr, bodyAr, titleEn, bodyEn;
  final String? titleHer, bodyHer; // Arabic said to a woman, where it differs
  const NudgeText(this.titleAr, this.bodyAr, this.titleEn, this.bodyEn, {this.titleHer, this.bodyHer});
  String title(String lang, {bool her = false}) => lang != 'ar' ? titleEn : (her ? titleHer ?? titleAr : titleAr);
  String body(String lang, {bool her = false}) => lang != 'ar' ? bodyEn : (her ? bodyHer ?? bodyAr : bodyAr);
}

const nudgeTexts = <Nudge, List<NudgeText>>{
  Nudge.water: [
    NudgeText('💧 الكوباية بتنادي عليك!', 'اشرب بُقّين مياه قبل ما الصبّار يحسدك 🌵', '💧 Your glass is calling!',
        'Take a few sips before the cactus gets jealous 🌵',
        titleHer: '💧 الكوباية بتنادي عليكِ!', bodyHer: 'اشربي بُقّين مياه قبل ما الصبّار يحسدك 🌵'),
    NudgeText('🐪 انت مش جمل!', 'الجمل بس اللي يستحمل من غير مياه… قوم اشرب كوباية', '🐪 You are not a camel!',
        'Only camels go that long without water. One glass, please.',
        titleHer: '🐪 إنتِ مش جمل!', bodyHer: 'الجمل بس اللي يستحمل من غير مياه… قومي اشربي كوباية'),
    NudgeText('💧 جسمك 60% مياه', 'متخليهوش 59%… كوباية واحدة وترجع زي الفل', '💧 You are 60% water',
        "Don't let it drop to 59%. One glass and you're back to great.",
        bodyHer: 'متخليهوش 59%… كوباية واحدة وترجعي زي الفل'),
    NudgeText('🫶 الكُلى بتسلّم عليك', 'وبتقولك: كوباية مياه بالله عليك 🥺', '🫶 Your kidneys say hi',
        'And they ask, very politely, for a glass of water 🥺',
        titleHer: '🫶 الكُلى بتسلّم عليكِ', bodyHer: 'وبتقولك: كوباية مياه بالله عليكِ 🥺'),
    NudgeText('🥤 استراحة مياه', 'سيب اللي في إيدك دقيقة… اشرب وارجع أنشط', '🥤 Water break',
        'Put it down for a minute, drink, come back sharper.',
        bodyHer: 'سيبي اللي في إيدك دقيقة… اشربي وارجعي أنشط'),
  ],
  Nudge.exercise: [
    NudgeText('🛋️ الكنبة مش هتزعل!', 'قوم اتحرك ربع ساعة وارجعلها، وعد 🤝', "🛋️ The sofa won't mind!",
        "Move for 15 minutes and come back to it. Promise 🤝",
        bodyHer: 'قومي اتحركي ربع ساعة وارجعيلها، وعد 🤝'),
    NudgeText('💪 العضلات بتسأل عليك', 'المؤمن القوي خير وأحب إلى الله… حتى لو مشية حوالين البيت', '💪 Your muscles miss you',
        'The strong believer is better and more beloved to Allah, even a walk around the block counts.',
        titleHer: '💪 العضلات بتسأل عليكِ'),
    NudgeText('🚶 الهدف مش ماراثون', 'الهدف إنك تتحرك النهارده. يلا بينا خطوة خطوة', "🚶 It's not a marathon",
        "The goal is just to move today. One step at a time.",
        bodyHer: 'الهدف إنك تتحركي النهارده. يلا بينا خطوة خطوة'),
    NudgeText('🧘 جسمك أمانة', 'ادّيله ربع ساعة حركة، هيرجعهالك نشاط وابتسامة 😄', '🧘 Your body is a trust',
        "Give it 15 minutes of movement; it pays you back in energy 😄",
        bodyHer: 'ادّيله ربع ساعة حركة، هيرجعهالك نشاط وابتسامة 😄'),
  ],
  Nudge.silat: [
    NudgeText('📞 مكالمة بتفرق!', 'كلّم حد من أهلك النهارده… «من أحب أن يُبسط له في رزقه فليصل رحمه»', '📞 One call makes a difference',
        'Call someone from your family today: whoever wants more provision, let him keep ties of kinship.',
        bodyHer: 'كلّمي حد من أهلك النهارده… «من أحب أن يُبسط له في رزقه فليصل رحمه»'),
    NudgeText('❤️ حد بيحبك مستني صوتك', 'دقيقتين سلام لحد من أهلك بيفرّحوا قلبه', '❤️ Someone who loves you is waiting',
        'Two minutes of salam with someone from your family will make their day.'),
    NudgeText('💌 رسالة صغيرة = أجر كبير', 'ابعت لحد من قرايبك "وحشتني"… هتاخد أجر وتسعد حد', '💌 Small message, big reward',
        'Text a relative "I miss you". Reward for you, smile for them.',
        bodyHer: 'ابعتي لحد من قرايبك "وحشتني"… هتاخدي أجر وتسعدي حد'),
  ],
};

/// Family nudges that name a (living) relative: {name} is filled in.
const silatNamedTexts = [
  NudgeText('📞 {name} وحشك؟', 'كلّم {name} النهاردة… دقيقتين بيفرّحوا قلب حد بيحبك ❤️', '📞 Missing {name}?',
      'Call {name} today. Two minutes can make someone who loves you very happy ❤️',
      bodyHer: 'كلّمي {name} النهاردة… دقيقتين بيفرّحوا قلب حد بيحبك ❤️'),
  NudgeText('💞 النهاردة يوم {name}', 'مكالمة أو زيارة أو حتى رسالة… «من أحب أن يُبسط له في رزقه فليصل رحمه»', "💞 Today is {name}'s day",
      'A call, a visit or even a message: whoever wants more provision, let him keep the ties of kinship.'),
  NudgeText('💌 ابعت لـ {name}', 'كلمة "وحشتني" صغيرة بس أجرها كبير', '💌 Text {name}', 'A small "I miss you", a big reward.',
      titleHer: '💌 ابعتي لـ {name}'),
];

NudgeText _named(NudgeText t, String name) => NudgeText(
      t.titleAr.replaceAll('{name}', name),
      t.bodyAr.replaceAll('{name}', name),
      t.titleEn.replaceAll('{name}', name),
      t.bodyEn.replaceAll('{name}', name),
      titleHer: t.titleHer?.replaceAll('{name}', name),
      bodyHer: t.bodyHer?.replaceAll('{name}', name),
    );

/// A text for [kind] that changes from day to day (and slot to slot).
NudgeText pickNudge(Nudge kind, DateTime when, {int salt = 0}) {
  final list = nudgeTexts[kind]!;
  final dayOfYear = when.difference(DateTime(when.year)).inDays;
  return list[(dayOfYear + salt) % list.length];
}

class PlannedNudge {
  final int id;
  final Nudge kind;
  final DateTime when;
  final NudgeText text;
  const PlannedNudge(this.id, this.kind, this.when, this.text);
}

/// What today already looks like, so we don't nag about done things.
class TodaySoFar {
  final int waterCups;
  final int fitnessMinutes;
  final bool silatDone;
  /// A living relative to name in the family nudge (never someone who passed away).
  final String? silatName;
  const TodaySoFar({this.waterCups = 0, this.fitnessMinutes = 0, this.silatDone = false, this.silatName});
}

/// Plans the water / exercise / family nudges for the next [days] days
/// (family is weekly, so it looks a full week ahead).
List<PlannedNudge> planHabitNudges(ReminderPrefs p, DateTime now, TodaySoFar today, {int days = 3}) {
  final out = <PlannedNudge>[];
  final start = DateTime(now.year, now.month, now.day);
  var id = 1000;

  void add(Nudge k, DateTime when, int salt) {
    id++;
    if (when.isAfter(now)) out.add(PlannedNudge(id, k, when, pickNudge(k, when, salt: salt)));
  }

  for (var d = 0; d < days; d++) {
    final day = DateTime(start.year, start.month, start.day + d);
    if (p.water) {
      final every = p.waterEvery.clamp(1, 6);
      var slot = 0;
      for (var h = p.waterFrom; h <= p.waterTo; h += every) {
        if (d == 0 && today.waterCups >= 8) {
          id++;
          continue; // already hit the goal today
        }
        add(Nudge.water, DateTime(day.year, day.month, day.day, h), slot++);
      }
    }
    if (p.exercise) {
      if (d == 0 && today.fitnessMinutes > 0) {
        id++;
      } else {
        add(Nudge.exercise, DateTime(day.year, day.month, day.day, p.exerciseAt ~/ 60, p.exerciseAt % 60), 0);
      }
    }
  }
  if (p.silat) {
    for (var d = 0; d < 7; d++) {
      final day = DateTime(start.year, start.month, start.day + d);
      if (day.weekday != p.silatDay) continue;
      if (d == 0 && today.silatDone) continue;
      final when = DateTime(day.year, day.month, day.day, p.silatAt ~/ 60, p.silatAt % 60);
      id++;
      if (!when.isAfter(now)) continue;
      final name = today.silatName;
      final text = name == null || name.trim().isEmpty
          ? pickNudge(Nudge.silat, when)
          : _named(silatNamedTexts[when.difference(DateTime(when.year)).inDays % silatNamedTexts.length], name.trim());
      out.add(PlannedNudge(id, Nudge.silat, when, text));
    }
  }
  return out;
}
