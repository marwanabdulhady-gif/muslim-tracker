import 'companion.dart' show Say;

/// How the coach asks, by how long the same thing has been put off: it starts
/// with tenderness and only gets firm after that. One "yes" takes it back.
enum Tone { tender, caring, playful, firm }

/// The coach's questions over other apps: {p} is the prayer, {n} the user's
/// name. Prayers have two lines for each [Tone], then two for the last minutes
/// of the prayer's time; the others have one for each. Warnings are only ever
/// quoted verses and hadiths, never the coach's own words.
const prayerAsks = [
  // tender
  Say('حبيبي{n}، وقت {p} دخل. دقايق راحة مع ربنا. صلّيت؟', 'Dear friend{n}, it’s time for {p}. A few quiet minutes with Allah. Have you prayed?',
      'حبيبتي{n}، وقت {p} دخل. دقايق راحة مع ربنا. صلّيتِ؟'),
  Say('يلا نريّح قلبنا شوية{n}. وقت {p} دخل، صلّيت؟', 'Let’s give our hearts a rest{n}. It’s time for {p}. Have you prayed?', 'يلا يا قمر، وقت {p} دخل. نريّح قلبنا شوية؟ صلّيتِ؟'),
  // caring
  Say('عارف إن يومك زحمة{n}. صلاة {p} هتريّح قلبك. صلّيت؟', 'I know your day is full{n}. {p} will rest your heart. Have you prayed?',
      'عارفة إن يومك زحمة{n}. صلاة {p} هتريّح قلبك. صلّيتِ؟'),
  Say('دقيقتين وضوء هيفرقوا في يومك كله{n}. صلّيت {p}؟', 'Two minutes of wudu will change your whole day{n}. Have you prayed {p}?',
      'دقيقتين وضوء ووشّك ينوّر يا قمر. صلّيتِ {p}؟'),
  // playful
  Say('هز طولك يا وحش! قوم اتوضّى كده وصلّي على النبي عليه الصلاة والسلام. صلّيت {p}؟', 'Up you get, champ! Make wudu, and send salawat on the Prophet, peace be upon him. Have you prayed {p}?',
      'القمر ماصلّتش {p} لسه ليه؟ قومي اتوضّي كده وصلّي على النبي عليه الصلاة والسلام. صلّيتِ؟'),
  Say('الموبايل مش هيطير{n}، بس وقت {p} بيطير! صلّيت؟', 'The phone won’t fly away{n}, but the time for {p} does! Have you prayed?',
      'ينفع كده{n}؟ كل الطعامة دي ولسه ماصلّيتيش {p}؟ يلا يا قمر! صلّيتِ؟'),
  // firm
  Say('كفاية تأجيل{n}. سيب اللي في إيدك وقوم صلّي {p} دلوقتي. صلّيت؟', 'Enough putting it off{n}. Leave what you’re doing and pray {p} now. Have you prayed?',
      'كفاية تأجيل يا قمر. سيبي اللي في إيدك وقومي صلّي {p} دلوقتي. صلّيتِ؟'),
  Say('سألتك كذا مرة{n}، والصلاة أهم من أي حاجة. قوم صلّي {p}. صلّيت؟', 'I’ve asked you several times{n}, and prayer comes before anything. Go and pray {p}. Have you prayed?',
      'سألتك كذا مرة{n}، والصلاة أهم من أي حاجة. قومي صلّي {p}. صلّيتِ؟'),
  // the last minutes
  Say('هز طولك يا وحش، وقت {p} مش هيكمّل دقايق! قوم اتوضّى وصلّي. صلّيت؟', 'Up, champ, {p} has only minutes left! Make wudu and pray. Have you prayed?',
      'يلا يا قمر، وقت {p} مش هيكمّل دقايق! قومي اتوضّي وصلّي. صلّيتِ؟'),
  Say('الوقت بيخلص{n}! {p} قرّب يخرج. قوم حالًا. صلّيت؟', 'Time is running out{n}! {p} is almost over. Get up now. Have you prayed?',
      'الوقت بيخلص{n}! {p} قرّب يخرج. قومي حالًا. صلّيتِ؟'),
];

const quranAsks = [
  Say('حبيبي{n}، وردك مستنيك. قريته النهارده؟', 'Dear friend{n}, your Quran is waiting. Have you read today?', 'حبيبتي{n}، وردك مستنيكِ. قريتيه النهارده؟'),
  Say('لو يومك كان تقيل{n}، صفحة واحدة تهوّنه. قريت وردك؟', 'If the day was heavy{n}, one page makes it lighter. Have you read your Quran?',
      'لو يومك كان تقيل{n}، صفحة واحدة تهوّنه. قريتِ وردك؟'),
  Say('قلّبت كام صفحة على الموبايل النهارده{n}؟ طب ووردك من القرآن، قريته؟', 'How many screens have you scrolled today{n}? And your Quran, have you read it?',
      'قلّبتِ كام صفحة على الموبايل النهارده{n}؟ طب والقمر قرت وردها من القرآن؟'),
  Say('الورد النهارده مش بكرة{n}. قريته؟', 'Today’s Quran is for today, not tomorrow{n}. Have you read it?', 'الورد النهارده مش بكرة{n}. قريتيه؟'),
];

