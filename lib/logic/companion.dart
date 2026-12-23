import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'coach_tone.dart';
import 'day_score.dart' show fardPrayers;
import 'next_step.dart';
import 'prayer_schedule.dart';

/// A line in both languages. Arabic speaks differently to a woman: [arHer] is
/// written wherever the words change.
class Say {
  final String ar, en;
  final String? arHer;
  const Say(this.ar, this.en, [this.arHer]);

  String of(String lang, {bool her = false}) => lang != 'ar' ? en : (her ? arHer ?? ar : ar);

  /// Puts the user's name where the line has {n}, or nothing.
  Say named(String name) {
    final n = name.trim();
    final a = n.isEmpty ? '' : ' يا $n', e = n.isEmpty ? '' : ', $n';
    return Say(ar.replaceAll('{n}', a), en.replaceAll('{n}', e), arHer?.replaceAll('{n}', a));
  }

  Say about(String task) => Say(ar.replaceAll('{t}', task), en.replaceAll('{t}', task), arHer?.replaceAll('{t}', task));
}

/// Another line each day, and the same one all day.
T pickDaily<T>(List<T> from, DateTime day, [int salt = 0]) =>
    from[(DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay + salt) % from.length];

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
    Say('ربنا يقويك ويبارك في رزقك. خد نفس كل شوية وكوباية مياه.', 'May Allah give you strength and bless your provision. Breathe, and have some water.',
        'ربنا يقويكِ ويبارك في رزقك. خدي نفس كل شوية وكوباية مياه.'),
    Say('كل دقيقة بنية حلوة ليها أجر. شدّ حيلك.', 'Every minute with a good intention is rewarded. Keep going.',
        'كل دقيقة بنية حلوة ليها أجر. شدّي حيلك.'),
  ]),
  Activity('study', '📚', Say('مذاكرة', 'Studying'), [
    Say('اللهم علّمنا ما ينفعنا. 25 دقيقة تركيز وبعدها راحة قصيرة؟', 'May Allah teach us what benefits us. 25 focused minutes, then a short break?'),
    Say('خطوة خطوة، واللي بيتفهم النهارده بيوفّر وقت بكرة.', 'Step by step. What you understand today saves time tomorrow.'),
  ]),
  Activity('family', '👨‍👩‍👧', Say('مع العيلة', 'With family'), [
    Say('أحلى وقت. ربنا يخليهم ويجمعكم على خير.', 'The best time. May Allah keep them and keep you together.'),
    Say('سيب الموبايل شوية واستمتع بيهم. أنا هنا لما ترجع.', "Put the phone down and enjoy them. I'll be here.",
        'سيبي الموبايل شوية واستمتعي بيهم. أنا هنا لما ترجعي.'),
  ]),
  Activity('road', '🚗', Say('مشوار', 'On the way'), [
    Say('توصل بالسلامة. الطريق فرصة حلوة للاستغفار.', 'Travel safely. The road is a good time for istighfar.',
        'توصلي بالسلامة. الطريق فرصة حلوة للاستغفار.'),
    Say('في حفظ الله. لو إنت اللي سايق، سيبني دلوقتي ونتكلم لما توصل.', "In Allah's care. If you're driving, leave me now and we'll talk when you arrive.",
        'في حفظ الله. لو إنتِ اللي سايقة، سيبيني دلوقتي ونتكلم لما توصلي.'),
  ]),
  Activity('sport', '🏃', Say('رياضة', 'Exercise'), [
    Say('عاش! جسمك ليه حق عليك وإنت بتدّيهوله.', 'Well done! Your body has a right over you, and you are giving it.',
        'عاش! جسمك ليه حق عليكِ وإنتِ بتدّيهوله.'),
  ]),
  Activity('rest', '🛋️', Say('راحة', 'Resting'), [
    Say('الراحة كمان من اليوم. خدها من غير تأنيب ضمير.', 'Rest is part of the day too. Take it without guilt.',
        'الراحة كمان من اليوم. خديها من غير تأنيب ضمير.'),
    Say('استريح كويس، والباقي هييجي في وقته.', 'Rest well. The rest will come in its time.',
        'استريحي كويس، والباقي هييجي في وقته.'),
  ]),
];

