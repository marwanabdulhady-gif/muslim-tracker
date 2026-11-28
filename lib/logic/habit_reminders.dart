import '../providers/preferences_provider.dart';

/// Which kind of nudge.
enum Nudge { water, exercise, silat }

/// One light, friendly message (title + body), per language.
class NudgeText {
  final String titleAr, bodyAr, titleEn, bodyEn;
  const NudgeText(this.titleAr, this.bodyAr, this.titleEn, this.bodyEn);
  String title(String lang) => lang == 'ar' ? titleAr : titleEn;
  String body(String lang) => lang == 'ar' ? bodyAr : bodyEn;
}

const nudgeTexts = <Nudge, List<NudgeText>>{
  Nudge.water: [
    NudgeText('💧 الكوباية بتنادي عليك!', 'اشرب بُقّين مياه قبل ما الصبّار يحسدك 🌵', '💧 Your glass is calling!',
        'Take a few sips before the cactus gets jealous 🌵'),
    NudgeText('🐪 انت مش جمل!', 'الجمل بس اللي يستحمل من غير مياه… قوم اشرب كوباية', '🐪 You are not a camel!',
        'Only camels go that long without water. One glass, please.'),
    NudgeText('💧 جسمك 60% مياه', 'متخليهوش 59%… كوباية واحدة وترجع زي الفل', '💧 You are 60% water',
        "Don't let it drop to 59%. One glass and you're back to great."),
    NudgeText('🫶 الكُلى بتسلّم عليك', 'وبتقولك: كوباية مياه بالله عليك 🥺', '🫶 Your kidneys say hi',
        'And they ask, very politely, for a glass of water 🥺'),
    NudgeText('🥤 استراحة مياه', 'سيب اللي في إيدك دقيقة… اشرب وارجع أنشط', '🥤 Water break',
        'Put it down for a minute, drink, come back sharper.'),
  ],
  Nudge.exercise: [
    NudgeText('🛋️ الكنبة مش هتزعل!', 'قوم اتحرك ربع ساعة وارجعلها، وعد 🤝', "🛋️ The sofa won't mind!",
        "Move for 15 minutes and come back to it. Promise 🤝"),
    NudgeText('💪 العضلات بتسأل عليك', 'المؤمن القوي خير وأحب إلى الله… حتى لو مشية حوالين البيت', '💪 Your muscles miss you',
        'The strong believer is better and more beloved to Allah, even a walk around the block counts.'),
    NudgeText('🚶 الهدف مش ماراثون', 'الهدف إنك تتحرك النهارده. يلا بينا خطوة خطوة', "🚶 It's not a marathon",
        "The goal is just to move today. One step at a time."),
    NudgeText('🧘 جسمك أمانة', 'ادّيله ربع ساعة حركة، هيرجعهالك نشاط وابتسامة 😄', '🧘 Your body is a trust',
        "Give it 15 minutes of movement; it pays you back in energy 😄"),
  ],
  Nudge.silat: [
    NudgeText('📞 مكالمة بتفرق!', 'كلّم حد من أهلك النهارده… «من أحب أن يُبسط له في رزقه فليصل رحمه»', '📞 One call makes a difference',
        'Call someone from your family today: whoever wants more provision, let him keep ties of kinship.'),
    NudgeText('👵 تيتة مستنية تليفونك', 'دقيقتين سلام بيفرّحوا قلب حد بيحبك ❤️', '👵 Grandma is waiting for your call',
        'Two minutes of salam can make someone who loves you very happy ❤️'),
    NudgeText('💌 رسالة صغيرة = أجر كبير', 'ابعت لخالتك أو عمك "وحشتني"… هتاخد أجر وتسعد حد', '💌 Small message, big reward',
        'Text an aunt or uncle "I miss you". Reward for you, smile for them.'),
  ],
};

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
  const TodaySoFar({this.waterCups = 0, this.fitnessMinutes = 0, this.silatDone = false});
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
      add(Nudge.silat, DateTime(day.year, day.month, day.day, p.silatAt ~/ 60, p.silatAt % 60), 0);
    }
  }
  return out;
}
