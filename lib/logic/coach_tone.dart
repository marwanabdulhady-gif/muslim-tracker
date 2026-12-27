import '../models/daily_entry.dart';
import 'companion.dart' show Say;
import 'day_score.dart' show fardPrayers;
import 'rest_days.dart';

/// How the coach says something. It starts gently and grows firmer only when
/// the same thing has been left again and again.
enum CoachTone { tender, sympathetic, playful, firm }

/// The tone for something left [misses] times in a row. After a hard day
/// ([gentle]) the coach never pushes.
CoachTone toneAfter(int misses, {bool gentle = false}) => switch (misses) {
      <= 0 => CoachTone.tender,
      1 => CoachTone.sympathetic,
      _ when gentle => CoachTone.sympathetic,
      2 => CoachTone.playful,
      _ => CoachTone.firm,
    };

/// [toneAfter] for one thing: [id] left [misses] times by the user.
CoachTone toneFor(String id, int misses, {bool gentle = false, bool her = false}) =>
    toneAfter(misses, gentle: gentle || (her && mayBeExcused(id)));

/// Things a woman may rightly be leaving for some days, so the coach
/// stays kind about them: the journal can't tell why they're open.
bool mayBeExcused(String id) {
  final about = id.startsWith('ins_') ? id.substring(4) : id;
  return about == 'quran' || about == 'hifz' || about == 'night' || about == 'streak' || about.startsWith('prayer_');
}

/// Whether [id] (a suggestion's id, or 'prayer_' and a prayer) was left open on
/// [page]; null when the page can't tell.
bool? _left(String id, DailyEntry page) => switch (id) {
      'azkar_am' => page.azkar['morning'] != true,
      'azkar_pm' => page.azkar['evening'] != true,
      'azkar_sleep' => page.azkar['sleep'] != true,
      'quran' => !page.quranRead,
      'task_set' => page.mainTask.trim().isEmpty,
      'task_done' => page.mainTask.trim().isEmpty ? null : !page.mainTaskCompleted,
      'water' => page.waterIntake < 4,
      _ when id.startsWith('habit:') => page.roleSpecificTasks[id] != true,
      _ when id.startsWith('prayer_') => page.prayerStatus[id.substring(7)]?.fard != true,
      _ => null,
    };

/// Whether anything at all was written on [page]. A day the journal stayed
/// closed says nothing about what was done.
bool wroteOn(DailyEntry page) =>
    fardPrayers.any((k) => page.prayerStatus[k]?.fard == true) ||
    page.azkar.containsValue(true) ||
    page.quranRead ||
    page.mainTask.trim().isNotEmpty ||
    page.waterIntake > 0 ||
    page.roleSpecificTasks.entries.any((e) => e.value && e.key.startsWith('habit:')) ||
    page.reflection.trim().isNotEmpty;

/// How many days in a row before [day] the user left [id] open. [pageOf] gives
/// a day's page, or null. Stops at the first day it was done, or that nothing
/// is known about.
int missesBefore(String id, DateTime day, DailyEntry? Function(DateTime day) pageOf) {
  const most = 7;
  var n = 0;
  while (n < most) {
    final d = DateTime(day.year, day.month, day.day - n - 1), page = pageOf(d);
    if (mayBeExcused(id) && RestDays.saved().touches(d)) break; // nothing was missed
    if (page == null || !wroteOn(page) || _left(id, page) != true) break;
    n++;
  }
  // The sleep adhkar and the small habits came later than the rest: pages from
  // before can't tell.
  if ((id == 'azkar_sleep' || id.startsWith('habit:')) && n > 0) {
    final before = pageOf(DateTime(day.year, day.month, day.day - n - 1));
    if (before == null || _left(id, before) != false) return 0;
  }
  return n;
}

/// The same for a [day] from [today] on, whose own pages aren't written yet.
/// Doing it today starts the count again; days ahead aren't counted as missed.
int missesAhead(String id, DateTime day, DateTime today, DailyEntry? Function(DateTime day) pageOf) {
  if (DateTime(day.year, day.month, day.day).isAfter(today)) {
    final page = pageOf(today);
    if (page != null && _left(id, page) == false) return 0;
  }
  return missesBefore(id, today, pageOf);
}

typedef CoachNudge = (Say title, Say body);

