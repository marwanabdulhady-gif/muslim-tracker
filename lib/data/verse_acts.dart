import '../logic/companion.dart' show Say;

/// Two small things to do with each verse of the day, by "surah:ayah". The
/// user can also write their own. Said in the first person, as they'd say it.
const verseActs = <String, List<Say>>{
  '2:286': [Say('أعمل اللي أقدر عليه، وأسيب الباقي', 'Do what I can, and leave the rest'), Say('أشيل حاجة زيادة من يومي', 'Take one extra thing off my day')],
  '94:5': [Say('أكتب حاجة صعبة عدّت قبل كده', 'Write down something hard that passed'), Say('أطمّن حد شايل هم', 'Comfort someone who is worried')],
  '13:28': [Say('أذكر ربنا خمس دقايق من غير موبايل', 'Remember Allah for five minutes, phone away'), Say('أذكر ربنا في الطريق', 'Remember Allah on my way')],
  '17:53': [Say('أقول كلمة حلوة لحد في البيت', 'Say a kind word to someone at home'), Say('أأجّل الرد لو اتعصّبت', 'Wait before I answer if I get angry')],
  '65:2': [Say('أسيب حاجة قلبي مش مطمّن لها', 'Leave something my heart is uneasy about'), Say('أدعي بحاجة واقفة معايا', 'Pray about something I am stuck on')],
  '2:152': [Say('أحمد ربنا على تلات حاجات', 'Thank Allah for three things'), Say('أذكر ربنا قبل ما أبدأ الشغل', 'Remember Allah before I start work')],
  '65:3': [Say('أعمل اللي عليّا، وأسيب النتيجة لربنا', 'Do my part, and leave the outcome to Allah'), Say('أبطّل أفكّر في حاجة مش في إيدي', 'Stop dwelling on what is out of my hands')],
  '12:86': [Say('أحكي لربنا اللي في قلبي الليلة', 'Tell Allah what is in my heart tonight'), Say('أدعي لحد مهموم', 'Pray for someone who is troubled')],
  '20:114': [Say('أقرا صفحة من كتاب', 'Read a page of a book'), Say('أسأل عن حاجة مش فاهمها', 'Ask about something I do not understand', 'أسأل عن حاجة مش فاهماها')],
  '2:45': [Say('أدعي قبل أصعب حاجة في يومي', 'Pray before the hardest thing in my day'), Say('أصبر على حاجة بتضايقني', 'Be patient with something that bothers me')],
  '3:139': [Say('أرجع لحاجة كنت سبتها', 'Go back to something I had left'), Say('أشجّع حد محبط', 'Encourage someone who is down')],
  '14:7': [Say('أكتب تلات نِعَم', 'Write down three blessings'), Say('أشكر حد عمل لي خير', 'Thank someone who did me good')],
  '29:69': [Say('أعمل حاجة لله كنت بأجّلها', 'Do something for Allah that I kept putting off'), Say('أقاوم حاجة واحدة بتشدّني', 'Resist one thing that pulls me')],
  '40:60': [Say('أدعي بحاجة نفسي فيها', 'Pray for something I long for'), Say('أدعي لحد من غير ما يعرف', 'Pray for someone without them knowing')],
  '3:134': [Say('أسامح حد على حاجة صغيرة', 'Forgive someone a small thing'), Say('أكتم غيظي مرة', 'Hold back my anger once')],
  '16:97': [Say('أعمل خير صغير ومحدش يعرف', 'Do a small good that no one knows of'), Say('أساعد حد في البيت', 'Help someone at home')],
  '49:10': [Say('أصالح حد زعلان مني', 'Make up with someone who is upset with me'), Say('أسأل على صاحب غايب', 'Ask after a friend I have not seen', 'أسأل على صاحبة غايبة')],
  '8:46': [Say('أعدّي خناقة صغيرة', 'Let a small argument go'), Say('أسمع للآخر قبل ما أرد', 'Listen to the end before I answer')],
  '33:41': [Say('أقول أذكار النهارده كلها', "Say all of today's adhkar"), Say('أذكر ربنا وأنا بعمل شغل البيت', 'Remember Allah while I do the housework')],
  '57:4': [Say('أفتكر إن ربنا معايا قبل ما أرد', 'Remember Allah is with me before I answer'), Say('أعمل حاجة كويسة وأنا لوحدي', 'Do something good while I am alone')],
  '2:186': [Say('أدعي دلوقتي بكلامي', 'Pray right now, in my own words'), Say('أقعد دقيقتين أكلّم ربنا', 'Sit two minutes and talk to Allah')],
  '39:53': [Say('أستغفر على مهلي', 'Ask forgiveness, slowly'), Say('أبدأ من جديد في حاجة وقفت', 'Begin again with something that stopped')],
};
