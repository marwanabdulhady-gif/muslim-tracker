import '../logic/companion.dart' show Say;
import '../logic/together.dart' show Deed;

/// Said while the coach does what was just recorded, along with the user.
const withYouLines = <String, List<Say>>{
  'prayer': [Say('تقبّل الله{n}.', 'May Allah accept it{n}.')],
  'quran': [Say('بقرا معاك{n}. تقبّل الله.', 'I am reading with you{n}. May Allah accept it.', 'بقرا معاكِ{n}. تقبّل الله.')],
  'water': [
    Say('في صحتك{n}! شربت معاك.', 'To your health{n}! I had one with you.', 'في صحتك{n}! شربت معاكِ.'),
    Say('وأنا كمان كنت عطشان.', 'I was thirsty too.', 'وأنا كمان كنت عطشانة.'),
    Say('كوباية ليك وكوباية ليّا.', 'One for you, one for me.', 'كوباية ليكِ وكوباية ليّا.'),
  ],
  'iftar': [
    Say('بالهنا والشفا{n}. فطرت معاك.', 'Enjoy it{n}. I broke my fast with you.', 'بالهنا والشفا{n}. فطرت معاكِ.'),
    Say('وأنا كمان بدأت بتمرة.', 'I started with a date too.'),
  ],
  'fitness': [
    Say('يلا{n}، بتحرك معاك!', 'Come on{n}, I am moving with you!', 'يلا{n}، بتحرك معاكِ!'),
    Say('استنّاني، جاي معاك!', 'Wait for me, I am coming!', 'استنّيني، جاية معاكِ!'),
  ],
  'parents': [
    Say('سلّملي عليهم{n}.', 'Say hello from me{n}.', 'سلّميلي عليهم{n}.'),
    Say('وأنا كمان هكلّم أهلي.', 'I will call my family too.'),
  ],
  'knowledge': [
    Say('بقرا معاك{n}.', 'I am reading with you{n}.', 'بقرا معاكِ{n}.'),
    Say('وأنا كمان اتعلمت حاجة.', 'I learned something too.'),
  ],
  'household': [
    Say('وأنا بكنس معاك{n}.', 'And I am sweeping with you{n}.', 'وأنا بكنس معاكِ{n}.'),
    Say('إيدي على إيدك، والبيت بيلمع.', 'Many hands, and the house shines.'),
  ],
  'tasks': [
    Say('كتبتها معاك{n}. اللي بعده؟', 'I wrote it down with you{n}. What is next?', 'كتبتها معاكِ{n}. اللي بعده؟'),
    Say('شطبناها سوا!', 'We crossed it off together!'),
  ],
  'habits': [
    Say('وأنا كمان بعملها معاك{n}.', 'I am doing it with you{n}.', 'وأنا كمان بعملها معاكِ{n}.'),
    Say('سوا أحلى{n}.', 'It is better together{n}.'),
  ],
};

/// The words of doing something together: [ask] on the button, [call] when the
/// coach comes to invite, [title] and [line] while it's being done, [done] on
/// the button that ends it.
class DeedWords {
  final Say ask, call, title, line, done;
  const DeedWords({required this.ask, required this.call, required this.title, required this.line, this.done = const Say('خلّصنا', 'We are done')});
}

const deedWords = <Deed, DeedWords>{
  Deed.prayer: DeedWords(
    ask: Say('نصلّي سوا', 'Pray with me'),
    call: Say('يلا نصلّي سوا{n}؟', 'Shall we pray{n}?'),
    title: Say('حط الموبايل{n}، وأنا بصلّي جنبك.', 'Put the phone down{n}. I am praying beside you.', 'حطي الموبايل{n}، وأنا بصلّي جنبك.'),
    line: Say('خد وقتك. لما تخلّص، أنا هنا.', 'Take your time. I will be here after.', 'خدي وقتك. لما تخلّصي، أنا هنا.'),
    done: Say('صلّيت الحمد لله', 'I prayed'),
  ),
  Deed.quran: DeedWords(
    ask: Say('نقرا سوا', 'Read with me'),
    call: Say('افتح مصحفك ونقرا سوا{n}؟', 'Shall we read Quran together{n}?', 'افتحي مصحفك ونقرا سوا{n}؟'),
    title: Say('افتح مصحفك{n}، وأنا بقرا معاك.', 'Open your mushaf{n}. I am reading with you.', 'افتحي مصحفك{n}، وأنا بقرا معاكِ.'),
    line: Say('على مهلك، آية آية.', 'Slowly, one verse at a time.'),
  ),
  Deed.task: DeedWords(
    ask: Say('نشتغل سوا', 'Work with me'),
    call: Say('نقعد نخلّصها سوا{n}؟', 'Shall we sit and finish it{n}?'),
    title: Say('أنا بشتغل جنبك{n}، وساكت.', 'I am working beside you{n}, quietly.', 'أنا بشتغل جنبك{n}، وساكتة.'),
    line: Say('ابدأ بأول خطوة بس.', 'Just start with the first step.', 'ابدئي بأول خطوة بس.'),
    done: Say('خلّصناها', 'We finished it'),
  ),
  Deed.sport: DeedWords(
    ask: Say('نتحرك سوا', 'Move with me'),
    call: Say('يلا نتحرك سوا{n}!', 'Come on, let us move{n}!'),
    title: Say('يلا{n}، بتحرك معاك!', 'Come on{n}, I am moving with you!', 'يلا{n}، بتحرك معاكِ!'),
    line: Say('على قدّك، وأنا هكتب الدقايق.', 'At your own pace. I will write down the minutes.'),
  ),
  Deed.reading: DeedWords(
    ask: Say('نقرا سوا', 'Read with me'),
    call: Say('نقرا صفحة سوا{n}؟', 'Shall we read a page{n}?'),
    title: Say('افتح كتابك{n}، وأنا بقرا جنبك.', 'Open your book{n}. I am reading beside you.', 'افتحي كتابك{n}، وأنا بقرا جنبك.'),
    line: Say('ولما نخلّص، احكيلي قريت إيه.', 'Tell me about it after.', 'ولما نخلّص، احكيلي قريتِ إيه.'),
  ),
  Deed.iftar: DeedWords(
    ask: Say('نفطر سوا', 'Break the fast with me'),
    call: Say('تمرة ومية سوا{n}؟', 'A date and water together{n}?'),
    title: Say('بالهنا والشفا{n}!', 'Enjoy it{n}!'),
    line: Say('على مهلك.', 'Slowly.'),
  ),
  Deed.water: DeedWords(
    ask: Say('نشرب سوا', 'Drink with me'),
    call: Say('كوباية مية سوا{n}؟', 'A glass of water together{n}?'),
    title: Say('في صحتك{n}!', 'To your health{n}!'),
    line: Say('كل كوباية بتكبّر الزرعة ورقة.', 'Every glass grows the plant a leaf.'),
  ),
};
