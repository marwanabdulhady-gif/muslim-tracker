/// When a set of adhkar is said. The names are the keys in the day's entry.
enum AdhkarTime { morning, evening, sleep }

/// One remembrance and when to say it.
class Dhikr {
  final String id;
  final String text;
  final int times;
  final bool morning, evening, sleep;
  final bool quran; // shown with the Quran's own letters
  final String sourceAr, sourceEn;
  const Dhikr(this.id, this.text,
      {this.times = 1, this.morning = true, this.evening = true, this.sleep = false, this.quran = false, required this.sourceAr, required this.sourceEn});

  String source(String lang) => lang == 'ar' ? sourceAr : sourceEn;
}

/// A short set of the well-known morning, evening and sleep adhkar. The wording was
/// checked against published texts of the Quran and of Hisn al-Muslim; don't
/// retype it by hand.
const adhkar = <Dhikr>[
  Dhikr('kursi',
      'ٱللَّهُ لَآ إِلَٰهَ إِلَّا هُوَ ٱلۡحَيُّ ٱلۡقَيُّومُۚ لَا تَأۡخُذُهُۥ سِنَةٞ وَلَا نَوۡمٞۚ لَّهُۥ مَا فِي ٱلسَّمَٰوَٰتِ وَمَا فِي ٱلۡأَرۡضِۗ مَن ذَا ٱلَّذِي يَشۡفَعُ عِندَهُۥٓ إِلَّا بِإِذۡنِهِۦۚ يَعۡلَمُ مَا بَيۡنَ أَيۡدِيهِمۡ وَمَا خَلۡفَهُمۡۖ وَلَا يُحِيطُونَ بِشَيۡءٖ مِّنۡ عِلۡمِهِۦٓ إِلَّا بِمَا شَآءَۚ وَسِعَ كُرۡسِيُّهُ ٱلسَّمَٰوَٰتِ وَٱلۡأَرۡضَۖ وَلَا يَـُٔودُهُۥ حِفۡظُهُمَاۚ وَهُوَ ٱلۡعَلِيُّ ٱلۡعَظِيمُ',
      sleep: true, quran: true, sourceAr: 'آية الكرسي، البقرة 255', sourceEn: 'Ayat al-Kursi, 2:255'),
  Dhikr('ikhlas',
      'قُلۡ هُوَ ٱللَّهُ أَحَدٌ ۝ ٱللَّهُ ٱلصَّمَدُ ۝ لَمۡ يَلِدۡ وَلَمۡ يُولَدۡ ۝ وَلَمۡ يَكُن لَّهُۥ كُفُوًا أَحَدُۢ',
      times: 3, sleep: true, quran: true, sourceAr: 'سورة الإخلاص', sourceEn: 'Surah Al-Ikhlas'),
  Dhikr('falaq',
      'قُلۡ أَعُوذُ بِرَبِّ ٱلۡفَلَقِ ۝ مِن شَرِّ مَا خَلَقَ ۝ وَمِن شَرِّ غَاسِقٍ إِذَا وَقَبَ ۝ وَمِن شَرِّ ٱلنَّفَّـٰثَٰتِ فِي ٱلۡعُقَدِ ۝ وَمِن شَرِّ حَاسِدٍ إِذَا حَسَدَ',
      times: 3, sleep: true, quran: true, sourceAr: 'سورة الفلق', sourceEn: 'Surah Al-Falaq'),
  Dhikr('nas',
      'قُلۡ أَعُوذُ بِرَبِّ ٱلنَّاسِ ۝ مَلِكِ ٱلنَّاسِ ۝ إِلَٰهِ ٱلنَّاسِ ۝ مِن شَرِّ ٱلۡوَسۡوَاسِ ٱلۡخَنَّاسِ ۝ ٱلَّذِي يُوَسۡوِسُ فِي صُدُورِ ٱلنَّاسِ ۝ مِنَ ٱلۡجِنَّةِ وَٱلنَّاسِ',
      times: 3, sleep: true, quran: true, sourceAr: 'سورة الناس', sourceEn: 'Surah An-Nas'),
  Dhikr('mulk_am',
      'أَصْبَحْنَا وَأَصْبَحَ الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لاَ إِلَهَ إلاَّ اللَّهُ وَحْدَهُ لاَ شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَذَا الْيَوْمِ وَخَيْرَ مَا بَعْدَهُ، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَذَا الْيَوْمِ وَشَرِّ مَا بَعْدَهُ، رَبِّ أَعُوذُ بِكَ مِنَ الْكَسَلِ وَسُوءِ الْكِبَرِ، رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ',
      evening: false, sourceAr: 'رواه مسلم 2723', sourceEn: 'Muslim 2723'),
  Dhikr('mulk_pm',
      'أَمْسَيْنَا وَأَمْسَى الْمُلْكُ لِلَّهِ، وَالْحَمْدُ لِلَّهِ، لاَ إِلَهَ إلاَّ اللَّهُ وَحْدَهُ لاَ شَرِيكَ لَهُ، لَهُ الْمُلْكُ وَلَهُ الْحَمْدُ وَهُوَ عَلَى كُلِّ شَيْءٍ قَدِيرٌ، رَبِّ أَسْأَلُكَ خَيْرَ مَا فِي هَذِهِ اللَّيْلَةِ وَخَيْرَ مَا بَعْدَهَا، وَأَعُوذُ بِكَ مِنْ شَرِّ مَا فِي هَذِهِ اللَّيْلَةِ وَشَرِّ مَا بَعْدَهَا، رَبِّ أَعُوذُ بِكَ مِنَ الْكَسَلِ وَسُوءِ الْكِبَرِ، رَبِّ أَعُوذُ بِكَ مِنْ عَذَابٍ فِي النَّارِ وَعَذَابٍ فِي الْقَبْرِ',
      morning: false, sourceAr: 'رواه مسلم 2723', sourceEn: 'Muslim 2723'),
  Dhikr('bika_am',
      'اللَّهُمَّ بِكَ أَصْبَحْنَا، وَبِكَ أَمْسَيْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ وَإِلَيْكَ النُّشُورُ',
      evening: false, sourceAr: 'رواه البخاري في الأدب المفرد 1199', sourceEn: 'Al-Bukhari, Al-Adab Al-Mufrad 1199'),
  Dhikr('bika_pm',
      'اللَّهُمَّ بِكَ أَمْسَيْنَا، وَبِكَ أَصْبَحْنَا، وَبِكَ نَحْيَا، وَبِكَ نَمُوتُ، وَإِلَيْكَ الْمَصِيرُ',
      morning: false, sourceAr: 'رواه البخاري في الأدب المفرد 1199', sourceEn: 'Al-Bukhari, Al-Adab Al-Mufrad 1199'),
  Dhikr('istighfar',
      'اللَّهُمَّ أَنْتَ رَبِّي لَا إِلَهَ إِلاَّ أَنْتَ، خَلَقْتَنِي وَأَنَا عَبْدُكَ، وَأَنَا عَلَى عَهْدِكَ وَوَعْدِكَ مَا اسْتَطَعْتُ، أَعُوذُ بِكَ مِنْ شَرِّ مَا صَنَعْتُ، أَبُوءُ لَكَ بِنِعْمَتِكَ عَلَيَّ، وَأَبُوءُ بِذَنْبِي فَاغْفِرْ لِي فَإِنَّهُ لاَ يَغْفِرُ الذُّنوبَ إِلاَّ أَنْتَ',
      sourceAr: 'سيد الاستغفار، رواه البخاري 6306', sourceEn: 'The best way to ask forgiveness, Al-Bukhari 6306'),
  Dhikr('bismillah',
      'بِسْمِ اللَّهِ الَّذِي لاَ يَضُرُّ مَعَ اسْمِهِ شَيْءٌ فِي الْأَرْضِ وَلاَ فِي السّمَاءِ وَهُوَ السَّمِيعُ الْعَلِيمُ',
      times: 3, sourceAr: 'رواه أبو داود 5088 والترمذي 3388', sourceEn: 'Abu Dawud 5088, At-Tirmidhi 3388'),
  Dhikr('radeetu',
      'رَضِيتُ بِاللَّهِ رَبًّا، وَبِالْإِسْلَامِ دِينًا، وَبِمُحَمَّدٍ ﷺ نَبِيًّا',
      times: 3, sourceAr: 'رواه الترمذي 3389', sourceEn: 'At-Tirmidhi 3389'),
  Dhikr('hayy',
      'يَا حَيُّ يَا قَيُّومُ بِرَحْمَتِكَ أَسْتَغِيثُ، أَصْلِحْ لِي شَأْنِيَ كُلَّهُ وَلاَ تَكِلْنِي إِلَى نَفْسِي طَرْفَةَ عَيْنٍ',
      sourceAr: 'رواه الحاكم 1/545', sourceEn: 'Al-Hakim 1/545'),
  Dhikr('ilm',
      'اللَّهُمَّ إِنِّي أَسْأَلُكَ عِلْماً نَافِعاً، وَرِزْقاً طَيِّباً، وَعَمَلاً مُتَقَبَّلاً',
      evening: false, sourceAr: 'رواه ابن ماجه 925', sourceEn: 'Ibn Majah 925'),
  Dhikr('kalimat',
      'أَعُوذُ بِكَلِمَاتِ اللَّهِ التَّامَّاتِ مِنْ شَرِّ مَا خَلَقَ',
      times: 3, morning: false, sourceAr: 'رواه مسلم 2709', sourceEn: 'Muslim 2709'),
  Dhikr('subhan',
      'سُبْحَانَ اللَّهِ وَبِحَمْدِهِ',
      times: 100, sourceAr: 'رواه مسلم 2692', sourceEn: 'Muslim 2692'),
  Dhikr('baqarah',
      'ءَامَنَ ٱلرَّسُولُ بِمَآ أُنزِلَ إِلَيْهِ مِن رَّبِّهِۦ وَٱلْمُؤْمِنُونَ ۚ كُلٌّ ءَامَنَ بِٱللَّهِ وَمَلَٰٓئِكَتِهِۦ وَكُتُبِهِۦ وَرُسُلِهِۦ لَا نُفَرِّقُ بَيْنَ أَحَدٍۢ مِّن رُّسُلِهِۦ ۚ وَقَالُوا۟ سَمِعْنَا وَأَطَعْنَا ۖ غُفْرَانَكَ رَبَّنَا وَإِلَيْكَ ٱلْمَصِيرُ ۝ لَا يُكَلِّفُ ٱللَّهُ نَفْسًا إِلَّا وُسْعَهَا ۚ لَهَا مَا كَسَبَتْ وَعَلَيْهَا مَا ٱكْتَسَبَتْ ۗ رَبَّنَا لَا تُؤَاخِذْنَآ إِن نَّسِينَآ أَوْ أَخْطَأْنَا ۚ رَبَّنَا وَلَا تَحْمِلْ عَلَيْنَآ إِصْرًۭا كَمَا حَمَلْتَهُۥ عَلَى ٱلَّذِينَ مِن قَبْلِنَا ۚ رَبَّنَا وَلَا تُحَمِّلْنَا مَا لَا طَاقَةَ لَنَا بِهِۦ ۖ وَٱعْفُ عَنَّا وَٱغْفِرْ لَنَا وَٱرْحَمْنَآ ۚ أَنتَ مَوْلَىٰنَا فَٱنصُرْنَا عَلَى ٱلْقَوْمِ ٱلْكَٰفِرِينَ',
      morning: false, evening: false, sleep: true, quran: true, sourceAr: 'آخر آيتين من سورة البقرة 285، 286', sourceEn: 'The end of Al-Baqarah, 2:285-286'),
  Dhikr('janbi',
      'بِاسْمِكَ رَبِّي وَضَعْتُ جَنْبِي، وَبِكَ أَرْفَعُهُ، فَإِن أَمْسَكْتَ نَفْسِي فارْحَمْهَا، وَإِنْ أَرْسَلْتَهَا فَاحْفَظْهَا، بِمَا تَحْفَظُ بِهِ عِبَادَكَ الصَّالِحِينَ',
      morning: false, evening: false, sleep: true, sourceAr: 'رواه البخاري 6320 ومسلم 2714', sourceEn: 'Al-Bukhari 6320, Muslim 2714'),
  Dhikr('khalaqta',
      'اللَّهُمَّ إِنَّكَ خَلَقْتَ نَفْسِي وَأَنْتَ تَوَفَّاهَا، لَكَ مَمَاتُهَا وَمَحْياهَا، إِنْ أَحْيَيْتَهَا فَاحْفَظْهَا، وَإِنْ أَمَتَّهَا فَاغْفِرْ لَهَا. اللَّهُمَّ إِنِّي أَسْأَلُكَ العَافِيَةَ',
      morning: false, evening: false, sleep: true, sourceAr: 'رواه مسلم 2712', sourceEn: 'Muslim 2712'),
  Dhikr('qini',
      'اللَّهُمَّ قِنِي عَذَابَكَ يَوْمَ تَبْعَثُ عِبَادَكَ',
      morning: false, evening: false, sleep: true, sourceAr: 'رواه أبو داود 5045 والترمذي 3398', sourceEn: 'Abu Dawud 5045, At-Tirmidhi 3398'),
  Dhikr('atamana',
      'الحَمْدُ لِلَّهِ الَّذِي أَطْعَمَنَا وَسَقَانَا وَكَفَانَا وَآوَانَا فَكَمْ مِمَّنْ لَا كَافِيَ لَهُ وَلَا مُؤْوِي',
      morning: false, evening: false, sleep: true, sourceAr: 'رواه مسلم 2715', sourceEn: 'Muslim 2715'),
  Dhikr('tasbih',
      'سُبْحَانَ اللَّهِ',
      times: 33, morning: false, evening: false, sleep: true, sourceAr: 'رواه البخاري 6318 ومسلم 2727', sourceEn: 'Al-Bukhari 6318, Muslim 2727'),
  Dhikr('tahmid',
      'الْحَمْدُ لِلَّهِ',
      times: 33, morning: false, evening: false, sleep: true, sourceAr: 'رواه البخاري 6318 ومسلم 2727', sourceEn: 'Al-Bukhari 6318, Muslim 2727'),
  Dhikr('takbir',
      'اللَّهُ أَكْبَرُ',
      times: 34, morning: false, evening: false, sleep: true, sourceAr: 'رواه البخاري 6318 ومسلم 2727', sourceEn: 'Al-Bukhari 6318, Muslim 2727'),
  Dhikr('amutu',
      'بِاسْمِكَ اللَّهُمَّ أَمُوتُ وَأَحْيَا',
      morning: false, evening: false, sleep: true, sourceAr: 'رواه البخاري 6324', sourceEn: 'Al-Bukhari 6324'),
  Dhikr('aslamtu',
      'اللَّهُمَّ أَسْلَمْتُ نَفْسِي إِلَيْكَ، وَفَوَّضْتُ أَمْرِي إِلَيْكَ، وَوَجَّهْتُ وَجْهِي إِلَيْكَ، وَأَلْجَأْتُ ظَهْرِي إِلَيْكَ، رَغْبَةً وَرَهْبَةً إِلَيْكَ، لاَ مَلْجَأَ وَلاَ مَنْجَا مِنْكَ إِلاَّ إِلَيْكَ، آمَنْتُ بِكِتَابِكَ الَّذِي أَنْزَلْتَ، وَبِنَبِيِّكَ الَّذِي أَرْسَلْتَ',
      morning: false, evening: false, sleep: true, sourceAr: 'رواه البخاري 6313 ومسلم 2710', sourceEn: 'Al-Bukhari 6313, Muslim 2710'),
];

List<Dhikr> adhkarFor(AdhkarTime time) => [
      for (final d in adhkar)
        if (switch (time) { AdhkarTime.morning => d.morning, AdhkarTime.evening => d.evening, AdhkarTime.sleep => d.sleep }) d,
    ];
