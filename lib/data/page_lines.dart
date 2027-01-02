import '../logic/companion.dart' show Say;

/// The one line on a page that tells how to use it: shown once, then left out.
const helpLines = <String, int>{'prayer': 0};

/// What the coach says on each page when it's tapped, by the section's id (or
/// 'stats' and 'settings'). Lines take turns.
const pageLines = <String, List<Say>>{
  'quran': [
    Say('آية واحدة بتدبّر، بداية حلوة{n}.', 'One verse, read slowly, is a lovely start{n}.'),
    Say('افتح من مكان ما وقفت، وأنا معاك.', 'Open where you stopped. I am with you.', 'افتحي من مكان ما وقفتي، وأنا معاكِ.'),
  ],
  'prayer': [
    Say('كل صلاة بتسجّلها بتنوّر فانوس فوق.', 'Every prayer you record lights a lantern up there.', 'كل صلاة بتسجّليها بتنوّر فانوس فوق.'),
    Say('ربنا يتقبّل منك{n}.', 'May Allah accept from you{n}.', 'ربنا يتقبّل منكِ{n}.'),
  ],
  'tasks': [
    Say('حاجة واحدة مهمة تكفي يومك.', 'One thing that matters is enough for a day.'),
    Say('ابدأ بخمس دقايق بس{n}.', 'Start with just five minutes{n}.', 'ابدئي بخمس دقايق بس{n}.'),
  ],
  'household': [
    Say('إيدك في البيت بركة{n}.', 'What you do at home is a blessing{n}.'),
    Say('ركن واحد النهارده، والباقي بكرة.', 'One corner today, the rest tomorrow.'),
  ],
  'parents': [
    Say('مكالمة صغيرة بتفرّحهم أوي.', 'A short call makes them so happy.'),
    Say('كلّمت مين النهارده{n}؟', 'Who did you talk to today{n}?', 'كلّمتِ مين النهارده{n}؟'),
  ],
  'knowledge': [
    Say('صفحة كل يوم تخلّص كتاب.', 'A page a day finishes a book.'),
    Say('احكيلي اتعلمت إيه{n}.', 'Tell me what you learned{n}.', 'احكيلي اتعلمتِ إيه{n}.'),
  ],
  'fitness': [
    Say('يلا نتحرك سوا{n}!', 'Come on, let us move together{n}!'),
    Say('حتى المشي عشر دقايق بيفرق.', 'Even a ten-minute walk counts.'),
  ],
  'selfCare': [
    Say('خد بالك من نفسك{n}.', 'Take care of yourself{n}.', 'خدي بالك من نفسك{n}.'),
    Say('خطوة صغيرة النهارده كفاية.', 'One small step today is enough.'),
  ],
  'water': [
    Say('في صحتك{n}!', 'To your health{n}!'),
    Say('كل كوباية بتكبّر الزرعة ورقة.', 'Every glass grows the plant a leaf.'),
  ],
  'money': [
    Say('القرش اللي بيتكتب مابيضيعش.', 'Money written down does not get lost.'),
    Say('نبص بسرعة على مصاريف النهارده؟', 'A quick look at what was spent today?'),
  ],
  'habits': [
    Say('الحاجات الصغيرة هي اللي بتفضل.', 'It is the small things that last.'),
    Say('واحدة بس دلوقتي{n}؟', 'Just one now{n}?'),
  ],
  'plans': [
    Say('زرعة أو اتنين كفاية، والباقي ليه وقته.', 'One or two in hand is enough. The rest have their time.'),
    Say('خطوة صغيرة النهارده بتطلّع ورقة.', 'A small step today grows a leaf.'),
  ],
  'us': [
    Say('كلمة حلوة تكفي النهارده.', 'One kind word is enough today.'),
  ],
  'bayti': [
    Say('لقمة حلوة وكلمة أحلى، وده يكفي.', 'A kind bite and a kinder word. That is enough.'),
    Say('البيت الهادي بيبدأ بسلام.', 'A calm home begins with a greeting.'),
  ],
  'mood': [
    Say('أنا سامعك{n}، قول براحتك.', 'I am listening{n}. Take your time.', 'أنا سامعاكِ{n}، قولي براحتك.'),
    Say('أي إحساس عندك مقبول.', 'Whatever you feel is all right.'),
  ],
  'niyyah': [
    Say('النية الحلوة بتغيّر اليوم كله.', 'A good intention changes the whole day.'),
  ],
  'family': [
    Say('لمّة العيلة أحلى حاجة{n}.', 'Nothing beats family together{n}.'),
  ],
  'friends': [
    Say('الصاحب ساحب{n}، خليه يسحبك للخير.', 'A friend pulls you along{n}. Let it be toward good.'),
  ],
  'jar': [
    Say('فكرة صغيرة من كل واحد، والبيت كله يكسب.', 'A small idea from each, and the whole house gains.'),
  ],
  'gamiya': [
    Say('ونس بيكتب بس. الفلوس بينكم إنتوا.', 'Wanas only writes. The money stays between you.'),
  ],
  'journal': [
    Say('اكتب براحتك{n}، أنا مش ببص.', 'Write freely{n}. I am not looking.', 'اكتبي براحتك{n}، أنا مش ببص.'),
    Say('الصفحة دي بتاعتك لوحدك.', 'This page is only yours.', 'الصفحة دي بتاعتك لوحدك.'),
  ],
  'reflection': [
    Say('سطر واحد عن يومك، وأنا ساكت.', 'One line about your day. I will be quiet.', 'سطر واحد عن يومك، وأنا ساكتة.'),
  ],
  'moments': [
    Say('إيه أحلى لحظة النهارده{n}؟', 'What was the best moment today{n}?'),
  ],
  'voice': [
    Say('احكيلي بصوتك، أنا سامع.', 'Tell me out loud. I am listening.', 'احكيلي بصوتك، أنا سامعة.'),
  ],
  'stats': [
    Say('الأرقام دي حكايتك، مش امتحان.', 'These numbers are your story, not an exam.'),
    Say('شوف مشيت قد إيه{n}.', 'Look how far you have come{n}.', 'شوفي مشيتِ قد إيه{n}.'),
  ],
  'settings': [
    Say('ظبّطها على مزاجك{n}.', 'Set it up the way you like{n}.', 'ظبّطيها على مزاجك{n}.'),
    Say('جرّب تغيّر لبسي من هنا!', 'Try changing my clothes from here!', 'جرّبي تغيّري لبسي من هنا!'),
  ],
};

/// Said when nothing above fits the page.
const anyPageLines = [Say('أنا هنا معاك{n}.', 'I am here with you{n}.', 'أنا هنا معاكِ{n}.')];

/// The coach holds up its hand, and what it says when it's tapped then.
const highFiveAsks = [Say('كفّك{n}!', 'High five{n}!')];
const highFiveLines = [Say('أيوه كده{n}!', 'That is it{n}!')];

/// Right after something is recorded.
const recordedLines = [
  Say('عاش{n}!', 'Well done{n}!'),
  Say('جميل{n}، كمّل كده.', 'Lovely{n}, keep going.', 'جميل{n}، كمّلي كده.'),
  Say('شايفك{n}!', 'I saw that{n}!', 'شايفاكِ{n}!'),
];

/// The same for prayer, Quran and adhkar.
const acceptedLines = [Say('تقبّل الله{n}.', 'May Allah accept it{n}.')];