/// How far the morning's main task got.
const taskAnswers = [
  Activity('task_done', '✅', Say('خلصتها', 'Done'), [
    Say('ما شاء الله! دي كانت أهم حاجة وخلصت. الباقي مكسب.', 'Masha Allah! The main thing is done. The rest is a bonus.'),
  ]),
  Activity('task_going', '✍️', Say('شغال فيها', 'Working on it',
        'شغالة فيها'), [
    Say('حلو أوي. كمّل حتة صغيرة وشوف هتوصل لفين.', 'Very good. Do one small piece more and see where it takes you.',
        'حلو أوي. كمّلي حتة صغيرة وشوفي هتوصلي لفين.'),
  ]),
  Activity('task_not', '⏳', Say('لسه', 'Not yet'), [
    Say('ولا يهمك، اليوم لسه فيه. جرّب 10 دقايق بس تبدأ بيهم.', "That's fine, there's still time. Try just 10 minutes to begin.",
        'ولا يهمك، اليوم لسه فيه. جرّبي 10 دقايق بس تبدئي بيهم.'),
  ]),
];

/// What the coach says to how a day or a night's sleep was, by score (1 to 4).
Say replyToMood(int score, {required bool morning}) => switch ((morning, score)) {
      (true, >= 3) => const Say('الحمد لله. خلّي النشاط ده في أهم حاجة الأول.', 'Alhamdulillah. Put that energy into the main thing first.'),
      (true, 2) => const Say('ماشي، نبدأ على مهلنا. حاجة صغيرة الأول والباقي هييجي.', "Fine, let's start slowly. One small thing first."),
      (true, _) => const Say('سلامتك. خفّف على نفسك النهارده، وحاول تنام بدري الليلة.', 'Take care. Go easy on yourself today and try to sleep early tonight.',
        'سلامتك. خفّفي على نفسك النهارده، وحاولي تنامي بدري الليلة.'),
      (false, >= 3) => const Say('الحمد لله على يوم حلو. اكتب أحلى حاجة فيه عشان تفتكرها.', 'Alhamdulillah for a good day. Write down its best part so you remember it.',
        'الحمد لله على يوم حلو. اكتبي أحلى حاجة فيه عشان تفتكريها.'),
      (false, 2) => const Say('يوم عادي وعدّى على خير. إيه حاجة صغيرة عجبتك فيه؟', 'An ordinary day that passed well. What small thing did you like?'),
      (false, _) => const Say('معلش، ربنا يهوّنها عليك. لو حابب تحكي، أنا سامع.', "I'm sorry. May Allah make it easy. If you'd like to talk, I'm listening.",
        'معلش، ربنا يهوّنها عليكِ. لو حابة تحكي، أنا سامعة.'),
    };

const noteReplies = [
  Say('كتبتها في يومك.', 'Written in your day.'),
  Say('شكرًا إنك حكيتلي. محفوظة في يومك.', "Thank you for telling me. It's kept in your day.",
        'شكرًا إنك حكيتيلي. محفوظة في يومك.'),
];

/// The same day always gets the same reply; the next day another.
Say pickReply(List<Say> from, DateTime now) => pickDaily(from, now);

const _mornings = [
  Say('صباح الخير{n}', 'Good morning{n}'),
  Say('صباح الفل{n}', 'A lovely morning to you{n}'),
  Say('يسعد صباحك{n}', 'Happy morning{n}'),
  Say('صباح الورد{n}', 'A bright morning to you{n}'),
];

