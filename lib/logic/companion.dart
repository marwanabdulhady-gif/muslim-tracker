import 'prayer_schedule.dart';

/// A line in both languages.
class Say {
  final String ar, en;
  const Say(this.ar, this.en);
  String of(String lang) => lang == 'ar' ? ar : en;
}

/// The coach's visits through the day. Each asks one thing, once.
enum Visit {
  /// First opening after Fajr: good morning.
  morning,

  /// After Dhuhr: what are you doing?
  noon,

  /// After Asr: how did the morning's main task go?
  evening,

  /// After Isha: how was the day?
  night,
}

/// Which visit it is time for. After midnight it's still the same night, but
/// a new page has begun, so the coach stays quiet until Fajr.
Visit? visitAt(PrayerSchedule s, DateTime now) {
  if (now.isBefore(s.fajr)) return null;
  if (now.isBefore(s.dhuhr)) return Visit.morning;
  if (now.isBefore(s.asr)) return Visit.noon;
  if (now.isBefore(s.isha)) return Visit.evening;
  return Visit.night;
}

/// What the user may be up to.
class Activity {
  final String id, emoji;
  final Say name;
  final List<Say> replies;
  const Activity(this.id, this.emoji, this.name, this.replies);
}

const activities = [
  Activity('work', '💼', Say('شغل', 'Working'), [
    Say('ربنا يقويك ويبارك في رزقك. خد نفس كل شوية وكوباية مياه.', 'May Allah give you strength and bless your provision. Breathe, and have some water.'),
    Say('كل دقيقة بنية حلوة ليها أجر. شدّ حيلك.', 'Every minute with a good intention is rewarded. Keep going.'),
  ]),
  Activity('study', '📚', Say('مذاكرة', 'Studying'), [
    Say('اللهم علّمنا ما ينفعنا. 25 دقيقة تركيز وبعدها راحة قصيرة؟', 'May Allah teach us what benefits us. 25 focused minutes, then a short break?'),
    Say('خطوة خطوة، واللي بيتفهم النهارده بيوفّر وقت بكرة.', 'Step by step. What you understand today saves time tomorrow.'),
  ]),
  Activity('family', '👨‍👩‍👧', Say('مع العيلة', 'With family'), [
    Say('أحلى وقت. ربنا يخليهم ويجمعكم على خير.', 'The best time. May Allah keep them and keep you together.'),
    Say('سيب الموبايل شوية واستمتع بيهم. أنا هنا لما ترجع.', "Put the phone down and enjoy them. I'll be here."),
  ]),
  Activity('road', '🚗', Say('مشوار', 'On the way'), [
    Say('توصل بالسلامة. الطريق فرصة حلوة للاستغفار.', 'Travel safely. The road is a good time for istighfar.'),
    Say('في حفظ الله. لو إنت اللي سايق، سيبني دلوقتي ونتكلم لما توصل.', "In Allah's care. If you're driving, leave me now and we'll talk when you arrive."),
  ]),
  Activity('sport', '🏃', Say('رياضة', 'Exercise'), [
    Say('عاش! جسمك ليه حق عليك وإنت بتدّيهوله.', 'Well done! Your body has a right over you, and you are giving it.'),
  ]),
  Activity('rest', '🛋️', Say('راحة', 'Resting'), [
    Say('الراحة كمان من اليوم. خدها من غير تأنيب ضمير.', 'Rest is part of the day too. Take it without guilt.'),
    Say('استريح كويس، والباقي هييجي في وقته.', 'Rest well. The rest will come in its time.'),
  ]),
];

/// How far the morning's main task got.
const taskAnswers = [
  Activity('task_done', '✅', Say('خلصتها', 'Done'), [
    Say('ما شاء الله! دي كانت أهم حاجة وخلصت. الباقي مكسب.', 'Masha Allah! The main thing is done. The rest is a bonus.'),
  ]),
  Activity('task_going', '✍️', Say('شغال فيها', 'Working on it'), [
    Say('حلو أوي. كمّل حتة صغيرة وشوف هتوصل لفين.', 'Very good. Do one small piece more and see where it takes you.'),
  ]),
  Activity('task_not', '⏳', Say('لسه', 'Not yet'), [
    Say('ولا يهمك، اليوم لسه فيه. جرّب 10 دقايق بس تبدأ بيهم.', "That's fine, there's still time. Try just 10 minutes to begin."),
  ]),
];

