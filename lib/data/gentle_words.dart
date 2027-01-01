/// A verse or a hadith, word for word as its published text has it. Never
/// retype these, and never have them read aloud by the coach's own voice.
class Quote {
  final String text, meaning, from, fromEn;
  final bool quran;
  const Quote(this.text, this.meaning, this.from, this.fromEn, {this.quran = false});

  String source(String lang) => lang == 'ar' ? from : fromEn;
}

/// For her care corner.
const bodyRight = Quote('فَإِنَّ لِجَسَدِكَ عَلَيْكَ حَقًّا', 'Your body has a right over you.', 'رواه البخاري 1975', 'al-Bukhari 1975');

/// Said by the Prophet ﷺ often: what holds people back, all named in one dua.
const heldBackDua = Quote('اللَّهُمَّ إِنِّي أَعُوذُ بِكَ مِنَ الْهَمِّ وَالْحَزَنِ، وَالْعَجْزِ وَالْكَسَلِ، وَالْجُبْنِ وَالْبُخْلِ، وَضَلَعِ الدَّيْنِ، وَغَلَبَةِ الرِّجَالِ',
    'O God, I seek refuge in You from worry and grief, from incapacity and laziness, from cowardice and miserliness, from the weight of debt and from being overpowered by people.', 'رواه البخاري 6369', 'al-Bukhari 6369');

/// For whoever slept through what they read at night.
const nightQuran = Quote('مَنْ نَامَ عَنْ حِزْبِهِ أَوْ عَنْ شَىْءٍ مِنْهُ فَقَرَأَهُ فِيمَا بَيْنَ صَلاَةِ الْفَجْرِ وَصَلاَةِ الظُّهْرِ كُتِبَ لَهُ كَأَنَّمَا قَرَأَهُ مِنَ اللَّيْلِ',
    'Whoever sleeps through his portion, or part of it, and reads it between the Fajr and the Dhuhr prayer, it is written for him as if he had read it at night.', 'رواه مسلم 747', 'Muslim 747');

const nightPrayer = Quote('كَانَ إِذَا فَاتَتْهُ الصَّلاَةُ مِنَ اللَّيْلِ مِنْ وَجَعٍ أَوْ غَيْرِهِ صَلَّى مِنَ النَّهَارِ ثِنْتَىْ عَشْرَةَ رَكْعَةً',
    'When he missed the night prayer, from pain or something else, he prayed twelve rak‘ahs in the day.', 'عن النبي صلى الله عليه وسلم، رواه مسلم 746', 'About the Prophet, peace be upon him, Muslim 746');

/// For anger. The wudu narration isn't here: its chain is weak.
const angerWord = Quote('إِنِّي لأَعْلَمُ كَلِمَةً لَوْ قَالَهَا لَذَهَبَ عَنْهُ مَا يَجِدُ لَوْ قَالَ أَعُوذُ بِاللَّهِ مِنَ الشَّيْطَانِ الرَّجِيمِ',
    'I know a word that, if he said it, what he feels would leave him: if he said, I seek refuge in God from the accursed Satan.', 'رواه البخاري 6115', 'al-Bukhari 6115');

const angerSit = Quote('إِذَا غَضِبَ أَحَدُكُمْ وَهُوَ قَائِمٌ فَلْيَجْلِسْ فَإِنْ ذَهَبَ عَنْهُ الْغَضَبُ وَإِلاَّ فَلْيَضْطَجِعْ',
    'If one of you is angry while standing, let him sit. If the anger leaves him, good; otherwise let him lie down.', 'رواه أبو داود 4782، صحيح', 'Abu Dawud 4782, sahih');