const _noons = [
  Say('إزيك{n}؟ بتعمل إيه دلوقتي؟', 'How are you{n}? What are you doing now?', 'إزيك{n}؟ بتعملي إيه دلوقتي؟'),
  Say('إيه الأخبار{n}؟ يومك ماشي إزاي؟', "What's new{n}? How's your day going?"),
  Say('قول لي{n}، يومك عامل إزاي؟', "Tell me{n}, how's your day?", 'قولي لي{n}، يومك عامل إزاي؟'),
];

const _evenings = [
  Say('إزيك{n}؟ عملت إيه النهارده؟', 'How are you{n}? What have you done today?', 'إزيك{n}؟ عملتِ إيه النهارده؟'),
  Say('إيه الأخبار{n}؟ اليوم خدك لفين؟', "What's new{n}? Where has the day taken you?"),
  Say('طمّني عليك{n}، عملت إيه من الصبح؟', 'Tell me{n}, what have you been up to since morning?', 'طمّنيني عليكِ{n}، عملتِ إيه من الصبح؟'),
];

const _taskLines = [
  Say('إزيك{n}؟ أهم حاجة النهارده كانت «{t}». وصلت لفين؟', 'How are you{n}? The main thing today was “{t}”. How far did you get?',
      'إزيك{n}؟ أهم حاجة النهارده كانت «{t}». وصلتِ لفين؟'),
  Say('إيه أخبار «{t}»{n}؟ خلصتها ولا لسه؟', "How's “{t}” going{n}? Done, or not yet?", 'إيه أخبار «{t}»{n}؟ خلصتيها ولا لسه؟'),
];

const _nights = [
  Say('اليوم خلص{n}. كان عامل إيه معاك؟', 'The day is done{n}. How was it?', 'اليوم خلص{n}. كان عامل إيه معاكِ؟'),
  Say('مساء الفل{n}. احكيلي، يومك كان عامل إزاي؟', 'Good evening{n}. Tell me, how was your day?'),
  Say('قبل ما تنام{n}، يومك كان إزاي؟', 'Before you sleep{n}, how was your day?', 'قبل ما تنامي{n}، يومك كان إزاي؟'),
];

/// Lighter openings, every third day, unless things are heavy.
const _light = {
  Visit.morning: Say('صحصح يا وحش، يوم جديد{n}!', 'Rise and shine, champ. A new day{n}!', 'صحصحي يا بطلة، يوم جديد{n}!'),
  Visit.noon: Say('إيه يا وحش، اليوم غالبك ولا إنت اللي غالبه؟', 'So, champ: is the day winning, or are you?', 'إيه يا بطلة، اليوم غالبك ولا إنتِ اللي غالباه؟'),
  Visit.evening: Say('لسه فيك بطارية{n} ولا نشحنك شاي؟', 'Any battery left{n}, or shall we charge you with tea?', 'لسه فيكِ بطارية{n} ولا نشحنك شاي؟'),
  Visit.night: Say('الموبايل تعب منك النهارده{n}. وإنت، يومك كان إزاي؟', 'Your phone is tired of you today{n}. And you, how was your day?', 'الموبايل تعب منك النهارده{n}. وإنتِ، يومك كان إزاي؟'),
};

/// Openings for someone having a hard time.
const _soft = {
  Visit.morning: Say('صباح الهدوء{n}. النهارده على مهلك.', 'A calm morning{n}. Take today slowly.'),
  Visit.noon: Say('أنا جنبك{n}. عامل إيه دلوقتي؟', "I'm right here{n}. How are you now?", 'أنا جنبك{n}. عاملة إيه دلوقتي؟'),
  Visit.evening: Say('طمّني عليك{n}، أخف شوية من الصبح؟', 'How are you{n}, a little lighter than this morning?', 'طمّنيني عليكِ{n}، أخف شوية من الصبح؟'),
  Visit.night: Say('عدّيت اليوم{n}، ودي لوحدها كفاية. حاسس بإيه؟', "You made it through the day{n}, and that's enough. How do you feel?", 'عدّيتي اليوم{n}، ودي لوحدها كفاية. حاسة بإيه؟'),
};