/// What the coach says about something left open, by its id and the tone.
/// Tender ones are where they always were. It may show on a locked phone, so
/// no line says for how long. The jokes are about the phone and the busy day,
/// never about worship itself.
CoachNudge? nudgeFor(String id, CoachTone tone) => _nudges[id.startsWith('prayer_') ? 'prayer' : id.startsWith('habit:') ? 'habit' : id]?[tone];

/// Said shortly before a prayer's time ends, to someone who keeps letting it
/// go by; null while the tone is still a gentle one.
CoachNudge? lastCall(CoachTone tone) => switch (tone) {
      CoachTone.playful => const (
          Say('هز طولك يا وحش، {p} فاضل عليها دقايق!', 'Up you get, champ: only minutes left for {p}!', 'يلا يا قمر، {p} فاضل عليها دقايق!'),
          Say('قوم اتوضى كده وصلّي ع النبي.', 'Go make wudu, and off you go.', 'قومي اتوضي كده وصلّي ع النبي.')
        ),
      CoachTone.firm => const (
          Say('{p} وقتها بيخلص{n}. قوم دلوقتي.', "{p}'s time is ending{n}. Get up now.", '{p} وقتها بيخلص{n}. قومي دلوقتي.'),
          Say('سيب كل حاجة. اللي في إيدك يستنى، والصلاة لأ.', "Leave everything. What you're doing can wait; prayer can't.", 'سيبي كل حاجة. اللي في إيدك يستنى، والصلاة لأ.')
        ),
      _ => null,
    };

/// A nudge as one sentence, for a note inside the app.
String inOneLine(CoachNudge nudge, String lang, {bool her = false, String name = ''}) {
  final title = nudge.$1.named(name).of(lang, her: her);
  return '$title${RegExp(r'[.!؟?]$').hasMatch(title) ? '' : '.'} ${nudge.$2.of(lang, her: her)}';
}