const hijabWords = [
  Quote('وَلِبَاسُ ٱلتَّقۡوَىٰ ذَٰلِكَ خَيۡرٞ', 'The clothing of mindfulness of God, that is best.', 'الأعراف 26', 'Quran 7:26', quran: true),
  Quote('الْحَيَاءُ لاَ يَأْتِي إِلاَّ بِخَيْرٍ', 'Modesty brings nothing but good.', 'رواه البخاري 6117', 'al-Bukhari 6117'),
  Quote('ذَٰلِكَ أَدۡنَىٰٓ أَن يُعۡرَفۡنَ فَلَا يُؤۡذَيۡنَۗ وَكَانَ ٱللَّهُ غَفُورٗا رَّحِيمٗا', 'That is closer to their being known and not harmed. And God is Forgiving, Merciful.', 'الأحزاب 59', 'Quran 33:59', quran: true),
  Quote('وَالْحَيَاءُ شُعْبَةٌ مِنَ الإِيمَانِ', 'And modesty is a branch of faith.', 'رواه مسلم 35', 'Muslim 35'),
  Quote('إِنَّ اللَّهَ جَمِيلٌ يُحِبُّ الْجَمَالَ', 'God is beautiful and loves beauty.', 'رواه مسلم 91', 'Muslim 91'),
  Quote('مَنۡ عَمِلَ صَٰلِحٗا مِّن ذَكَرٍ أَوۡ أُنثَىٰ وَهُوَ مُؤۡمِنٞ فَلَنُحۡيِيَنَّهُۥ حَيَوٰةٗ طَيِّبَةٗۖ وَلَنَجۡزِيَنَّهُمۡ أَجۡرَهُم بِأَحۡسَنِ مَا كَانُواْ يَعۡمَلُونَ', 'Whoever does good, man or woman, and believes, We will give them a good life, and reward them by the best of what they did.', 'النحل 97', 'Quran 16:97', quran: true),
];

const gazeWords = [
  Quote('قُل لِّلۡمُؤۡمِنِينَ يَغُضُّواْ مِنۡ أَبۡصَٰرِهِمۡ وَيَحۡفَظُواْ فُرُوجَهُمۡۚ ذَٰلِكَ أَزۡكَىٰ لَهُمۡ', 'Tell the believing men to lower their gaze and guard their chastity. That is purer for them.', 'النور 30', 'Quran 24:30', quran: true),
  Quote('لاَ تُتْبِعِ النَّظْرَةَ النَّظْرَةَ فَإِنَّ لَكَ الأُولَى وَلَيْسَتْ لَكَ الآخِرَةُ', 'Do not follow one look with another: the first is yours, the next is not.', 'رواه أبو داود 2149، حسن', 'Abu Dawud 2149, hasan'),
  Quote('وَأَمَّا مَنۡ خَافَ مَقَامَ رَبِّهِۦ وَنَهَى ٱلنَّفۡسَ عَنِ ٱلۡهَوَىٰ فَإِنَّ ٱلۡجَنَّةَ هِيَ ٱلۡمَأۡوَىٰ', 'As for one who feared standing before his Lord, and held himself back from desire, Paradise is home.', 'النازعات 40 و41', 'Quran 79:40-41', quran: true),
  Quote('سَأَلْتُ رَسُولَ اللَّهِ صلى الله عليه وسلم عَنْ نَظَرِ الْفُجَاءَةِ فَأَمَرَنِي أَنْ أَصْرِفَ بَصَرِي', 'I asked the Prophet, peace be upon him, about the sudden glance, and he told me to turn my eyes away.', 'رواه مسلم 2159', 'Muslim 2159'),
  Quote('وَلِمَنۡ خَافَ مَقَامَ رَبِّهِۦ جَنَّتَانِ', 'And whoever feared standing before his Lord will have two gardens.', 'الرحمن 46', 'Quran 55:46', quran: true),
  Quote('الْحَيَاءُ لاَ يَأْتِي إِلاَّ بِخَيْرٍ', 'Modesty brings nothing but good.', 'رواه البخاري 6117', 'al-Bukhari 6117'),
];

