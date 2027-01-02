import 'package:flutter/foundation.dart' show kDebugMode;

import '../logic/companion.dart' show Say;
import 'quran/quran_text.dart' show QuranText;

/// Every verse and hadith added with the revelation line, the doors, the
/// waking dua and the home corner is kept in this one file, with where it is
/// from and whether someone qualified has [Word.reviewed] it. Until then it
/// shows only in test builds (and while developing), never in a public one.
///
/// To let one out: check it, then set its `reviewed: true`.
bool showsUnreviewed = kDebugMode || const String.fromEnvironment('TEST_BUILD') != '';

/// Words of revelation: a part of an ayah, taken from the Quran's own text in
/// the app, or a hadith or a dua with its source.
class Word {
  final int surah, ayah; // 0 when it isn't from the Quran's text
  final int from; // the first and last word of the part, counted from 0
  final int? to;
  final int? lineFrom, lineTo; // the few of them shown while it's closed
  final String text, line; // a hadith's words, and the few shown closed
  final String meaning; // for who reads in English
  final String source, sourceEn;
  final bool reviewed;

  const Word.verse(this.surah, this.ayah, this.from, this.to, {required this.meaning, this.lineFrom, this.lineTo, this.source = '', this.sourceEn = '', this.reviewed = false})
      : text = '',
        line = '';
  const Word.said(this.text, {required this.meaning, required this.source, required this.sourceEn, this.line = '', this.reviewed = false})
      : surah = 0,
        ayah = 0,
        from = 0,
        to = null,
        lineFrom = null,
        lineTo = null;

  bool get isVerse => surah > 0;
  bool get shows => reviewed || showsUnreviewed;

  static String _cut(String ayah, int from, int? to) => ayah.split(RegExp(r'\s+')).sublist(from, to == null ? null : to + 1).join(' ');

  /// The words themselves, letter for letter as the app's Quran has them.
  String words(QuranText q) => isVerse ? _cut(q.ayah(surah, ayah), from, to) : text;

  /// The few that fit on one line.
  String short(QuranText q) => isVerse ? _cut(q.ayah(surah, ayah), lineFrom ?? from, lineTo ?? to) : (line.isEmpty ? text : line);

  /// Written between the marks that suit it.
  String marked(String words) => isVerse ? '\uFD3F $words \uFD3E' : '«$words»';
}

/// A word for a page, with one small step that comes out of it.
class PageWord {
  final Word word;
  final Say step;
  const PageWord(this.word, this.step);
}