/// What the coach says to how a day or a night's sleep was, by score (1 to 4).
Say replyToMood(int score, {required bool morning}) => switch ((morning, score)) {
      (true, >= 3) => const Say('الحمد لله. خلّي النشاط ده في أهم حاجة الأول.', 'Alhamdulillah. Put that energy into the main thing first.'),
      (true, 2) => const Say('ماشي، نبدأ على مهلنا. حاجة صغيرة الأول والباقي هييجي.', "Fine, let's start slowly. One small thing first."),
      (true, _) => const Say('سلامتك. خفّف على نفسك النهارده، وحاول تنام بدري الليلة.', 'Take care. Go easy on yourself today and try to sleep early tonight.'),
      (false, >= 3) => const Say('الحمد لله على يوم حلو. اكتب أحلى حاجة فيه عشان تفتكرها.', 'Alhamdulillah for a good day. Write down its best part so you remember it.'),
      (false, 2) => const Say('يوم عادي وعدّى على خير. إيه حاجة صغيرة عجبتك فيه؟', 'An ordinary day that passed well. What small thing did you like?'),
      (false, _) => const Say('معلش، ربنا يهوّنها عليك. لو حابب تحكي، أنا سامع.', "I'm sorry. May Allah make it easy. If you'd like to talk, I'm listening."),
    };

const noteReplies = [
  Say('كتبتها في يومك.', 'Written in your day.'),
  Say('شكرًا إنك حكيتلي. محفوظة في يومك.', "Thank you for telling me. It's kept in your day."),
];

/// The same day always gets the same reply; the next day another.
Say pickReply(List<Say> from, DateTime now) => from[(now.day + now.month) % from.length];

/// The coach's opening words. [name] may be empty; [task] is the morning's
/// main task.
Say opening(Visit visit, {String name = '', String task = ''}) {
  final n = name.trim();
  final ar = n.isEmpty ? '' : ' يا $n', en = n.isEmpty ? '' : ', $n';
  return switch (visit) {
    Visit.morning => Say('صباح الخير$ar', 'Good morning$en'),
    Visit.noon => Say('يومك ماشي إزاي$ar؟ بتعمل إيه دلوقتي؟', "How's your day going$en? What are you doing now?"),
    Visit.evening => task.isEmpty
        ? Say('إزيك$ar؟ وصلت لفين النهارده؟', 'How are you$en? Where has the day taken you?')
        : Say('إزيك$ar؟ أهم حاجة النهارده كانت «$task». وصلت لفين؟', 'How are you$en? The main thing today was “$task”. How far did you get?'),
    Visit.night => Say('اليوم خلص$ar. كان عامل إيه معاك؟', 'The day is done$en. How was it?'),
  };
}

/// The notification for a visit: title, then body.
(Say, Say) invitation(Visit visit, {String name = ''}) => (
      visit == Visit.night ? const Say('احكيلي عن يومك 🌙', 'Tell me about your day 🌙') : opening(visit, name: name),
      switch (visit) {
        Visit.morning => const Say('كُرّاستك مفتوحة على صفحة جديدة. نبدأ سوا؟', 'Your notebook is open on a new page. Shall we start?'),
        Visit.noon || Visit.evening => const Say('احكيلي بكلمة واحدة، وأنا أكتبها في يومك.', 'One word is enough. I will write it in your day.'),
        Visit.night => const Say('كلمتين قبل النوم، وتقفل الصفحة على خير.', 'A few words before sleep, and the page closes well.'),
      },
    );

/// When the coach's notifications come on a day: good morning at the user's
/// hour (never before Fajr's reminder), a check-in in the afternoon, and one
/// at night.
List<(Visit, DateTime)> planVisits(PrayerSchedule s, int wakeAt) {
  final wake = s.day.add(Duration(minutes: wakeAt));
  final earliest = s.fajr.add(const Duration(minutes: 45)), latest = s.dhuhr.subtract(const Duration(minutes: 30));
  return [
    (Visit.morning, wake.isBefore(earliest) ? earliest : (wake.isAfter(latest) ? latest : wake)),
    (Visit.noon, s.dhuhr.add(s.asr.difference(s.dhuhr) ~/ 2)),
    (Visit.night, s.isha.add(const Duration(minutes: 75))),
  ];
}
