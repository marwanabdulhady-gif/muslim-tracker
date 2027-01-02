import '../logic/companion.dart' show Say;

/// What the coach writes under the user's words on the day's page.
const acceptedTalk = [
  Say('تقبّل الله{n}.', 'May Allah accept it{n}.'),
  Say('تقبّل الله منك{n}. كتبتها.', 'May Allah accept it from you{n}. It is on the page.', 'تقبّل الله منكِ{n}. كتبتها.'),
];
const lowLines = [
  Say('سلامتك{n}. ارتاح شوية، وأنا جنبك.', 'Take it easy{n}. Rest a little, I am right here.', 'سلامتك{n}. ارتاحي شوية، وأنا جنبك.'),
  Say('حاسس بيك{n}. احكيلي أكتر لو حابب.', 'I hear you{n}. Tell me more if you like.', 'حاسة بيكِ{n}. احكيلي أكتر لو حابة.'),
  Say('يوم وهيعدّي{n}. مش لازم تعمل كل حاجة النهارده.', 'This day will pass{n}. You do not have to do it all today.', 'يوم وهيعدّي{n}. مش لازم تعملي كل حاجة النهارده.'),
];
const gladLines = [
  Say('فرّحتني{n}! ربنا يديمها.', 'That made me happy{n}! May it last.', 'فرّحتيني{n}! ربنا يديمها.'),
  Say('يا سلام{n}! إيه اللي حصل؟', 'How lovely{n}! What happened?'),
];
const waterTalk = Say('بالهنا والشفا{n}.', 'To your health{n}.');
const sportTalk = Say('عاش{n}! كتبتها.', 'Well done{n}! It is on the page.', 'عاش{n}! كتبتها.');
const todoTalk = Say('حطيتها في مهامك{n}.', 'I put it with your tasks{n}.', 'حطيتها في مهامك{n}.');
const missedLine = Say('ولا يهمك{n}، لسه في وقت تقوم لها.', 'It is all right{n}, you can still get up for it.', 'ولا يهمك{n}، لسه في وقت تقومي لها.');
const writtenLines = [
  Say('كتبتها{n}.', 'It is on the page{n}.'),
  Say('تمام{n}، اتسجّلت.', 'Done{n}, it is written down.'),
];
const keptLines = [
  Say('كتبتها في خواطر النهارده{n}.', 'I kept it in today\u2019s thoughts{n}.'),
  Say('سامعك{n}. كتبتها في خواطرك.', 'I am listening{n}. It is in your thoughts.', 'سامعاكِ{n}. كتبتها في خواطرك.'),
];
const askCoachLine = Say('سؤال حلو{n}. تعالى نتكلم فيه.', 'Good question{n}. Let us talk about it.', 'سؤال حلو{n}. تعالي نتكلم فيه.');
const graveLine = Say(
  'أنا سامعك{n}، ومهم أوي إنك ماتبقاش لوحدك دلوقتي. كلّم حد بتثق فيه حالًا، ولو حاسس إنك في خطر اتصل بالطوارئ في بلدك. حياتك غالية.',
  'I hear you{n}, and it matters that you are not alone right now. Call someone you trust, and if you feel in danger, call your local emergency number. Your life is precious.',
  'أنا سامعاكِ{n}، ومهم أوي إنك ماتبقيش لوحدك دلوقتي. كلّمي حد بتثقي فيه حالًا، ولو حاسة إنك في خطر اتصلي بالطوارئ في بلدك. حياتك غالية.',
);