/// What opens each page that had no revelation on it, by the section's id.
/// The first one leads; «كلام تاني» goes on to the next.
const pageWords = <String, List<PageWord>>{
  'prayer': [
    PageWord(
      Word.verse(4, 103, 15, 21, meaning: 'Prayer is prescribed for the believers at set times.'),
      Say('صلّي الفرض الجاي أول ما يأذّن.', 'Pray the next prayer as soon as its time comes in.'),
    ),
    PageWord(
      Word.verse(20, 14, 8, 10, meaning: 'And keep up the prayer, to remember Me.'),
      Say('اقعد دقيقتين بعد الصلاة تذكر ربنا.', 'Sit two minutes after the prayer and remember Allah.', 'اقعدي دقيقتين بعد الصلاة تذكري ربنا.'),
    ),
  ],
  'tasks': [
    PageWord(
      Word.said('احْرِصْ عَلَى مَا يَنْفَعُكَ، وَاسْتَعِنْ بِاللهِ وَلَا تَعْجَزْ',
          line: 'احْرِصْ عَلَى مَا يَنْفَعُكَ', meaning: 'Be keen on what benefits you, seek help from Allah, and do not give up.', source: 'رواه مسلم 2664', sourceEn: 'Muslim 2664'),
      Say('ابدأ أصعب مهمة بعشر دقايق بس.', 'Start the hardest task with just ten minutes.', 'ابدئي أصعب مهمة بعشر دقايق بس.'),
    ),
    PageWord(
      Word.verse(9, 105, 0, 6, lineTo: 4, meaning: 'Say: work, and Allah will see your work, and so will His Messenger and the believers.'),
      Say('خلّص حاجة واحدة بإتقان.', 'Finish one thing, and do it well.', 'خلّصي حاجة واحدة بإتقان.'),
    ),
  ],
  'habits': [
    PageWord(
      Word.said('أَحَبَّ الأَعْمَالِ أَدْوَمُهَا إِلَى اللَّهِ، وَإِنْ قَلَّ', meaning: 'The deeds most loved by Allah are the most constant, even if they are few.', source: 'رواه البخاري 6464', sourceEn: 'Al-Bukhari 6464'),
      Say('اعمل عادتك النهارده، ولو دقيقة.', 'Do your habit today, even for a minute.', 'اعملي عادتك النهارده، ولو دقيقة.'),
    ),
    PageWord(
      Word.verse(13, 11, 12, 21, meaning: 'Allah does not change what is in a people until they change what is in themselves.'),
      Say('اختار عادة واحدة بس تبدأ بيها.', 'Pick just one habit to begin with.', 'اختاري عادة واحدة بس تبدئي بيها.'),
    ),
  ],
  'money': [
    PageWord(
      Word.verse(25, 67, 0, 10, lineFrom: 3, lineTo: 6, meaning: 'When they spend they are neither wasteful nor tight, but keep a balance between the two.'),
      Say('اكتب مصاريف النهارده قبل ما تنام.', "Write down today's spending before you sleep.", 'اكتبي مصاريف النهارده قبل ما تنامي.'),
    ),
    PageWord(
      Word.verse(57, 7, 3, 7, meaning: 'And give from what He has put in your trust.'),
      Say('طلّع حاجة صغيرة لله النهارده.', 'Give something small for Allah today.', 'طلّعي حاجة صغيرة لله النهارده.'),
    ),
  ],
  'parents': [
    PageWord(
      Word.verse(17, 24, 6, 11, meaning: 'And say: my Lord, have mercy on them, as they raised me when I was small.'),
      Say('ادعي لأهلك بعد كل فرض.', 'Pray for your parents after each prayer.'),
    ),
    PageWord(
      Word.verse(31, 14, 11, 14, meaning: 'Be thankful to Me and to your parents.'),
      Say('اعمل لهم حاجة صغيرة: مكالمة، أو دعوة حلوة.', 'Do one small thing for them: a call, or a good prayer.', 'اعملي لهم حاجة صغيرة: مكالمة، أو دعوة حلوة.'),
    ),
  ],
  'family': [
    PageWord(
      Word.verse(49, 10, 0, 5, lineTo: 2, meaning: 'The believers are brothers and sisters, so make peace between them.'),
      Say('ابعت سلام لحد وحشك، أو زعلان منك.', 'Send a greeting to someone you miss, or who is upset with you.', 'ابعتي سلام لحد وحشك، أو زعلان منك.'),
    ),
    PageWord(
      Word.verse(4, 1, 23, 28, meaning: 'And be mindful of Allah, in whose name you ask one another, and of the ties of kinship.', lineFrom: 23),
      Say('اسأل على حد من قرايبك النهارده.', 'Ask after one of your relatives today.', 'اسألي على حد من قرايبك النهارده.'),
    ),
  ],
  'fitness': [
    PageWord(
      Word.said('إِنَّ لِرَبِّكَ عَلَيْكَ حَقًّا، وَلِنَفْسِكَ عَلَيْكَ حَقًّا، وَلأَهْلِكَ عَلَيْكَ حَقًّا، فَأَعْطِ كُلَّ ذِي حَقٍّ حَقَّهُ',
          line: 'وَلِنَفْسِكَ عَلَيْكَ حَقًّا', meaning: 'Your Lord has a right over you, your self has a right over you, and your family has a right over you, so give each its due.', source: 'رواه البخاري 6139', sourceEn: 'Al-Bukhari 6139'),
      Say('اتمشى عشر دقايق النهارده.', 'Walk for ten minutes today.', 'اتمشي عشر دقايق النهارده.'),
    ),
    PageWord(
      Word.verse(28, 26, 6, 11, meaning: 'The best one to hire is the strong and trustworthy.'),
      Say('خمس دقايق تمرين تقوّي جسمك.', 'Five minutes of exercise, to make your body strong.'),
    ),
  ],
  'water': [
    PageWord(
      Word.verse(7, 31, 8, 11, meaning: 'Eat and drink, but do not waste.'),
      Say('املا الكوباية على قد ما هتشرب.', 'Fill the glass only as far as you will drink.', 'املي الكوباية على قد ما هتشربي.'),
    ),
    PageWord(
      Word.verse(21, 30, 11, 16, meaning: 'And We made every living thing from water.'),
      Say('احمد ربنا بعد كل كوباية.', 'Thank Allah after every glass.', 'احمدي ربنا بعد كل كوباية.'),
    ),
  ],
  'knowledge': [
    PageWord(
      Word.verse(20, 114, 15, 18, meaning: 'And say: my Lord, increase me in knowledge.'),
      Say('اقرا صفحة واحدة، واكتب فايدة منها.', 'Read one page, and write one thing you learned.', 'اقري صفحة واحدة، واكتبي فايدة منها.'),
    ),
    PageWord(
      Word.verse(96, 1, 4, 8, meaning: 'Read, in the name of your Lord who created.'),
      Say('سمّي الله، واقرا خمس دقايق.', 'Say bismillah, and read for five minutes.', 'سمّي الله، واقري خمس دقايق.'),
    ),
  ],
  'journal': [
    PageWord(
      Word.verse(59, 18, 6, 10, meaning: 'Let each soul look to what it has sent ahead for tomorrow.'),
      Say('اكتب حاجة واحدة قدّمتها لبكرة.', 'Write one thing you did today for tomorrow.', 'اكتبي حاجة واحدة قدّمتيها لبكرة.'),
    ),
    PageWord(
      Word.verse(75, 14, 0, 4, meaning: 'Indeed, each person sees clearly into themselves.'),
      Say('اكتب سطر صريح عن يومك.', 'Write one honest line about your day.', 'اكتبي سطر صريح عن يومك.'),
    ),
  ],
  'bayti': [
    PageWord(
      Word.said('خَيْرُكُمْ خَيْرُكُمْ لأَهْلِهِ', meaning: 'The best of you is the best to their family.', source: 'رواه الترمذي 3895، صحيح', sourceEn: 'At-Tirmidhi 3895, sahih'),
      Say('قول كلمة حلوة لأهل بيتك أول ما تدخل.', 'Say a kind word to your home as you walk in.'),
    ),
    PageWord(
      Word.verse(30, 21, 10, 13, meaning: 'And He put love and mercy between you.'),
      Say('ادعي لمراتك باسمها في سجودك.', 'Pray for your wife by name in your sujud.'),
    ),
  ],
};