/// What the coach picks up on from the last thing the user said they were
/// doing, before asking about now.
const _followUps = {
  'work': Say('آخر مرة كنت في الشغل{n}. ارتحت شوية؟ بتعمل إيه دلوقتي؟', 'Last time you were working{n}. Any rest since? What are you doing now?',
      'آخر مرة كنتِ في الشغل{n}. ارتحتِ شوية؟ بتعملي إيه دلوقتي؟'),
  'study': Say('المذاكرة مشيت إزاي{n}؟ ودلوقتي بتعمل إيه؟', 'How did the studying go{n}? And what are you doing now?',
      'المذاكرة مشيت إزاي{n}؟ ودلوقتي بتعملي إيه؟'),
  'family': Say('وقتك مع العيلة كان حلو{n}؟ ودلوقتي بتعمل إيه؟', 'Was it good, the time with your family{n}? And now?',
      'وقتك مع العيلة كان حلو{n}؟ ودلوقتي بتعملي إيه؟'),
  'road': Say('وصلت بالسلامة{n}؟ بتعمل إيه دلوقتي؟', 'Did you arrive safely{n}? What are you doing now?', 'وصلتِ بالسلامة{n}؟ بتعملي إيه دلوقتي؟'),
  'sport': Say('التمرين كان عامل إيه{n}؟ ودلوقتي بتعمل إيه؟', 'How was the workout{n}? And now?', 'التمرين كان عامل إيه{n}؟ ودلوقتي بتعملي إيه؟'),
  'rest': Say('ارتحت شوية{n}؟ بتعمل إيه دلوقتي؟', 'Did you get some rest{n}? What are you doing now?', 'ارتحتِ شوية{n}؟ بتعملي إيه دلوقتي؟'),
  'note': Say('آخر مرة حكيت لي: «{t}». إيه الأخبار دلوقتي{n}؟', 'Last time you told me: “{t}”. How are things now{n}?',
      'آخر مرة حكيتي لي: «{t}». إيه الأخبار دلوقتي{n}؟'),
};

const _afterBadSleep = Say('الصبح قلت لي إن نومك ماكانش كويس{n}. يومك مشي إزاي؟', "This morning you told me you hadn't slept well{n}. How did the day go?",
    'الصبح قلتِ لي إن نومك ماكانش كويس{n}. يومك مشي إزاي؟');

/// Said in the morning when the day before was a hard one.
const afterHardDay = Say('امبارح كان يوم تقيل عليك. ربنا يعوّضك النهارده بيوم أهدى.', 'Yesterday was heavy on you. May Allah make today gentler.',
    'امبارح كان يوم تقيل عليكِ. ربنا يعوّضك النهارده بيوم أهدى.');

/// The last thing the user told the coach today: an activity's id or 'note',
/// and their words.
typedef Told = ({String kind, String text});

/// The coach's opening words on [day]: other ones each day, by the user's
/// [name], and picking up on what's known: the unfinished main [task], the
/// last thing they [told] it, or a bad night ([sleptBadly]). Every few days it
/// jokes a little; when things are heavy ([gentle]) it's only kind.
Say opening(Visit visit, {required DateTime day, String name = '', String task = '', Told? told, bool sleptBadly = false, bool gentle = false}) {
  final since = told == null || (told.kind == 'note' && (told.text.trim().isEmpty || told.text.length > 60)) ? null : _followUps[told.kind];
  final light = !gentle && pickDaily(const [false, false, true], day, visit.index);
  final line = switch (visit) {
    Visit.night when sleptBadly => _afterBadSleep,
    Visit.evening when task.isNotEmpty => pickDaily(_taskLines, day).about(task),
    Visit.noon || Visit.evening when since != null => since.about(told!.text.trim()),
    _ when gentle => _soft[visit]!,
    _ when light => _light[visit]!,
    Visit.morning => pickDaily(_mornings, day),
    Visit.night => pickDaily(_nights, day),
    Visit.noon => pickDaily(_noons, day),
    Visit.evening => pickDaily(_evenings, day, 1),
  };
  return line.named(name);
}

