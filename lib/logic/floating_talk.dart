import 'companion.dart' show Say;

/// How the coach says it. It moves to the next one each time it speaks.
enum Tone { tender, caring, firm, playful }

/// The coach's questions over other apps, a line for each [Tone] in order.
/// {p} is the prayer and {n} the user's name. Firm is short and direct, never
/// a threat; the jokes are about the phone or the day, never about worship.
const prayerAsks = [
  Say('حبيبي{n}، وقت {p} دخل. دقايق راحة مع ربنا. صلّيت؟', 'Dear friend{n}, it’s time for {p}. A few quiet minutes with Allah. Have you prayed?',
      'حبيبتي{n}، وقت {p} دخل. دقايق راحة مع ربنا. صلّيتِ؟'),
  Say('عارف إن يومك زحمة{n}. صلاة {p} هتريّح قلبك. صلّيت؟', 'I know your day is full{n}. {p} will rest your heart. Have you prayed?',
      'عارفة إن يومك زحمة{n}. صلاة {p} هتريّح قلبك. صلّيتِ؟'),
  Say('سيب اللي في إيدك{n}. وقت {p} دخل، والصلاة أولًا. صلّيت؟', 'Put down what you’re doing{n}. It’s time for {p}, and prayer comes first. Have you prayed?',
      'سيبي اللي في إيدك{n}. وقت {p} دخل، والصلاة أولًا. صلّيتِ؟'),
  Say('الموبايل مش هيطير{n}، بس الوقت بيطير! {p}: صلّيت؟', 'The phone won’t fly away{n}, but time does! {p}: have you prayed?',
      'الموبايل مش هيطير{n}، بس الوقت بيطير! {p}: صلّيتِ؟'),
];

const quranAsks = [
  Say('حبيبي{n}، وردك مستنيك. قريته النهارده؟', 'Dear friend{n}, your Quran is waiting. Have you read today?', 'حبيبتي{n}، وردك مستنيكِ. قريتيه النهارده؟'),
  Say('لو يومك كان تقيل{n}، صفحة واحدة تهوّنه. قريت وردك؟', 'If the day was heavy{n}, one page makes it lighter. Have you read your Quran?',
      'لو يومك كان تقيل{n}، صفحة واحدة تهوّنه. قريتِ وردك؟'),
  Say('الورد النهارده مش بكرة{n}. قريته؟', 'Today’s Quran is for today, not tomorrow{n}. Have you read it?', 'الورد النهارده مش بكرة{n}. قريتيه؟'),
  Say('قلّبت كام صفحة على الموبايل النهارده{n}؟ طب ووردك من القرآن، قريته؟', 'How many screens have you scrolled today{n}? And your Quran, have you read it?',
      'قلّبتِ كام صفحة على الموبايل النهارده{n}؟ طب ووردك من القرآن، قريتيه؟'),
];

const morningAzkarAsks = [
  Say('صباح الفل{n}. قلت أذكار الصباح؟', 'A lovely morning to you{n}. Have you said the morning adhkar?', 'صباح الفل{n}. قلتِ أذكار الصباح؟'),
  Say('ابدأ يومك وقلبك مطمّن{n}. قلت أذكار الصباح؟', 'Start your day with a calm heart{n}. Have you said the morning adhkar?',
      'ابدئي يومك وقلبك مطمّن{n}. قلتِ أذكار الصباح؟'),
  Say('قبل أي حاجة تانية{n}: أذكار الصباح. قلتها؟', 'Before anything else{n}: the morning adhkar. Have you said them?', 'قبل أي حاجة تانية{n}: أذكار الصباح. قلتيها؟'),
  Say('القهوة لوحدها مش كفاية{n}! قلت أذكار الصباح؟', 'Coffee alone won’t do{n}! Have you said the morning adhkar?', 'القهوة لوحدها مش كفاية{n}! قلتِ أذكار الصباح؟'),
];

const eveningAzkarAsks = [
  Say('مساء الورد{n}. قلت أذكار المساء؟', 'A sweet evening to you{n}. Have you said the evening adhkar?', 'مساء الورد{n}. قلتِ أذكار المساء؟'),
  Say('تعبت النهارده{n}؟ الذكر يريّح قلبك. قلت أذكار المساء؟', 'Tired today{n}? Remembrance rests the heart. Have you said the evening adhkar?',
      'تعبتِ النهارده{n}؟ الذكر يريّح قلبك. قلتِ أذكار المساء؟'),
  Say('اليوم قرّب يخلص{n}. أذكار المساء دلوقتي. قلتها؟', 'The day is almost over{n}. Evening adhkar, now. Have you said them?',
      'اليوم قرّب يخلص{n}. أذكار المساء دلوقتي. قلتيها؟'),
  Say('الموبايل بيتشحن كل يوم{n}، وإنت كمان محتاج تشحن! قلت أذكار المساء؟', 'Your phone gets charged every day{n}. You need it too! Have you said the evening adhkar?',
      'الموبايل بيتشحن كل يوم{n}، وإنتِ كمان محتاجة تشحني! قلتِ أذكار المساء؟'),
];

/// After "not yet".
const laterReplies = [
  Say('ولا يهمك، هفكّرك كمان شوية', 'Don’t worry, I’ll remind you in a while'),
  Say('ربنا يعينك. خد وقتك وأنا راجعلك', 'May Allah help you. Take your time, I’ll be back', 'ربنا يعينك. خدي وقتك وأنا راجعالك'),
  Say('ماشي، بس ما تأجّلش كتير. راجعلك', 'Alright, but don’t put it off long. I’ll be back', 'ماشي، بس ما تأجّليش كتير. راجعالك'),
  Say('ماشي، بس أنا زنّان وراجعلك!', 'Fine, but I’m a nag and I’ll be back!', 'ماشي، بس أنا زنّانة وراجعالك!'),
];

/// After "I did". {p} is what was written in the day.
const doneReplies = [
  Say('ربنا يتقبّل منك يا رب. اتسجّل في يومك: {p}', 'May Allah accept it from you. Written in your day: {p}'),
  Say('ربنا يريّح قلبك دايمًا. اتسجّل في يومك: {p}', 'May Allah always rest your heart. Written in your day: {p}'),
  Say('كده تمام. كمّل على كده. اتسجّل في يومك: {p}', 'That’s it. Keep it up. Written in your day: {p}', 'كده تمام. كمّلي على كده. اتسجّل في يومك: {p}'),
  Say('أيوه كده، ريّحتني من الزن! اتسجّل في يومك: {p}', 'There we go, no nagging needed! Written in your day: {p}', 'أيوه كده، ريّحتيني من الزن! اتسجّل في يومك: {p}'),
];

/// The coach's question about [key], one line for each [Tone].
List<String> askLines(String key, {required String what, required String name, required String lang, required bool her}) => [
      for (final s in switch (key) { 'azkar_morning' => morningAzkarAsks, 'azkar_evening' => eveningAzkarAsks, 'quran' => quranAsks, _ => prayerAsks })
        s.named(name).of(lang, her: her).replaceAll('{p}', what),
    ];