/// On the doors of «خفّف عنك»: first a verse, then what to say or hold on to.
const doorVerses = <String, Word>{
  'whispers': Word.verse(41, 36, 0, 6, meaning: 'If a whisper from Satan unsettles you, seek refuge in Allah.'),
  'sad': Word.verse(13, 28, 7, 11, meaning: 'Truly, in the remembrance of Allah hearts find rest.'),
  'slip': Word.verse(39, 53, 1, 11, meaning: 'O My servants who have wronged themselves, do not despair of the mercy of Allah.'),
  'worry': Word.verse(65, 3, 6, 11, meaning: 'Whoever puts their trust in Allah, He is enough for them.'),
};

const seekWord = Word.said('أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ', meaning: 'I seek refuge in Allah from the accursed Satan.', source: '', sourceEn: '');

const doorSayings = <String, Word>{
  'sad': Word.verse(21, 87, 14, 22,
      meaning: 'There is no god but You, glory be to You; I was among the wrongdoers.', source: 'دعوة ذي النون · سورة الأنبياء 87، والترمذي 3505', sourceEn: "Dhun-Nun's dua · Al-Anbiya 87, At-Tirmidhi 3505"),
  'slip': Word.said('وَأَتْبِعِ السَّيِّئَةَ الْحَسَنَةَ تَمْحُهَا', meaning: 'Follow a bad deed with a good one, and it will wipe it out.', source: 'رواه الترمذي 1987، حسن', sourceEn: 'At-Tirmidhi 1987, hasan'),
  'worry': Word.said('اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ، وَالْجُبْنِ وَالْبُخْلِ، وَضَلَعِ الدَّيْنِ، وَغَلَبَةِ الرِّجَالِ',
      meaning: 'O Allah, I seek refuge in You from worry and grief, from incapacity and laziness, from cowardice and miserliness, from the weight of debt and from being overpowered by people.',
      source: 'رواه البخاري 6369', sourceEn: 'Al-Bukhari 6369'),
};

/// The first words on waking.
const wakeWord = Word.said('الْحَمْدُ لِلَّهِ الَّذِي أَحْيَانَا بَعْدَ مَا أَمَاتَنَا وَإِلَيْهِ النُّشُورُ',
    meaning: 'Praise be to Allah, who gave us life after He had caused us to die, and to Him is the return.', source: 'رواه البخاري 6312', sourceEn: 'Al-Bukhari 6312');

/// Over the home's reading of Al-Baqarah.
const baqarahWord = Word.said('إِنَّ الشَّيْطَانَ يَنْفِرُ مِنَ الْبَيْتِ الَّذِي تُقْرَأُ فِيهِ سُورَةُ الْبَقَرَةِ',
    meaning: 'Satan flees from the house in which Surat Al-Baqarah is recited.', source: 'رواه مسلم 780', sourceEn: 'Muslim 780');

/// All of them, for whoever reviews them and for the tests.
List<(String, Word)> get allWords => [
      for (final e in pageWords.entries)
        for (final w in e.value) (e.key, w.word),
      for (final e in doorVerses.entries) ('door:${e.key}', e.value),
      ('door:whispers', seekWord),
      for (final e in doorSayings.entries) ('door:${e.key}', e.value),
      ('wake', wakeWord),
      ('baqarah', baqarahWord),
    ];