/// Said once the user has given their name.
Say pleased(String name) => const Say('اتشرفت بيك{n}! من هنا ورايح هصبّح عليك وأسأل عن يومك.', 'Lovely to meet you{n}! From now on I will greet you and ask about your day.',
        'اتشرفت بيكِ{n}! من هنا ورايح هصبّح عليكِ وأسأل عن يومك.')
    .named(name);

/// Who the on-device model is talking to, for its instructions.
String whoItIs(String name, {required bool her, required String lang}) {
  final n = name.trim();
  if (lang != 'ar') return n.isEmpty ? '' : '\nThe user is called $n. Use the name now and then, not in every reply.';
  final gender = her ? 'المستخدمة ست، كلّميها بصيغة المؤنث (إزيك، عملتِ إيه، عايزة).' : 'المستخدم راجل، كلّمه بصيغة المذكر.';
  return '\n$gender${n.isEmpty ? '' : ' الاسم: $n، ناديه بيه من وقت للتاني مش في كل رد.'}';
}

// ---------------------------------------------------- when the app is closed

/// How much the coach talks through the day.
enum TalkLevel {
  /// Morning, noon and night.
  little(3),

  /// Also late morning and evening.
  normal(5),

  /// Also mid-morning and after Maghrib.
  lots(7);

  /// The most messages in a day.
  final int perDay;
  const TalkLevel(this.perDay);
}

/// One message from the coach on a phone whose app is closed.
class Touch {
  final DateTime at;
  final Say title, body;

  /// What tapping it opens: 'morning', 'talk', or 'step:' and a suggestion.
  final String opens;
  const Touch(this.at, this.title, this.body, this.opens);
}

const _bodies = {
  Visit.morning: [
    Say('كُرّاستك مفتوحة على صفحة جديدة. نبدأ سوا؟', 'Your notebook is open on a new page. Shall we start?'),
    Say('نمت كويس؟ تعالى نرتّب يومك في دقيقة.', 'Slept well? Come, one minute and the day is planned.', 'نمتِ كويس؟ تعالي نرتّب يومك في دقيقة.'),
  ],
  Visit.noon: [
    Say('احكيلي بكلمة واحدة، وأنا أكتبها في يومك.', 'One word is enough. I will write it in your day.'),
    Say('خد نفس، وقول لي وصلت لفين.', 'Take a breath, and tell me where you are.', 'خدي نفس، وقولي لي وصلتِ لفين.'),
  ],
  Visit.evening: [
    Say('أهم حاجة كتبتها الصبح أخبارها إيه؟', 'How is the main thing you wrote this morning?', 'أهم حاجة كتبتيها الصبح أخبارها إيه؟'),
  ],
  Visit.night: [
    Say('كلمتين قبل النوم، وتقفل الصفحة على خير.', 'A few words before sleep, and the page closes well.', 'كلمتين قبل النوم، وتقفلي الصفحة على خير.'),
    Say('إيه أحلى حاجة حصلت النهارده؟', 'What was the best part of today?'),
  ],
};

