/// A verse or a hadith the coach encourages with when something is still open.
class Encouragement {
  final String id, text, sourceAr, sourceEn;
  final bool quran; // shown with the Quran's own letters

  /// 'prayer', 'quran' or 'azkar'; 'warning' for a prayer put off again and again.
  final String about;
  final List<String> only; // for these prayers; empty = any
  const Encouragement(this.id, this.text, {required this.about, this.quran = false, this.only = const [], required this.sourceAr, required this.sourceEn});

  String source(String lang) => lang == 'ar' ? sourceAr : sourceEn;
}

/// The coach begins with hope; the warnings are only for a prayer put off again
/// and again, and never for what isn't obligatory. The words were cut by a script from published texts:
/// the Quran in the Uthmani script (Hafs), and al-Bukhari and Muslim in
/// sunnah.com's numbering, so all the hadiths are sahih. Don't retype them by
/// hand and don't let a model write new ones.
const encouragements = <Encouragement>[
  Encouragement('hafizu',
      'حَـٰفِظُوا۟ عَلَى ٱلصَّلَوَٰتِ وَٱلصَّلَوٰةِ ٱلۡوُسۡطَىٰ',
      about: 'prayer', quran: true, sourceAr: 'البقرة 238', sourceEn: 'Quran 2:238'),
  Encouragement('mawqut',
      'إِنَّ ٱلصَّلَوٰةَ كَانَتۡ عَلَى ٱلۡمُؤۡمِنِینَ كِتَـٰبࣰا مَّوۡقُوتࣰا',
      about: 'prayer', quran: true, sourceAr: 'من الآية 103، النساء', sourceEn: 'From Quran 4:103'),
  Encouragement('tanha',
      'إِنَّ ٱلصَّلَوٰةَ تَنۡهَىٰ عَنِ ٱلۡفَحۡشَاۤءِ وَٱلۡمُنكَرِ',
      about: 'prayer', quran: true, sourceAr: 'من الآية 45، العنكبوت', sourceEn: 'From Quran 29:45'),
  Encouragement('aflaha',
      'قَدۡ أَفۡلَحَ مَن تَزَكَّىٰ ۝ وَذَكَرَ ٱسۡمَ رَبِّهِۦ فَصَلَّىٰ',
      about: 'prayer', quran: true, sourceAr: 'الأعلى 14-15', sourceEn: 'Quran 87:14-15'),
  Encouragement('on_time',
      'سَأَلْتُ النَّبِيَّ صلى الله عليه وسلم أَىُّ الْعَمَلِ أَحَبُّ إِلَى اللَّهِ قَالَ الصَّلاَةُ عَلَى وَقْتِهَا',
      about: 'prayer', sourceAr: 'رواه البخاري 527', sourceEn: 'Al-Bukhari 527'),
  Encouragement('river',
      'أَرَأَيْتُمْ لَوْ أَنَّ نَهَرًا بِبَابِ أَحَدِكُمْ، يَغْتَسِلُ فِيهِ كُلَّ يَوْمٍ خَمْسًا، مَا تَقُولُ ذَلِكَ يُبْقِي مِنْ دَرَنِهِ. قَالُوا لاَ يُبْقِي مِنْ دَرَنِهِ شَيْئًا. قَالَ فَذَلِكَ مِثْلُ الصَّلَوَاتِ الْخَمْسِ، يَمْحُو اللَّهُ بِهَا الْخَطَايَا',
      about: 'prayer', sourceAr: 'رواه البخاري 528', sourceEn: 'Al-Bukhari 528'),
  Encouragement('bardayn',
      'مَنْ صَلَّى الْبَرْدَيْنِ دَخَلَ الْجَنَّةَ',
      about: 'prayer', only: ['fajr', 'asr'], sourceAr: 'رواه البخاري 574. البردان: الفجر والعصر', sourceEn: 'Al-Bukhari 574. The two cool prayers: Fajr and Asr'),
  Encouragement('isha_group',
      'مَنْ صَلَّى الْعِشَاءَ فِي جَمَاعَةٍ فَكَأَنَّمَا قَامَ نِصْفَ اللَّيْلِ',
      about: 'prayer', only: ['isha'], sourceAr: 'رواه مسلم 656', sourceEn: 'Muslim 656'),
  Encouragement('maun',
      'فَوَیۡلࣱ لِّلۡمُصَلِّینَ ۝ ٱلَّذِینَ هُمۡ عَن صَلَاتِهِمۡ سَاهُونَ',
      about: 'warning', quran: true, sourceAr: 'الماعون 4-5', sourceEn: 'Quran 107:4-5'),
  Encouragement('ghayy',
      'فَخَلَفَ مِنۢ بَعۡدِهِمۡ خَلۡفٌ أَضَاعُوا۟ ٱلصَّلَوٰةَ وَٱتَّبَعُوا۟ ٱلشَّهَوَٰتِۖ فَسَوۡفَ یَلۡقَوۡنَ غَیًّا',
      about: 'warning', quran: true, sourceAr: 'مريم 59', sourceEn: 'Quran 19:59'),
  Encouragement('saqar',
      'مَا سَلَكَكُمۡ فِی سَقَرَ ۝ قَالُوا۟ لَمۡ نَكُ مِنَ ٱلۡمُصَلِّینَ',
      about: 'warning', quran: true, sourceAr: 'المدثر 42-43', sourceEn: 'Quran 74:42-43'),
  Encouragement('asr_lost',
      'الَّذِي تَفُوتُهُ صَلاَةُ الْعَصْرِ كَأَنَّمَا وُتِرَ أَهْلَهُ وَمَالَهُ',
      about: 'warning', only: ['asr'], sourceAr: 'رواه البخاري 552', sourceEn: 'Al-Bukhari 552'),
  Encouragement('heaviest',
      'إِنَّ أَثْقَلَ صَلاَةٍ عَلَى الْمُنَافِقِينَ صَلاَةُ الْعِشَاءِ وَصَلاَةُ الْفَجْرِ وَلَوْ يَعْلَمُونَ مَا فِيهِمَا لأَتَوْهُمَا وَلَوْ حَبْوًا',
      about: 'warning', only: ['fajr', 'isha'], sourceAr: 'رواه مسلم 651', sourceEn: 'Muslim 651'),
  Encouragement('aqwam',
      'إِنَّ هَـٰذَا ٱلۡقُرۡءَانَ یَهۡدِی لِلَّتِی هِیَ أَقۡوَمُ',
      about: 'quran', quran: true, sourceAr: 'من الآية 9، الإسراء', sourceEn: 'From Quran 17:9'),
  Encouragement('tayassar',
      'فَٱقۡرَءُوا۟ مَا تَیَسَّرَ مِنَ ٱلۡقُرۡءَانِ',
      about: 'quran', quran: true, sourceAr: 'من الآية 20، المزمل', sourceEn: 'From Quran 73:20'),
  Encouragement('intercede',
      'اقْرَءُوا الْقُرْآنَ فَإِنَّهُ يَأْتِي يَوْمَ الْقِيَامَةِ شَفِيعًا لأَصْحَابِهِ',
      about: 'quran', sourceAr: 'رواه مسلم 804', sourceEn: 'Muslim 804'),
  Encouragement('best_of_you',
      'خَيْرُكُمْ مَنْ تَعَلَّمَ الْقُرْآنَ وَعَلَّمَهُ',
      about: 'quran', sourceAr: 'رواه البخاري 5027', sourceEn: 'Al-Bukhari 5027'),
  Encouragement('hearts',
      'أَلَا بِذِكۡرِ ٱللَّهِ تَطۡمَئِنُّ ٱلۡقُلُوبُ',
      about: 'azkar', quran: true, sourceAr: 'من الآية 28، الرعد', sourceEn: 'From Quran 13:28'),
  Encouragement('remember_much',
      'یَـٰۤأَیُّهَا ٱلَّذِینَ ءَامَنُوا۟ ٱذۡكُرُوا۟ ٱللَّهَ ذِكۡرࣰا كَثِیرࣰا ۝ وَسَبِّحُوهُ بُكۡرَةࣰ وَأَصِیلًا',
      about: 'azkar', quran: true, sourceAr: 'الأحزاب 41-42', sourceEn: 'Quran 33:41-42'),
  Encouragement('two_words',
      'كَلِمَتَانِ خَفِيفَتَانِ عَلَى اللِّسَانِ، ثَقِيلَتَانِ فِي الْمِيزَانِ، حَبِيبَتَانِ إِلَى الرَّحْمَنِ، سُبْحَانَ اللَّهِ الْعَظِيمِ، سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      about: 'azkar', sourceAr: 'رواه البخاري 6406', sourceEn: 'Al-Bukhari 6406'),
  Encouragement('sun',
      'لأَنْ أَقُولَ سُبْحَانَ اللَّهِ وَالْحَمْدُ لِلَّهِ وَلاَ إِلَهَ إِلاَّ اللَّهُ وَاللَّهُ أَكْبَرُ أَحَبُّ إِلَىَّ مِمَّا طَلَعَتْ عَلَيْهِ الشَّمْسُ',
      about: 'azkar', sourceAr: 'رواه مسلم 2695', sourceEn: 'Muslim 2695'),
];