const morningAzkarAsks = [
  Say('صباح الفل{n}. قلت أذكار الصباح؟', 'A lovely morning to you{n}. Have you said the morning adhkar?', 'صباح الفل{n}. قلتِ أذكار الصباح؟'),
  Say('ابدأ يومك وقلبك مطمّن{n}. قلت أذكار الصباح؟', 'Start your day with a calm heart{n}. Have you said the morning adhkar?',
      'ابدئي يومك وقلبك مطمّن{n}. قلتِ أذكار الصباح؟'),
  Say('القهوة لوحدها مش كفاية{n}! قلت أذكار الصباح؟', 'Coffee alone won’t do{n}! Have you said the morning adhkar?', 'القمر صحي! بس القهوة لوحدها مش كفاية. قلتِ أذكار الصباح؟'),
  Say('قبل أي حاجة تانية{n}: أذكار الصباح. قلتها؟', 'Before anything else{n}: the morning adhkar. Have you said them?', 'قبل أي حاجة تانية{n}: أذكار الصباح. قلتيها؟'),
];

const eveningAzkarAsks = [
  Say('مساء الورد{n}. قلت أذكار المساء؟', 'A sweet evening to you{n}. Have you said the evening adhkar?', 'مساء الورد يا قمر. قلتِ أذكار المساء؟'),
  Say('تعبت النهارده{n}؟ الذكر يريّح قلبك. قلت أذكار المساء؟', 'Tired today{n}? Remembrance rests the heart. Have you said the evening adhkar?',
      'تعبتِ النهارده{n}؟ الذكر يريّح قلبك. قلتِ أذكار المساء؟'),
  Say('الموبايل بيتشحن كل يوم{n}، وإنت كمان محتاج تشحن! قلت أذكار المساء؟', 'Your phone gets charged every day{n}. You need it too! Have you said the evening adhkar?',
      'الموبايل بيتشحن كل يوم، والقمر كمان محتاج يشحن! قلتِ أذكار المساء؟'),
  Say('اليوم قرّب يخلص{n}. أذكار المساء دلوقتي. قلتها؟', 'The day is almost over{n}. Evening adhkar, now. Have you said them?',
      'اليوم قرّب يخلص{n}. أذكار المساء دلوقتي. قلتيها؟'),
];

/// After "not yet".
const laterReplies = [
  Say('ولا يهمك، هفكّرك كمان شوية', 'Don’t worry, I’ll remind you in a while'),
  Say('ربنا يعينك. خد وقتك وأنا راجعلك', 'May Allah help you. Take your time, I’ll be back', 'ربنا يعينك. خدي وقتك وأنا راجعالك'),
  Say('ماشي، بس أنا زنّان وراجعلك!', 'Fine, but I’m a nag and I’ll be back!', 'ماشي يا قمر، بس أنا زنّانة وراجعالك!'),
  Say('تمام، بس دي آخر مرة تأجّل فيها. راجعلك', 'Alright, but let this be the last time. I’ll be back', 'تمام، بس دي آخر مرة تأجّلي فيها. راجعالك'),
];

/// After "I did". {p} is what was written in the day.
const doneReplies = [
  Say('ربنا يتقبّل منك يا رب. اتسجّل في يومك: {p}', 'May Allah accept it from you. Written in your day: {p}'),
  Say('ربنا يريّح قلبك دايمًا. اتسجّل في يومك: {p}', 'May Allah always rest your heart. Written in your day: {p}'),
  Say('أيوه كده، ريّحتني من الزن! اتسجّل في يومك: {p}', 'There we go, no nagging needed! Written in your day: {p}', 'أيوه كده يا قمر، ريّحتيني من الزن! اتسجّل في يومك: {p}'),
  Say('أيوه كده يا وحش! كمّل على كده. اتسجّل في يومك: {p}', 'That’s it, champ! Keep it up. Written in your day: {p}', 'أيوه كده يا قمر، نوّرتِ يومك! كمّلي على كده. اتسجّل في يومك: {p}'),
];

/// The coach's lines asking about [key], from tender to firm.
List<String> askLines(String key, {required String what, required String name, required String lang, required bool her}) => [
      for (final s in switch (key) { 'azkar_morning' => morningAzkarAsks, 'azkar_evening' => eveningAzkarAsks, 'quran' => quranAsks, _ => prayerAsks })
        s.named(name).of(lang, her: her).replaceAll('{p}', what),
    ];