const marriageWords = [
  Quote('وَمِنۡ ءَايَٰتِهِۦٓ أَنۡ خَلَقَ لَكُم مِّنۡ أَنفُسِكُمۡ أَزۡوَٰجٗا لِّتَسۡكُنُوٓاْ إِلَيۡهَا وَجَعَلَ بَيۡنَكُم مَّوَدَّةٗ وَرَحۡمَةً', 'And of His signs is that He made for you spouses from among yourselves, to find rest in them, and put love and mercy between you.', 'الروم 21', 'Quran 30:21', quran: true),
  Quote('الدُّنْيَا مَتَاعٌ وَخَيْرُ مَتَاعِ الدُّنْيَا الْمَرْأَةُ الصَّالِحَةُ', 'This world is enjoyment, and the best of it is a good wife.', 'رواه مسلم', 'Muslim'),
  Quote('الْمَرْأَةُ إِذَا صَلَّتْ خَمْسَهَا وَصَامَتْ شَهْرَهَا وَأَحْصَنَتْ فَرْجَهَا وَأَطَاعَتْ بَعْلَهَا فَلْتَدْخُلْ مِنْ أَيِّ أَبْوَابِ الْجَنَّةِ شَاءَتْ', 'If a woman prays her five, fasts her month, guards her chastity and obeys her husband, let her enter Paradise by any gate she likes.', 'مشكاة المصابيح 3254، صححه الألباني', 'Mishkat 3254, sahih (al-Albani)'),
  Quote('هُنَّ لِبَاسٞ لَّكُمۡ وَأَنتُمۡ لِبَاسٞ لَّهُنَّ', 'They are a garment for you, and you are a garment for them.', 'البقرة 187', 'Quran 2:187', quran: true),
  Quote('هَذِهِ خَدِيجَةُ قَدْ أَتَتْ مَعَهَا إِنَاءٌ فِيهِ إِدَامٌ أَوْ طَعَامٌ أَوْ شَرَابٌ، فَإِذَا هِيَ أَتَتْكَ فَاقْرَأْ عَلَيْهَا السَّلاَمَ مِنْ رَبِّهَا وَمِنِّي، وَبَشِّرْهَا بِبَيْتٍ فِي الْجَنَّةِ', 'Here is Khadija, coming with a dish of food or drink. When she reaches you, greet her from her Lord and from me, and give her glad tidings of a house in Paradise.', 'رواه البخاري 3820', 'al-Bukhari 3820'),
  Quote('خَيْرُكُمْ خَيْرُكُمْ لأَهْلِهِ وَأَنَا خَيْرُكُمْ لأَهْلِي', 'The best of you is the best to their family, and I am the best of you to mine.', 'رواه ابن ماجه 1977، صحيح', 'Ibn Majah 1977, sahih'),
  Quote('رَبَّنَا هَبۡ لَنَا مِنۡ أَزۡوَٰجِنَا وَذُرِّيَّـٰتِنَا قُرَّةَ أَعۡيُنٖ وَٱجۡعَلۡنَا لِلۡمُتَّقِينَ إِمَامًا', 'Our Lord, grant us joy in our spouses and children, and make us a model for the mindful.', 'الفرقان 74', 'Quran 25:74', quran: true),
  Quote('وَالْمَرْأَةُ رَاعِيَةٌ عَلَى بَيْتِ زَوْجِهَا وَوَلَدِهِ', 'And a woman is a guardian of her husband\'s home and children.', 'رواه البخاري 5200', 'al-Bukhari 5200'),
];

const intentionWords = [
  Quote('إِنَّمَا الْأَعْمَالُ بِالنِّيَّاتِ، وَإِنَّمَا لِكُلِّ امْرِئٍ مَا نَوَى', 'Actions are only by intentions, and each person has what they intended.', 'رواه البخاري 1', 'al-Bukhari 1'),
];

/// One with each tree planted for a finished small step.
const stepWords = [
  Quote('أَحَبُّ الأعمالِ إلى اللهِ أدْومُها وإن قَلَّ', 'The deeds most loved by God are the most constant, even if they are small.', 'صحيح الجامع 163', 'Sahih al-Jami 163'),
  Quote('فَمَن يَعۡمَلۡ مِثۡقَالَ ذَرَّةٍ خَيۡرٗا يَرَهُۥ', "Whoever does an atom's weight of good will see it.", 'الزلزلة 7', 'Quran 99:7', quran: true),
  Quote('ما مِن مُسلِمٍ يَغرِسُ غَرسًا، أو يَزرَعُ زَرعًا، فيَأكُلُ منه طَيرٌ أو إنسانٌ أو بَهيمةٌ إلَّا كان له به صَدَقةٌ', 'No Muslim plants a tree or sows a crop, and a bird, a person or an animal eats from it, but it is charity for them.', 'رواه البخاري 2320', 'al-Bukhari 2320'),
  Quote('أَنِّي لَآ أُضِيعُ عَمَلَ عَٰمِلٖ مِّنكُم مِّن ذَكَرٍ أَوۡ أُنثَىٰ', 'I do not let the work of any of you be lost, man or woman.', 'آل عمران 195', 'Quran 3:195', quran: true),
  Quote('إِنَّا لَا نُضِيعُ أَجۡرَ مَنۡ أَحۡسَنَ عَمَلًا', 'We do not let the reward of those who do good be lost.', 'الكهف 30', 'Quran 18:30', quran: true),
];