/// What the coach says about something still open, by the suggestion's id.
/// Shown on a locked phone, so nothing private: no task, no numbers.
const _stepLines = {
  'azkar_am': (Say('لسه وقت أذكار الصبح{n}', 'Still time for morning adhkar{n}'), Say('دقايق قليلة، نقولها سوا؟', 'A few minutes. Shall we say them together?')),
  'azkar_pm': (Say('مساء الفل{n}', 'Good evening{n}'), Say('قلت أذكار المسا؟ نقولها سوا؟', 'Have you said the evening adhkar? Together?', 'قلتِ أذكار المسا؟ نقولها سوا؟')),
  'azkar_sleep': (Say('تصبح على خير{n}', 'Good night{n}', 'تصبحي على خير{n}'), Say('نقول أذكار النوم سوا قبل ما تنام؟', 'Shall we say the sleep adhkar together first?', 'نقول أذكار النوم سوا قبل ما تنامي؟')),
  'quran': (Say('وردك مستنيك{n}', 'Your Quran is waiting{n}', 'وردك مستنيكِ{n}'), Say('ولو صفحة واحدة النهارده.', 'Even one page today.')),
  'task_set': (
    Say('إيه أهم حاجة النهارده{n}؟', 'What matters most today{n}?'),
    Say('اكتبها في سطر وأنا أفكّرك بيها.', 'Write it in a line and I will remind you.', 'اكتبيها في سطر وأنا أفكّرك بيها.')
  ),
  'task_done': (
    Say('إيه أخبار أهم حاجة النهارده{n}؟', "How's the main thing today{n}?"),
    Say('لو خلصت علّم عليها، ولو لسه نكمّل حتة صغيرة.', 'Done? Tick it. Not yet? One small piece more.', 'لو خلصت علّمي عليها، ولو لسه نكمّل حتة صغيرة.')
  ),
  'water': (Say('شربت مياه{n}؟', 'Had some water{n}?', 'شربتِ مياه{n}؟'), Say('كوباية دلوقتي وترجع أنشط.', 'One glass now and you come back sharper.', 'كوباية دلوقتي وترجعي أنشط.')),
};

/// Everything the coach says on one day from outside the app, at calm times
/// between the prayers. [today] is the day's page as far as it's known, so
/// what's done isn't asked about; [met] are the visits already answered.
/// [quiet] are suggestions other reminders already bring. [toneOf] tells how to
/// say a suggestion; [gentle] keeps the greetings kind after a hard day.
List<Touch> planTouches({
  required PrayerSchedule schedule,
  required int wakeAt,
  required TalkLevel level,
  required DailyEntry today,
  required UserRole role,
  Set<String>? habits,
  Set<Visit> met = const {},
  Set<String> quiet = const {},
  String name = '',
  CoachTone Function(String step)? toneOf,
  bool gentle = false,
}) {
  final s = schedule, day = schedule.day;
  final visits = planVisits(s, wakeAt);
  final wake = visits.first.$2, noon = visits[1].$2;
  final slots = <(DateTime, Visit?, TalkLevel)>[
    for (final (v, at) in visits) (at, v, v == Visit.evening ? TalkLevel.normal : TalkLevel.little),
    (wake.add((noon.difference(wake)) * (2 / 3)), null, TalkLevel.normal),
    (wake.add((noon.difference(wake)) * (1 / 3)), null, TalkLevel.lots),
    (s.maghrib.add(const Duration(minutes: 40)), null, TalkLevel.lots),
  ]..sort((a, b) => a.$1.compareTo(b.$1));

  bool nearVisit(DateTime at) => visits.any((v) => v.$2.difference(at).abs() < const Duration(minutes: 45));
  final taskOpen = today.mainTask.trim().isNotEmpty && !today.mainTaskCompleted;
  final said = <String>{...quiet};
  final out = <Touch>[];
  for (final (at, visit, from) in slots) {
    if (from.index > level.index) continue;
    if (visit != null) {
      if (met.contains(visit)) continue;
      final body = visit == Visit.evening && !taskOpen ? _bodies[Visit.noon]! : _bodies[visit]!;
      if (visit == Visit.evening) said.add('task_done');
      out.add(Touch(at, opening(visit, day: day, name: name, gentle: gentle), pickDaily(body, day), visit == Visit.morning ? 'morning' : 'talk'));
      continue;
    }
    if (nearVisit(at)) continue;
    final step = findNextSteps(today: today, role: role, schedule: s, now: at, habits: habits)
        .where((x) => _stepLines.containsKey(x.id) && !said.contains(x.id))
        .firstOrNull;
    if (step == null) {
      if (!said.add('chat')) continue;
      out.add(Touch(at, pickDaily(_noons, day, 1).named(name), pickDaily(_bodies[Visit.noon]!, day, 1), 'talk'));
    } else {
      said.add(step.id);
      final (title, body) = nudgeFor(step.id, toneOf?.call(step.id) ?? CoachTone.tender) ?? _stepLines[step.id]!;
      out.add(Touch(at, title.named(name), body, 'step:${step.id}'));
    }
  }
  return out;
}

