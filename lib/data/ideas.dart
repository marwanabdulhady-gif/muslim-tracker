import '../logic/companion.dart' show Say;
import '../widgets/illustrations/coach.dart' show CoachMood;

enum IdeaKind {
  /// Goes on the day's list.
  todo,

  /// About a relative: they join the people to reach today.
  person,

  /// Needs a day and an hour: opens a new "it's agreed".
  meet,
}

/// One small thing worth doing today.
class Idea {
  final String id;
  final IdeaKind kind;
  final CoachMood mood;
  final Say text; // {who} is the relative
  const Idea(this.id, this.mood, this.text, [this.kind = IdeaKind.todo]);
}

const ideas = [
  Idea('call', CoachMood.call, Say('كلّم {who}، ولو دقيقتين', 'Call {who}, even for two minutes', 'كلّمي {who}، ولو دقيقتين'), IdeaKind.person),
  Idea('window', CoachMood.sweep, Say('افتح الشبابيك وهوّي البيت', 'Open the windows and let the air in', 'افتحي الشبابيك وهوّي البيت')),
  Idea('sunrise', CoachMood.stretch, Say('اتفرّج على الشروق أو الغروب للآخر', 'Watch a sunrise or a sunset to the end', 'اتفرّجي على الشروق أو الغروب للآخر')),
  Idea('voice', CoachMood.call, Say('ابعت لـ{who} رسالة بصوتك', 'Send {who} a message in your own voice', 'ابعتي لـ{who} رسالة بصوتك'), IdeaKind.person),
  Idea('oldphoto', CoachMood.laugh, Say('ابعت لـ{who} صورة قديمة ليكم', 'Send {who} an old photo of you both', 'ابعتي لـ{who} صورة قديمة ليكم'), IdeaKind.person),
  Idea('tea', CoachMood.tea, Say('اعزم حد بتحبه على شاي', 'Invite someone you love for tea', 'اعزمي حد بتحبيه على شاي'), IdeaKind.meet),
  Idea('clothes', CoachMood.gift, Say('طلّع حتة هدوم مش بتلبسها لحد محتاجها', 'Give away one thing you no longer wear', 'طلّعي حتة هدوم مش بتلبسيها لحد محتاجها')),
  Idea('stairs', CoachMood.strong, Say('اطلع السلم بدل الأسانسير النهارده', 'Take the stairs instead of the lift today', 'اطلعي السلم بدل الأسانسير النهارده')),
  Idea('breakfast', CoachMood.tea, Say('افطر على مهلك من غير شاشة', 'Have breakfast slowly, with no screen', 'افطري على مهلك من غير شاشة')),
  Idea('walk', CoachMood.walk, Say('اتمشّى ربع ساعة من غير موبايل', 'Walk for a quarter of an hour, phone away', 'اتمشّي ربع ساعة من غير موبايل')),
  Idea('word', CoachMood.read, Say('اتعلّم كلمة جديدة بلغة بتحبها', 'Learn a new word in a language you like', 'اتعلّمي كلمة جديدة بلغة بتحبيها')),
  Idea('subs', CoachMood.money, Say('راجع اشتراكاتك، والغي واحد مش بتستخدمه', 'Check your subscriptions and cancel one you don\'t use', 'راجعي اشتراكاتك، والغي واحد مش بتستخدميه')),
  Idea('neighbour', CoachMood.dates, Say('ودّي طبق حلو لجارك', 'Take a plate of something sweet to a neighbour', 'ودّي طبق حلو لجارتك')),
  Idea('smile', CoachMood.happy, Say('سلّم على 3 أشخاص مبتسم', 'Greet three people with a smile', 'سلّمي على 3 أشخاص وإنتي مبتسمة')),
  Idea('drawer', CoachMood.sweep, Say('رتّب درج واحد بس', 'Tidy just one drawer', 'رتّبي درج واحد بس')),
  Idea('plate', CoachMood.gift, Say('اعزم {who} على أكلة بيتي', 'Invite {who} for a home-cooked meal', 'اعزمي {who} على أكلة بيتي'), IdeaKind.person),
  Idea('photos', CoachMood.phone, Say('امسح 20 صورة مالهاش لازمة من موبايلك', 'Delete 20 photos you don\'t need', 'امسحي 20 صورة مالهاش لازمة من موبايلك')),
  Idea('letter', CoachMood.write, Say('اكتب جواب لنفسك بعد سنة', 'Write a letter to yourself a year from now', 'اكتبي جواب لنفسك بعد سنة')),
  Idea('thanks', CoachMood.flower, Say('قول شكرًا لحد ساعدك', 'Say thank you to someone who helped you', 'قولي شكرًا لحد ساعدك')),
  Idea('football', CoachMood.run, Say('لمّ أصحابك على ماتش أو لعبة', 'Gather your friends for a match or a game', 'لمّي صاحباتك على لعبة'), IdeaKind.meet),
  Idea('lamp', CoachMood.lantern, Say('اقعد ربع ساعة على نور هادي', 'Sit for a quarter of an hour in a soft light', 'اقعدي ربع ساعة على نور هادي')),
  Idea('recipe', CoachMood.think, Say('اسأل عن وصفة قديمة من البيت واكتبها', 'Ask for an old family recipe and write it down', 'اسألي عن وصفة قديمة من البيت واكتبيها')),
  Idea('sorry', CoachMood.care, Say('صالح حد زعلان منك، ولو برسالة', 'Make up with someone, even with a message', 'صالحي حد زعلان منك، ولو برسالة')),
  Idea('visit', CoachMood.gift, Say('زور {who} ومعاك حاجة بسيطة', 'Visit {who} and bring something small', 'زوري {who} ومعاكي حاجة بسيطة'), IdeaKind.person),
  Idea('fruit', CoachMood.dates, Say('كُل فاكهة بدل الحلو النهارده', 'Have fruit instead of dessert today', 'كُلي فاكهة بدل الحلو النهارده')),
  Idea('cats', CoachMood.pour, Say('حط مياه أو أكل لقطة في الشارع', 'Leave water or food for a street cat', 'حطي مياه أو أكل لقطة في الشارع')),
  Idea('desk', CoachMood.sweep, Say('رتّب المكان اللي بتشتغل فيه', 'Tidy the place where you work', 'رتّبي المكان اللي بتشتغلي فيه')),
  Idea('read', CoachMood.read, Say('اقرا صفحتين من كتاب مركون', 'Read two pages of a book you left', 'اقري صفحتين من كتاب مركون')),
  Idea('dua', CoachMood.dua, Say('ادعي لـ{who} باسمه وهو مش عارف', 'Pray for {who} by name, without telling', 'ادعي لـ{who} بالاسم من غير ما تقولي'), IdeaKind.person),
  Idea('doctor', CoachMood.watch, Say('احجز الكشف اللي بتأجّله', 'Book the check-up you keep putting off', 'احجزي الكشف اللي بتأجّليه')),
  Idea('skill', CoachMood.think, Say('اتعلّم حاجة صغيرة في عشر دقايق', 'Learn one small thing in ten minutes', 'اتعلّمي حاجة صغيرة في عشر دقايق')),
  Idea('picnic', CoachMood.walk, Say('خدوا الأكل واخرجوا تحت شجرة', 'Pack some food and eat under a tree'), IdeaKind.meet),
  Idea('plant', CoachMood.pour, Say('اسقي زرعة، أو ازرع واحدة', 'Water a plant, or plant one', 'اسقي زرعة، أو ازرعي واحدة')),
  Idea('music', CoachMood.hush, Say('اقعد دقيقتين واسمع صوت العصافير', 'Sit two minutes and listen to the birds', 'اقعدي دقيقتين واسمعي صوت العصافير')),
  Idea('teacher', CoachMood.call, Say('كلّم مدرّس أو حد علّمك حاجة واشكره', 'Call someone who taught you something, and thank them', 'كلّمي مدرّسة أو حد علّمك حاجة واشكريه')),
  Idea('water8', CoachMood.water, Say('حط إزازة مياه قدامك طول اليوم', 'Keep a bottle of water in front of you all day', 'حطي إزازة مياه قدامك طول اليوم')),
  Idea('cook', CoachMood.dates, Say('جهّز أكلة بتحبها لأهل البيت', 'Make a dish your home loves', 'جهّزي أكلة بتحبيها لأهل البيت')),
  Idea('gift', CoachMood.gift, Say('هات لـ{who} حاجة صغيرة بيحبها', 'Get {who} a little something they love', 'هاتي لـ{who} حاجة صغيرة بتفرّح'), IdeaKind.person),
  Idea('fix', CoachMood.key, Say('صلّح حاجة بسيطة في البيت مستنياك', 'Fix a small thing at home that\'s been waiting', 'صلّحي حاجة بسيطة في البيت مستنياكي')),
  Idea('list', CoachMood.write, Say('اكتب 5 حاجات بتحبها في نفسك', 'Write five things you like about yourself', 'اكتبي 5 حاجات بتحبيها في نفسك')),
  Idea('friend', CoachMood.wave, Say('اتفق مع صاحبك القديم تتقابلوا', 'Set a day to see an old friend', 'اتفقي مع صاحبتك القديمة تتقابلوا'), IdeaKind.meet),
  Idea('noads', CoachMood.phone, Say('اقفل إشعارات تطبيق بيشتّتك', 'Turn off notifications for an app that distracts you', 'اقفلي إشعارات تطبيق بيشتّتك')),
  Idea('library', CoachMood.read, Say('روحوا مكتبة أو معرض سوا', 'Go to a bookshop or a fair together'), IdeaKind.meet),
  Idea('praise', CoachMood.thumb, Say('قول لحد في الشغل إن شغله حلو', 'Tell someone their work is good', 'قولي لحد إن شغله حلو')),
  Idea('bedtime', CoachMood.sleepy, Say('احكي حكاية قبل النوم لحد صغير', 'Tell a little one a bedtime story')),
  Idea('early', CoachMood.sleepy, Say('نام بدري نص ساعة الليلة', 'Sleep half an hour earlier tonight', 'نامي بدري نص ساعة الليلة')),
  Idea('budget', CoachMood.money, Say('اكتب صرفت كام النهارده، من غير زعل', 'Write down what you spent today, no guilt', 'اكتبي صرفتي كام النهارده، من غير زعل')),
  Idea('route', CoachMood.walk, Say('روح من شارع عمرك ما مشيت فيه', 'Take a street you have never walked down', 'روحي من شارع عمرك ما مشيتي فيه')),
  Idea('draw', CoachMood.write, Say('ارسم أي حاجة قدامك في دقيقة', 'Draw anything in front of you in one minute', 'ارسمي أي حاجة قدامك في دقيقة')),
  Idea('stretch', CoachMood.strong, Say('افرد جسمك خمس دقايق', 'Stretch for five minutes', 'افردي جسمك خمس دقايق')),
  Idea('helphome', CoachMood.sweep, Say('اعمل شغلانة في البيت من غير ما حد يطلب', 'Do a chore at home before anyone asks', 'سيبي شغلانة النهارده لحد غيرك في البيت')),
  Idea('advice', CoachMood.listen, Say('خد رأي {who} في حاجة محيّراك', 'Ask {who} what they think about something', 'خدي رأي {who} في حاجة محيّراكي'), IdeaKind.person),
  Idea('seed', CoachMood.flower, Say('هات وردة للبيت', 'Bring a flower home', 'هاتي وردة للبيت')),
  Idea('pushups', CoachMood.strong, Say('اعمل 10 ضغط، أو 5 لو أول مرة', 'Do 10 push-ups, or 5 if it\'s your first time', 'العبي 10 سكوات، أو 5 لو أول مرة')),
  Idea('listen', CoachMood.listen, Say('اسأل {who} عن حكاية قديمة', 'Ask {who} for an old story', 'اسألي {who} عن حكاية قديمة'), IdeaKind.person),
  Idea('unread', CoachMood.oops, Say('رد على رسالة مستنياك من زمان', 'Answer a message that has waited too long', 'ردي على رسالة مستنياكي من زمان')),
  Idea('board', CoachMood.laugh, Say('ليلة ألعاب في البيت من غير موبايلات', 'A games night at home, phones away'), IdeaKind.meet),
  Idea('giveup', CoachMood.money, Say('وفّر تمن حاجة صغيرة واتصدّق بيه', 'Skip one small treat and give its price away', 'وفّري تمن حاجة صغيرة واتصدّقي بيه')),
  Idea('save', CoachMood.money, Say('شيل مبلغ صغير على جنب', 'Put a small sum aside', 'شيلي مبلغ صغير على جنب')),
  Idea('eyes', CoachMood.hush, Say('ريّح عينك: بص بعيد دقيقة كل ساعة', 'Rest your eyes: look far away a minute each hour', 'ريّحي عينك: بصي بعيد دقيقة كل ساعة')),
  Idea('proudof', CoachMood.proud, Say('افتكر حاجة عملتها وإنت فخور بيها', 'Remember something you did and are proud of', 'افتكري حاجة عملتيها وإنتي فخورة بيها')),
  Idea('visitsick', CoachMood.gift, Say('اسأل على حد تعبان', 'Check on someone who is ill', 'اسألي على حد تعبان')),
  Idea('soup', CoachMood.tea, Say('اعمل شوربة سخنة ووزّع منها', 'Make a hot soup and share it', 'اعملي شوربة سخنة ووزّعي منها')),
  Idea('quiet', CoachMood.hush, Say('عشر دقايق هدوء، ليك لوحدك', 'Ten quiet minutes, just for you', 'عشر دقايق هدوء، ليكي لوحدك')),
  Idea('plan', CoachMood.point, Say('جهّز حاجة بكرة من دلوقتي', 'Get something ready for tomorrow now', 'جهّزي حاجة بكرة من دلوقتي')),
  Idea('kids', CoachMood.jump, Say('العب مع طفل عشر دقايق بجد', 'Really play with a child for ten minutes', 'العبي مع طفل عشر دقايق بجد')),
  Idea('podcast', CoachMood.listen, Say('اسمع حاجة مفيدة وإنت في المواصلات', 'Listen to something useful on your way', 'اسمعي حاجة مفيدة وإنتي في المواصلات')),
  Idea('note', CoachMood.write, Say('اكتب 3 حاجات حلوة حصلت', 'Write down three good things that happened', 'اكتبي 3 حاجات حلوة حصلت')),
  Idea('tree', CoachMood.pour, Say('ازرعوا حاجة سوا', 'Plant something together'), IdeaKind.meet),
  Idea('closet', CoachMood.sweep, Say('رفّ واحد في الدولاب، وبس', 'One shelf of the wardrobe, that\'s all')),
  Idea('hands', CoachMood.clap, Say('احتفل بحاجة صغيرة خلصتها', 'Celebrate one small thing you finished', 'احتفلي بحاجة صغيرة خلصتيها')),
  Idea('childhood', CoachMood.laugh, Say('اسأل {who} كنت عامل إزاي وإنت صغير', 'Ask {who} what you were like as a child', 'اسألي {who} كنتي عاملة إزاي وإنتي صغيرة'), IdeaKind.person),
  Idea('laugh', CoachMood.laugh, Say('ابعت لحد حاجة تضحّكه', 'Send someone something to laugh at', 'ابعتي لحد حاجة تضحّكه')),
  Idea('early2', CoachMood.stretch, Say('اصحى بدري ربع ساعة لنفسك', 'Wake a quarter of an hour early, just for you', 'اصحي بدري ربع ساعة لنفسك')),
  Idea('nosugar', CoachMood.water, Say('شاي من غير سكر النهارده؟ جرّب', 'Tea without sugar today? Try it', 'شاي من غير سكر النهارده؟ جرّبي')),
  Idea('share', CoachMood.wave, Say('ابعت حاجة مفيدة قريتها لصاحبك', 'Send a friend something good you read', 'ابعتي حاجة مفيدة قريتيها لصاحبتك')),
  Idea('family', CoachMood.hug, Say('خرّج أهل بيتك خروجة صغيرة', 'Take your family on a small outing', 'اخرجوا كلكم خروجة صغيرة'), IdeaKind.meet),
  Idea('fishing', CoachMood.call, Say('كلّم {who} واسأله أكل إيه النهارده', 'Call {who} and ask what they had for lunch', 'كلّمي {who} واسألي أكلتوا إيه النهارده'), IdeaKind.person),
  Idea('frame', CoachMood.gift, Say('اطبع صورة بتحبها وعلّقها', 'Print a photo you love and hang it', 'اطبعي صورة بتحبيها وعلّقيها')),
  Idea('rest', CoachMood.tea, Say('اقعد من غير ما تعمل ولا حاجة خمس دقايق', 'Do nothing at all for five minutes', 'اقعدي من غير ما تعملي ولا حاجة خمس دقايق')),
];

/// Today's cards: the same all day, in another order tomorrow. Without a
/// relative to name, those about one stay out.
List<Idea> ideasFor(DateTime day, {required bool someone}) {
  final n = DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  final from = [for (final i in ideas) if (someone || i.kind != IdeaKind.person) i];
  // seven a day, starting where yesterday stopped
  return [for (var i = 0; i < 7; i++) from[(n * 7 + i) % from.length]];
}