const _nudges = <String, Map<CoachTone, CoachNudge>>{
  // the user's own small habits; which one isn't said, it may be private
  'habit': {
    CoachTone.sympathetic: (
      Say('عارف إن يومك زحمة{n}', 'I know your day is full{n}', 'عارفة إن يومك زحمة{n}'),
      Say('دقيقتين صغيرين لعادتك، وأعملها معاك.', 'Two small minutes for your habit. I will do it with you.', 'دقيقتين صغيرين لعادتك، وأعملها معاكي.')
    ),
    CoachTone.playful: (
      Say('عادتك بتسأل عليك يا وحش', 'Your habit is asking about you, champ', 'عادتك بتسأل عليكي يا قمر'),
      Say('بتقول إن الموبايل خدك منها. نصالحها؟', 'It says the phone stole you away. Shall we make up?', 'بتقول إن الموبايل خدك منها. نصالحها؟')
    ),
    CoachTone.firm: (
      Say('قوم اعملها دلوقتي{n}', 'Get up and do it now{n}', 'قومي اعمليها دلوقتي{n}'),
      Say('إنت اللي اخترتها لنفسك. دقيقتين وتبقى خلصت.', 'You chose it for yourself. Two minutes and it is done.', 'إنتي اللي اخترتيها لنفسك. دقيقتين وتبقي خلصتي.')
    ),
  },
  'prayer': {
    CoachTone.sympathetic: (
      Say('{p} مستنياك{n}', '{p} is waiting for you{n}', 'يلا يا قمر، {p} مستنياكِ'),
      Say('عارف إن اليوم زحمة. خمس دقايق وهتحس إنك أخف.', 'I know the day is full. Five minutes, and you will feel lighter.', 'عارفة إن اليوم زحمة. خمس دقايق وهتحسي إنك أخف.')
    ),
    CoachTone.playful: (
      Say('هز طولك يا وحش، {p}!', 'Up you get, champ: {p}!', 'القمر ماصلّتش {p} ليه؟'),
      Say('سيب الموبايل يشحن شوية، وقوم اتوضى.', 'Let the phone rest a bit, and go make wudu.', 'ينفع يبقى فيه طعامة كده ومتصليش؟ يلا يا قمر.')
    ),
    CoachTone.firm: (
      Say('قوم صلّي {p} دلوقتي{n}', 'Get up and pray {p} now{n}', 'قومي صلّي {p} دلوقتي{n}'),
      Say('الوقت بيجري ومش هيستنى. اتوضى وصلّي. ولو صلّيت، علّم عليها.', "Time is running and won't wait. Make wudu and pray. If you already have, tick it.",
          'الوقت بيجري ومش هيستنى. اتوضي وصلّي. ولو صلّيتي، علّمي عليها.')
    ),
  },
  'azkar_am': {
    CoachTone.sympathetic: (
      Say('الصبح بيجري{n}، عارف', 'Mornings fly by{n}, I know', 'الصبح بيجري{n}، عارفة'),
      Say('خد لنفسك دقايق هادية مع أذكار الصبح. تستاهلها.', 'Take a few calm minutes with the morning adhkar. You deserve them.', 'خدي لنفسك دقايق هادية مع أذكار الصبح. تستاهليها.')
    ),
    CoachTone.playful: (
      Say('صحصح يا وحش!', 'Wake up, champ!', 'صحصحي يا قمر!'),
      Say('قبل ما الموبايل يخطفك، أذكار الصبح الأول.', 'Before the phone runs off with you: morning adhkar first.', 'قبل ما الموبايل يخطفك، أذكار الصبح الأول.')
    ),
    CoachTone.firm: (
      Say('أذكار الصبح دلوقتي{n}', 'Morning adhkar, now{n}'),
      Say('وقتها بيخلص. افتحها وقولها، وبعدها كمّل يومك.', 'Their time is running out. Open them, say them, then get on with your day.', 'وقتها بيخلص. افتحيها وقوليها، وبعدها كمّلي يومك.')
    ),
  },
  'azkar_pm': {
    CoachTone.sympathetic: (
      Say('اليوم كان طويل عليك{n}', "It's been a long day{n}", 'اليوم كان طويل عليكِ{n}'),
      Say('ريّح قلبك بأذكار المسا. دقايق وأنا معاك.', "Rest your heart with the evening adhkar. A few minutes, and I'm with you.", 'ريّحي قلبك بأذكار المسا. دقايق وأنا معاكِ.')
    ),
    CoachTone.playful: (
      Say('الموبايل خدك مننا يا وحش؟', 'Has the phone taken you from us, champ?', 'الموبايل خدك مننا يا قمر؟'),
      Say('طب بما إنه في إيدك، نقول أذكار المسا سوا.', "Well, since it's in your hand, let's say the evening adhkar.", 'طب بما إنه في إيدك، نقول أذكار المسا سوا.')
    ),
    CoachTone.firm: (
      Say('أذكار المسا دلوقتي{n}', 'Evening adhkar, now{n}'),
      Say('من غير تأجيل المرة دي. افتحها وابدأ بأول ذكر.', 'No putting it off this time. Open them and begin with the first.', 'من غير تأجيل المرة دي. افتحيها وابدئي بأول ذكر.')
    ),
  },
  'azkar_sleep': {
    CoachTone.sympathetic: (
      Say('تعبت النهارده{n}؟', 'Tired today{n}?', 'تعبتِ النهارده{n}؟'),
      Say('أذكار النوم وانت في سريرك، وتنام وقلبك هادي.', 'The sleep adhkar from your bed, and you sleep with a calm heart.', 'أذكار النوم وانتِ في سريرك، وتنامي وقلبك هادي.')
    ),
    CoachTone.playful: (
      Say('لسه صاحي يا وحش؟', 'Still up, champ?', 'لسه صاحية يا قمر؟'),
      Say('آخر حاجة في الموبايل النهارده تبقى أذكار النوم. وبعدها هو كمان ينام.', 'Let the last thing on the phone tonight be the sleep adhkar. Then it can sleep too.')
    ),
    CoachTone.firm: (
      Say('كفاية كده النهارده{n}', "That's enough for today{n}"),
      Say('سيب اللي في إيدك، قول أذكار النوم، ونام.', 'Put it all down, say the sleep adhkar, and sleep.', 'سيبي اللي في إيدك، قولي أذكار النوم، ونامي.')
    ),
  },
  'quran': {
    CoachTone.sympathetic: (
      Say('الأيام زحمة عليك{n}، عارف', 'The days are full{n}, I know', 'الأيام زحمة عليكِ{n}، عارفة'),
      Say('آيتين بس النهارده، والباقي ييجي واحدة واحدة.', 'Just two verses today. The rest will come little by little.')
    ),
    CoachTone.playful: (
      Say('فضّي لي خمس دقايق يا وحش', 'Give me five minutes, champ', 'فضّي لي خمس دقايق يا قمر'),
      Say('الموبايل خد نصيبه من يومك وزيادة. دور وردك.', "The phone has had its share of your day and more. Now it's your Quran's turn.")
    ),
    CoachTone.firm: (
      Say('وردك النهارده{n}، من غير بكرة', 'Your Quran today{n}, not tomorrow'),
      Say('افتح المصحف دلوقتي واقرا صفحة. صفحة واحدة، بس دلوقتي.', 'Open it now and read a page. Only one, but now.', 'افتحي المصحف دلوقتي واقري صفحة. صفحة واحدة، بس دلوقتي.')
    ),
  },
  'task_set': {
    CoachTone.sympathetic: (
      Say('دماغك مليانة{n}؟', 'A lot on your mind{n}?'),
      Say('اختار حاجة واحدة بس للنهارده، وسيب الباقي على الورق.', 'Pick just one thing for today and leave the rest on paper.', 'اختاري حاجة واحدة بس للنهارده، وسيبي الباقي على الورق.')
    ),
    CoachTone.playful: (
      Say('اليوم ماشي من غير خريطة يا وحش؟', 'Driving without a map today, champ?', 'اليوم ماشي من غير خريطة يا قمر؟'),
      Say('سطر واحد: إيه أهم حاجة؟ بدل ما اليوم هو اللي يسوق.', 'One line: what matters most? Before the day takes the wheel.')
    ),
    CoachTone.firm: (
      Say('حدّد أهم حاجة دلوقتي{n}', 'Decide what matters most, now{n}', 'حدّدي أهم حاجة دلوقتي{n}'),
      Say('يوم من غير هدف بيضيع. اكتبها في سطر وابدأ.', 'A day without an aim slips away. Write it in a line and begin.', 'يوم من غير هدف بيضيع. اكتبيها في سطر وابدئي.')
    ),
  },
  'task_done': {
    CoachTone.sympathetic: (
      Say('أهم حاجة النهارده تقيلة شوية{n}؟', "Is today's main thing a heavy one{n}?"),
      Say('قسّمها، وابدأ بأصغر حتة فيها. أنا معاك.', "Break it up and start with the smallest piece. I'm with you.", 'قسّميها، وابدئي بأصغر حتة فيها. أنا معاكِ.')
    ),
    CoachTone.playful: (
      Say('أهم حاجة النهارده بتسأل عليك يا وحش', "Today's main thing is asking after you, champ", 'أهم حاجة النهارده بتسأل عليكِ يا قمر'),
      Say('بتقول وحشتها. عشر دقايق معاها وتفرح.', 'It says it misses you. Ten minutes would make its day.')
    ),
    CoachTone.firm: (
      Say('خلّص أهم حاجة النهارده{n}', "Finish today's main thing{n}", 'خلّصي أهم حاجة النهارده{n}'),
      Say('اقفل كل حاجة تانية نص ساعة وخلّصها. دلوقتي مش بالليل.', 'Close everything else for half an hour and finish it. Now, not tonight.', 'اقفلي كل حاجة تانية نص ساعة وخلّصيها. دلوقتي مش بالليل.')
    ),
  },
  'water': {
    CoachTone.sympathetic: (
      Say('مانسيتش نفسك{n}؟', "Haven't forgotten yourself{n}, have you?", 'مانسيتيش نفسك{n}؟'),
      Say('كوباية مياه صغيرة عشان خاطري.', 'A small glass of water, for my sake.')
    ),
    CoachTone.playful: (
      Say('إنت جمل ولا إيه يا وحش؟', 'Are you a camel, champ?', 'إيه الصبر ده على العطش يا قمر؟'),
      Say('الشاي مش محسوب. كوباية مياه يلا.', "Tea doesn't count. A glass of water, go on.")
    ),
    CoachTone.firm: (
      Say('اشرب مياه دلوقتي{n}', 'Drink some water now{n}', 'اشربي مياه دلوقتي{n}'),
      Say('قوم هات كوباية واشربها قبل ما ترجع للي في إيدك.', 'Get up, fetch a glass and drink it before you go back.', 'قومي هاتي كوباية واشربيها قبل ما ترجعي للي في إيدك.')
    ),
  },
};