/// When the coach comes by on a day: good morning at the user's hour (never
/// before Fajr's reminder), then in the afternoon, after Asr, and at night.
List<(Visit, DateTime)> planVisits(PrayerSchedule s, int wakeAt) {
  final wake = s.day.add(Duration(minutes: wakeAt));
  final earliest = s.fajr.add(const Duration(minutes: 45)), latest = s.dhuhr.subtract(const Duration(minutes: 30));
  return [
    (Visit.morning, wake.isBefore(earliest) ? earliest : (wake.isAfter(latest) ? latest : wake)),
    (Visit.noon, s.dhuhr.add(s.asr.difference(s.dhuhr) ~/ 2)),
    (Visit.evening, s.asr.add(const Duration(minutes: 75))),
    (Visit.night, s.isha.add(const Duration(minutes: 75))),
  ];
}

/// Days away after which the coach welcomes the user back.
const awayDays = 3;

/// Whole days between [last] and [now], by the calendar.
int daysAway(DateTime last, DateTime now) =>
    DateTime.utc(now.year, now.month, now.day).difference(DateTime.utc(last.year, last.month, last.day)).inDays;

/// Back after some days: glad to see them, and never a word about what was missed.
const welcomeBack = Say('وحشتني{n}', 'I missed you{n}', 'وحشتيني{n}');
const welcomeBackLine = Say('كُرّاستك زي ما سبتها. نبدأ بحاجة واحدة صغيرة؟', 'Your journal is just as you left it. Shall we start with one small thing?', 'كُرّاستك زي ما سبتيها. نبدأ بحاجة واحدة صغيرة؟');

/// Things worth a small celebration.
enum Finished { prayers, quran, task, water }

/// What [after] finished that [before], the same day's page, hadn't.
Finished? finishedNow(DailyEntry before, DailyEntry after) {
  if (before.id != after.id) return null;
  bool five(DailyEntry e) => fardPrayers.every((k) => e.prayerStatus[k]?.fard == true);
  if (!five(before) && five(after)) return Finished.prayers;
  if (!before.quranRead && after.quranRead) return Finished.quran;
  if (!before.mainTaskCompleted && after.mainTaskCompleted && after.mainTask.trim().isNotEmpty) return Finished.task;
  if (before.waterIntake < 8 && after.waterIntake >= 8) return Finished.water;
  return null;
}

Say cheerLine(Finished f, DateTime day) => pickDaily(_cheers[f]!, day);

const _cheers = {
  Finished.prayers: [
    Say('الخمس صلوات كملوا. تقبّل الله{n}', 'All five prayers. May Allah accept them{n}'),
    Say('يومك اتبارك بصلاتك{n}. تقبّل الله.', 'Five out of five{n}. May Allah accept them.'),
  ],
  Finished.quran: [
    Say('خلّصت وردك{n}! ربنا يتقبّل.', 'Your reading is done{n}! May Allah accept it.', 'خلّصتي وردك{n}! ربنا يتقبّل.'),
    Say('نوّرت يومك بالقرآن{n}.', 'You lit up your day with Quran{n}.', 'نوّرتي يومك بالقرآن{n}.'),
  ],
  Finished.task: [
    Say('خلّصتها! عاش{n}.', 'Done! Well played{n}.', 'خلّصتيها! عاش{n}.'),
    Say('أهم حاجة النهارده خلصت{n}. ارتاح شوية.', "Today's main thing is done{n}. Take a break.", 'أهم حاجة النهارده خلصت{n}. ارتاحي شوية.'),
  ],
  Finished.water: [
    Say('8 كوبايات! جسمك بيشكرك{n}.', 'Eight glasses! Your body thanks you{n}.'),
  ],
};
