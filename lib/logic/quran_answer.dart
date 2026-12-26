/// «الإجابة القرآنية» — curated verses by state, for reflection.
///
/// A topical index (باب), not a random draw: the user picks their
/// state and reads verses chosen for that باب. Verse text is copied
/// verbatim from Tanzil Simple (modern spelling), extracted
/// programmatically from the Tanzil text file (6236 verses) and
/// re-verified verse-by-verse on 2026-12-26 — all 53 verses match
/// the source exactly (https://tanzil.net, CC BY 3.0 — attribution:
/// Tanzil Project). 17 states, 3–4 verses each.
/// Reflections are original, short, and
/// deliberately not tafsir or fatwa.

enum QuranStateId {
  anxiety,
  sadness,
  tired,
  repentance,
  confusion,
  gratitude,
  fear,
  loneliness,
  provision,
  hope,
  anger,
  regret,
  patience,
  decision,
  illness,
  loss,
  newBeginning
}

class QuranState {
  final QuranStateId id;
  final String labelAr;
  final String labelEn;
  const QuranState(this.id, this.labelAr, this.labelEn);
}

const quranStates = <QuranState>[
  QuranState(QuranStateId.anxiety, 'قلق', 'Anxious'),
  QuranState(QuranStateId.sadness, 'حزن', 'Sad'),
  QuranState(QuranStateId.tired, 'تعب', 'Tired'),
  QuranState(QuranStateId.repentance, 'ذنب وتوبة', 'Repentance'),
  QuranState(QuranStateId.confusion, 'حيرة', 'Uncertain'),
  QuranState(QuranStateId.gratitude, 'شكر وامتنان', 'Grateful'),
  QuranState(QuranStateId.fear, 'خوف', 'Afraid'),
  QuranState(QuranStateId.loneliness, 'وحدة', 'Lonely'),
  QuranState(QuranStateId.provision, 'ضيق رزق', 'Provision'),
  QuranState(QuranStateId.hope, 'أمل', 'Hopeful'),
  QuranState(QuranStateId.anger, 'غضب', 'Angry'),
  QuranState(QuranStateId.regret, 'ندم', 'Regret'),
  QuranState(QuranStateId.patience, 'انتظار وصبر', 'Waiting'),
  QuranState(QuranStateId.decision, 'قرار مصيري', 'Big decision'),
  QuranState(QuranStateId.illness, 'مرض', 'Ill'),
  QuranState(QuranStateId.loss, 'فقد', 'Loss'),
  QuranState(QuranStateId.newBeginning, 'بداية جديدة', 'New beginning'),
];

class QuranVerse {
  final QuranStateId state;
  final String text; // verbatim, Tanzil Simple
  final String surahAr;
  final String surahEn;
  final int ayah;
  final String reflectionAr; // original, not tafsir
  final String reflectionEn;
  const QuranVerse(this.state, this.text, this.surahAr, this.surahEn, this.ayah,
      this.reflectionAr, this.reflectionEn);
  String get id => '${state.name}-$surahEn-$ayah';
}

const quranVerses = <QuranVerse>[
  QuranVerse(
      QuranStateId.anxiety,
      'الَّذِينَ آمَنُوا وَتَطْمَئِنُّ قُلُوبُهُم بِذِكْرِ اللَّهِ أَلَا بِذِكْرِ اللَّهِ تَطْمَئِنُّ الْقُلُوبُ',
      'الرعد',
      'Ar-Ra\'d',
      28,
      'الطمأنينة هنا مربوطة بالذكر، مش باختفاء المشكلة. جرّب دقيقة ذكر هادية وانت بتقراها.',
      'Calm here is tied to remembrance, not to the problem vanishing. Try a quiet minute of dhikr as you read.'),
  QuranVerse(
      QuranStateId.anxiety,
      'إِنَّ مَعَ الْعُسْرِ يُسْرًا',
      'الشرح',
      'Ash-Sharh',
      6,
      'اليسر مش بعد العسر بس، ده معاه. في قلب الضيق فيه باب مفتوح، دور عليه بهدوء.',
      'Ease is not only after hardship, it is with it. Inside the tightness there is an open door; look for it calmly.'),
  QuranVerse(
      QuranStateId.sadness,
      'إِلَّا تَنصُرُوهُ فَقَدْ نَصَرَهُ اللَّهُ إِذْ أَخْرَجَهُ الَّذِينَ كَفَرُوا ثَانِيَ اثْنَيْنِ إِذْ هُمَا فِي الْغَارِ إِذْ يَقُولُ لِصَاحِبِهِ لَا تَحْزَنْ إِنَّ اللَّهَ مَعَنَا فَأَنزَلَ اللَّهُ سَكِينَتَهُ عَلَيْهِ وَأَيَّدَهُ بِجُنُودٍ لَّمْ تَرَوْهَا وَجَعَلَ كَلِمَةَ الَّذِينَ كَفَرُوا السُّفْلَىٰ وَكَلِمَةُ اللَّهِ هِيَ الْعُلْيَا وَاللَّهُ عَزِيزٌ حَكِيمٌ',
      'التوبة',
      'At-Tawbah',
      40,
      '«لا تحزن إن الله معنا» اتقالت في أصعب لحظة. حزنك مش علامة بُعد، ومعية ربنا أقرب مما تحس.',
      '“Do not grieve; Allah is with us” was said at the hardest moment. Your sadness is not a sign of distance.'),
  QuranVerse(
      QuranStateId.sadness,
      'قَالَ إِنَّمَا أَشْكُو بَثِّي وَحُزْنِي إِلَى اللَّهِ وَأَعْلَمُ مِنَ اللَّهِ مَا لَا تَعْلَمُونَ',
      'يوسف',
      'Yusuf',
      86,
      'يعقوب عليه السلام علّمنا نشكي لربنا بصدق، من غير ما نيأس من علمه وحكمته.',
      'Ya\'qub taught us to pour our grief to Allah honestly, without despairing of His knowledge.'),
  QuranVerse(
      QuranStateId.tired,
      'لَا يُكَلِّفُ اللَّهُ نَفْسًا إِلَّا وُسْعَهَا لَهَا مَا كَسَبَتْ وَعَلَيْهَا مَا اكْتَسَبَتْ رَبَّنَا لَا تُؤَاخِذْنَا إِن نَّسِينَا أَوْ أَخْطَأْنَا رَبَّنَا وَلَا تَحْمِلْ عَلَيْنَا إِصْرًا كَمَا حَمَلْتَهُ عَلَى الَّذِينَ مِن قَبْلِنَا رَبَّنَا وَلَا تُحَمِّلْنَا مَا لَا طَاقَةَ لَنَا بِهِ وَاعْفُ عَنَّا وَاغْفِرْ لَنَا وَارْحَمْنَا أَنتَ مَوْلَانَا فَانصُرْنَا عَلَى الْقَوْمِ الْكَافِرِينَ',
      'البقرة',
      'Al-Baqarah',
      286,
      'ربنا ما بيكلفكش فوق وسعك. خد نفس، واعمل اللي تقدر عليه النهارده بس.',
      'Allah does not burden you beyond your capacity. Breathe, and do only what you can today.'),
  QuranVerse(
      QuranStateId.tired,
      'يَا أَيُّهَا الَّذِينَ آمَنُوا اسْتَعِينُوا بِالصَّبْرِ وَالصَّلَاةِ إِنَّ اللَّهَ مَعَ الصَّابِرِينَ',
      'البقرة',
      'Al-Baqarah',
      153,
      'الاستعانة بالصبر والصلاة، ومعية ربنا للصابرين. ركعتين بهدوء ممكن يكونوا استراحتك الحقيقية.',
      'Seek help in patience and prayer; Allah is with the patient. Two calm rak\'ahs can be your real rest.'),
  QuranVerse(
      QuranStateId.repentance,
      'قُلْ يَا عِبَادِيَ الَّذِينَ أَسْرَفُوا عَلَىٰ أَنفُسِهِمْ لَا تَقْنَطُوا مِن رَّحْمَةِ اللَّهِ إِنَّ اللَّهَ يَغْفِرُ الذُّنُوبَ جَمِيعًا إِنَّهُ هُوَ الْغَفُورُ الرَّحِيمُ',
      'الزمر',
      'Az-Zumar',
      53,
      'باب الرحمة مفتوح مهما كبر الذنب في عينك. ارجع النهارده، من غير تأجيل.',
      'The door of mercy is open however big the sin looks to you. Return today, without delay.'),
  QuranVerse(
      QuranStateId.repentance,
      'وَمَن يَعْمَلْ سُوءًا أَوْ يَظْلِمْ نَفْسَهُ ثُمَّ يَسْتَغْفِرِ اللَّهَ يَجِدِ اللَّهَ غَفُورًا رَّحِيمًا',
      'النساء',
      'An-Nisa',
      110,
      'الطريق واضح: استغفار صادق، فتجد ربنا غفورًا رحيمًا. خطوة واحدة بس دلوقتي.',
      'The way is clear: sincere seeking of forgiveness, and you find Allah Forgiving, Merciful.'),
  QuranVerse(
      QuranStateId.confusion,
      'إِذْ أَوَى الْفِتْيَةُ إِلَى الْكَهْفِ فَقَالُوا رَبَّنَا آتِنَا مِن لَّدُنكَ رَحْمَةً وَهَيِّئْ لَنَا مِنْ أَمْرِنَا رَشَدًا',
      'الكهف',
      'Al-Kahf',
      10,
      'دعاء الفتية وقت الحيرة: رحمة من عنده، ورشد في الأمر. ادعي بيه وانت بتفكر.',
      'The youths\' prayer in uncertainty: mercy from Him, and right guidance in the matter.'),
  QuranVerse(
      QuranStateId.confusion,
      'وَالَّذِينَ اسْتَجَابُوا لِرَبِّهِمْ وَأَقَامُوا الصَّلَاةَ وَأَمْرُهُمْ شُورَىٰ بَيْنَهُمْ وَمِمَّا رَزَقْنَاهُمْ يُنفِقُونَ',
      'الشورى',
      'Ash-Shura',
      38,
      'الحيرة بتخف بالمشورة. اسأل حد تثق في دينه وعقله، وصلِّ قبل ما تقرر.',
      'Uncertainty lightens with consultation. Ask someone you trust, and pray before deciding.'),
  QuranVerse(
      QuranStateId.gratitude,
      'وَإِذْ تَأَذَّنَ رَبُّكُمْ لَئِن شَكَرْتُمْ لَأَزِيدَنَّكُمْ وَلَئِن كَفَرْتُمْ إِنَّ عَذَابِي لَشَدِيدٌ',
      'إبراهيم',
      'Ibrahim',
      7,
      'الشكر بيحفظ النعمة ويزيدها. سمّي نعمة واحدة النهارده واشكر ربنا عليها بالاسم.',
      'Gratitude preserves and increases blessings. Name one blessing today and thank Allah for it.'),
  QuranVerse(
      QuranStateId.gratitude,
      'فَاذْكُرُونِي أَذْكُرْكُمْ وَاشْكُرُوا لِي وَلَا تَكْفُرُونِ',
      'البقرة',
      'Al-Baqarah',
      152,
      'ذكر وشكر، ووعد كريم. خلي أول كلمة بعد النعمة: الحمد لله.',
      'Remembrance and gratitude, with a generous promise. Let your first word after a blessing be Alhamdulillah.'),
  QuranVerse(
      QuranStateId.fear,
      'قَالَ لَا تَخَافَا إِنَّنِي مَعَكُمَا أَسْمَعُ وَأَرَىٰ',
      'طه',
      'Ta-Ha',
      46,
      '«إنني معكما أسمع وأرى» — ربنا سامع وشايف، وانت مش لوحدك في اللي جاي.',
      '“I am with you both; I hear and I see” — Allah hears and sees, and you are not alone in what comes.'),
  QuranVerse(
      QuranStateId.fear,
      'الَّذِينَ قَالَ لَهُمُ النَّاسُ إِنَّ النَّاسَ قَدْ جَمَعُوا لَكُمْ فَاخْشَوْهُمْ فَزَادَهُمْ إِيمَانًا وَقَالُوا حَسْبُنَا اللَّهُ وَنِعْمَ الْوَكِيلُ',
      'آل عمران',
      'Aal-e-Imran',
      173,
      'لما الخوف يزيد، «حسبنا الله ونعم الوكيل» بتثبت القلب وتزود الإيمان.',
      'When fear grows, “Allah is sufficient for us, and He is the best Disposer of affairs” steadies the heart.'),
  QuranVerse(
      QuranStateId.loneliness,
      'وَإِذَا سَأَلَكَ عِبَادِي عَنِّي فَإِنِّي قَرِيبٌ أُجِيبُ دَعْوَةَ الدَّاعِ إِذَا دَعَانِ فَلْيَسْتَجِيبُوا لِي وَلْيُؤْمِنُوا بِي لَعَلَّهُمْ يَرْشُدُونَ',
      'البقرة',
      'Al-Baqarah',
      186,
      'ربنا قريب وبيجيب الدعاء. كلمه دلوقتي بكلامك البسيط، هو سامعك.',
      'Allah is near and answers the call. Speak to Him now in your simple words; He hears you.'),
  QuranVerse(
      QuranStateId.loneliness,
      'وَلَقَدْ خَلَقْنَا الْإِنسَانَ وَنَعْلَمُ مَا تُوَسْوِسُ بِهِ نَفْسُهُ وَنَحْنُ أَقْرَبُ إِلَيْهِ مِنْ حَبْلِ الْوَرِيدِ',
      'ق',
      'Qaf',
      16,
      'أقرب إليك من حبل الوريد، وعارف اللي بيوسوس بيه صدرك. وحدتك مش غياب عنه.',
      'Closer to you than your jugular vein, knowing what your soul whispers. Your loneliness is not absence from Him.'),
  QuranVerse(
      QuranStateId.provision,
      'وَيَرْزُقْهُ مِنْ حَيْثُ لَا يَحْتَسِبُ وَمَن يَتَوَكَّلْ عَلَى اللَّهِ فَهُوَ حَسْبُهُ إِنَّ اللَّهَ بَالِغُ أَمْرِهِ قَدْ جَعَلَ اللَّهُ لِكُلِّ شَيْءٍ قَدْرًا',
      'الطلاق',
      'At-Talaq',
      3,
      'الرزق ممكن ييجي من حيث لا تحتسب، والتوكل مش ترك للأسباب، ده اعتماد القلب على ربنا وانت بتسعى.',
      'Provision may come from where you never expected; trust is the heart relying on Allah while you strive.'),
  QuranVerse(
      QuranStateId.provision,
      'وَمَا مِن دَابَّةٍ فِي الْأَرْضِ إِلَّا عَلَى اللَّهِ رِزْقُهَا وَيَعْلَمُ مُسْتَقَرَّهَا وَمُسْتَوْدَعَهَا كُلٌّ فِي كِتَابٍ مُّبِينٍ',
      'هود',
      'Hud',
      6,
      'رزق كل دابة على الله، ومستقرها ومستودعها عنده. اسعَ واطمئن.',
      'Every creature\'s provision is upon Allah. Strive, and be at peace.'),
  QuranVerse(
      QuranStateId.hope,
      'يَا بَنِيَّ اذْهَبُوا فَتَحَسَّسُوا مِن يُوسُفَ وَأَخِيهِ وَلَا تَيْأَسُوا مِن رَّوْحِ اللَّهِ إِنَّهُ لَا يَيْأَسُ مِن رَّوْحِ اللَّهِ إِلَّا الْقَوْمُ الْكَافِرُونَ',
      'يوسف',
      'Yusuf',
      87,
      'يعقوب بعد سنين الفقد قال: لا تيأسوا من روح الله. الأمل عبادة، خليك ماسك فيه.',
      'After years of loss, Ya\'qub said: do not despair of Allah\'s mercy. Hope is worship; hold on to it.'),
  QuranVerse(
      QuranStateId.hope,
      'قَالَ وَمَن يَقْنَطُ مِن رَّحْمَةِ رَبِّهِ إِلَّا الضَّالُّونَ',
      'الحجر',
      'Al-Hijr',
      56,
      'القنوط مش من صفات أهل الإيمان. مهما طال الانتظار، رحمة ربنا أوسع.',
      'Despair is not a trait of the faithful. However long the wait, Allah\'s mercy is wider.'),
  QuranVerse(
      QuranStateId.anxiety,
      'قُل لَّن يُصِيبَنَا إِلَّا مَا كَتَبَ اللَّهُ لَنَا هُوَ مَوْلَانَا وَعَلَى اللَّهِ فَلْيَتَوَكَّلِ الْمُؤْمِنُونَ',
      'التوبة',
      'At-Tawbah',
      51,
      'اللي كتبه ربنا هو اللي هيصيبنا، وهو مولانا. القلق بيهدا لما نفتكر إن الأمر مش سايب، وإن التوكل عبادة.',
      'What Allah has decreed is what reaches us, and He is our Protector. Anxiety eases when we remember nothing is left to chance.'),
  QuranVerse(
      QuranStateId.sadness,
      'مَا وَدَّعَكَ رَبُّكَ وَمَا قَلَىٰ',
      'الضحى',
      'Ad-Duha',
      3,
      '«ما ودعك ربك وما قلى» — ربنا ما سابكش ولا أبغضك. إحساسك بالبعد مش دليل على البعد.',
      '“Your Lord has not forsaken you, nor is He displeased.” Feeling distant is not proof of distance.'),
  QuranVerse(
      QuranStateId.tired,
      'وَاسْتَعِينُوا بِالصَّبْرِ وَالصَّلَاةِ وَإِنَّهَا لَكَبِيرَةٌ إِلَّا عَلَى الْخَاشِعِينَ',
      'البقرة',
      'Al-Baqarah',
      45,
      'الاستعانة بالصبر والصلاة طريق الخاشعين وقت التعب. صلاة هادية، من غير استعجال، ممكن ترجعلك طاقتك.',
      'Seeking help in patience and prayer is the way of the humble when tired. One unhurried prayer can restore you.'),
  QuranVerse(
      QuranStateId.repentance,
      'وَاسْتَغْفِرُوا رَبَّكُمْ ثُمَّ تُوبُوا إِلَيْهِ إِنَّ رَبِّي رَحِيمٌ وَدُودٌ',
      'هود',
      'Hud',
      90,
      'استغفار ثم توبة، وربنا «رحيم ودود». الودّ ده باب مفتوح، ارجع وانت مطمئن مش خايف.',
      'Seek forgiveness, then turn back — He is Merciful, Most Loving. Return reassured, not afraid.'),
  QuranVerse(
      QuranStateId.confusion,
      'إِلَّا أَن يَشَاءَ اللَّهُ وَاذْكُر رَّبَّكَ إِذَا نَسِيتَ وَقُلْ عَسَىٰ أَن يَهْدِيَنِ رَبِّي لِأَقْرَبَ مِنْ هَٰذَا رَشَدًا',
      'الكهف',
      'Al-Kahf',
      24,
      '«عسى أن يهدين ربي لأقرب من هذا رشدا» — علّق قرارك على هداية ربنا، وقول إن شاء الله وانت بتخطط.',
      '“Perhaps my Lord will guide me to what is nearer to right conduct.” Tie your plan to His guidance, and say in sha Allah as you plan.'),
  QuranVerse(
      QuranStateId.gratitude,
      'وَإِن تَعُدُّوا نِعْمَةَ اللَّهِ لَا تُحْصُوهَا إِنَّ اللَّهَ لَغَفُورٌ رَّحِيمٌ',
      'النحل',
      'An-Nahl',
      18,
      'نعم ربنا لا تُحصى. جرّب تعدّ تلات نعم صغيرة النهارده، هتلاقي قلبك أهدا وأقرب للشكر.',
      'Allah’s blessings cannot be counted. Name three small ones today and feel your heart settle into gratitude.'),
  QuranVerse(
      QuranStateId.fear,
      'إِن يَنصُرْكُمُ اللَّهُ فَلَا غَالِبَ لَكُمْ وَإِن يَخْذُلْكُمْ فَمَن ذَا الَّذِي يَنصُرُكُم مِّن بَعْدِهِ وَعَلَى اللَّهِ فَلْيَتَوَكَّلِ الْمُؤْمِنُونَ',
      'آل عمران',
      'Aal-e-Imran',
      160,
      'إن ينصرك الله فلا غالب لك. خوفك مفهوم، بس النصر مش مربوط بقوتك لوحدها، فتوكل على الله.',
      'If Allah helps you, none can overcome you. Your fear is understandable, but victory is not tied to your strength alone.'),
  QuranVerse(
      QuranStateId.loneliness,
      'هُوَ الَّذِي خَلَقَ السَّمَاوَاتِ وَالْأَرْضَ فِي سِتَّةِ أَيَّامٍ ثُمَّ اسْتَوَىٰ عَلَى الْعَرْشِ يَعْلَمُ مَا يَلِجُ فِي الْأَرْضِ وَمَا يَخْرُجُ مِنْهَا وَمَا يَنزِلُ مِنَ السَّمَاءِ وَمَا يَعْرُجُ فِيهَا وَهُوَ مَعَكُمْ أَيْنَ مَا كُنتُمْ وَاللَّهُ بِمَا تَعْمَلُونَ بَصِيرٌ',
      'الحديد',
      'Al-Hadid',
      4,
      '«وهو معكم أين ما كنتم» — معية ربنا مش مربوطة بوجود الناس حواليك. انت مش لوحدك فعلًا.',
      '“He is with you wherever you are.” His company is not tied to people around you; you are truly not alone.'),
  QuranVerse(
      QuranStateId.provision,
      'إِنَّ اللَّهَ هُوَ الرَّزَّاقُ ذُو الْقُوَّةِ الْمَتِينُ',
      'الذاريات',
      'Adh-Dhariyat',
      58,
      '«إن الله هو الرزاق ذو القوة المتين» — الرزق من عنده، بقوته مش بحساباتك بس. اسعَ وسيب قلبك مطمئن.',
      '“Allah is the Provider, Owner of Power, the Strong.” Provision is from Him, not your calculations alone. Strive, with a calm heart.'),
  QuranVerse(
      QuranStateId.hope,
      'قَالُوا أَإِنَّكَ لَأَنتَ يُوسُفُ قَالَ أَنَا يُوسُفُ وَهَٰذَا أَخِي قَدْ مَنَّ اللَّهُ عَلَيْنَا إِنَّهُ مَن يَتَّقِ وَيَصْبِرْ فَإِنَّ اللَّهَ لَا يُضِيعُ أَجْرَ الْمُحْسِنِينَ',
      'يوسف',
      'Yusuf',
      90,
      'التقوى والصبر أجرهم مش بيضيع عند ربنا. اللي انت صابر عليه النهارده، له أجر محفوظ.',
      'God-consciousness and patience are never wasted with Allah. What you endure today has a preserved reward.'),
  QuranVerse(
      QuranStateId.anger,
      'الَّذِينَ يُنفِقُونَ فِي السَّرَّاءِ وَالضَّرَّاءِ وَالْكَاظِمِينَ الْغَيْظَ وَالْعَافِينَ عَنِ النَّاسِ وَاللَّهُ يُحِبُّ الْمُحْسِنِينَ',
      'آل عمران',
      'Aal-e-Imran',
      134,
      'كظم الغيظ والعفو عن الناس من صفات المحسنين. خد نفس قبل ما ترد، والعفو أقرب لقلبك من الانتقام.',
      'Restraining anger and pardoning people are traits of the doers of good. Breathe before you reply; pardon is kinder to your heart than revenge.'),
  QuranVerse(
      QuranStateId.anger,
      'وَالَّذِينَ يَجْتَنِبُونَ كَبَائِرَ الْإِثْمِ وَالْفَوَاحِشَ وَإِذَا مَا غَضِبُوا هُمْ يَغْفِرُونَ',
      'الشورى',
      'Ash-Shura',
      37,
      '«وإذا ما غضبوا هم يغفرون» — الغضب بييجي، بس المغفرة اختيار. اختارها وانت قادر على غيرها.',
      '“When they are angry, they forgive.” Anger arrives, but forgiveness is a choice. Choose it while you could choose otherwise.'),
  QuranVerse(
      QuranStateId.anger,
      'وَلَا تَسْتَوِي الْحَسَنَةُ وَلَا السَّيِّئَةُ ادْفَعْ بِالَّتِي هِيَ أَحْسَنُ فَإِذَا الَّذِي بَيْنَكَ وَبَيْنَهُ عَدَاوَةٌ كَأَنَّهُ وَلِيٌّ حَمِيمٌ',
      'فصلت',
      'Fussilat',
      34,
      'ادفع بالتي هي أحسن، فالعداوة ممكن تقلب مودة. مش ضعف، ده قوة وخلق عظيم وحظ كبير.',
      'Repel evil with what is better, and enmity may turn to friendship. That is not weakness; it is strength and great character.'),
  QuranVerse(
      QuranStateId.anger,
      'خُذِ الْعَفْوَ وَأْمُرْ بِالْعُرْفِ وَأَعْرِضْ عَنِ الْجَاهِلِينَ',
      'الأعراف',
      'Al-Araf',
      199,
      '«خذ العفو وأمر بالعرف وأعرض عن الجاهلين» — تلات وصايا تختصر عليك معارك كتير. أعرض، وكمّل يومك.',
      '“Take pardon, enjoin what is right, and turn away from the ignorant.” Three counsels that spare you many battles. Turn away and carry on.'),
  QuranVerse(
      QuranStateId.regret,
      'لِّكَيْلَا تَأْسَوْا عَلَىٰ مَا فَاتَكُمْ وَلَا تَفْرَحُوا بِمَا آتَاكُمْ وَاللَّهُ لَا يُحِبُّ كُلَّ مُخْتَالٍ فَخُورٍ',
      'الحديد',
      'Al-Hadid',
      23,
      '«لكي لا تأسوا على ما فاتكم» — الندم على اللي فات مش هيغيره، بس الرضا بيغير قلبك. اللي فات، فات بعلم ربنا.',
      '“So that you do not grieve over what has escaped you.” Regret cannot change the past, but contentment changes your heart.'),
  QuranVerse(
      QuranStateId.regret,
      'مَا أَصَابَ مِن مُّصِيبَةٍ إِلَّا بِإِذْنِ اللَّهِ وَمَن يُؤْمِن بِاللَّهِ يَهْدِ قَلْبَهُ وَاللَّهُ بِكُلِّ شَيْءٍ عَلِيمٌ',
      'التغابن',
      'At-Taghabun',
      11,
      'المصيبة بإذن الله، والإيمان بيهدي القلب بعدها. هداية القلب هي العوض الأول، دور عليها في الرضا.',
      'No calamity strikes except by Allah’s leave, and faith guides the heart after it. A guided heart is the first compensation.'),
  QuranVerse(
      QuranStateId.regret,
      'وَلَا تَقُولَنَّ لِشَيْءٍ إِنِّي فَاعِلٌ ذَٰلِكَ غَدًا',
      'الكهف',
      'Al-Kahf',
      23,
      '«ولا تقولن لشيء إني فاعل ذلك غدا» — خطط، بس علّق قلبك بمشيئة ربنا، فالندم على خطط ما كملتش يخف.',
      '“Never say of anything, I will do that tomorrow.” Plan, but tie your heart to Allah’s will, and regret over unfinished plans lightens.'),
  QuranVerse(
      QuranStateId.patience,
      'وَلَنَبْلُوَنَّكُم بِشَيْءٍ مِّنَ الْخَوْفِ وَالْجُوعِ وَنَقْصٍ مِّنَ الْأَمْوَالِ وَالْأَنفُسِ وَالثَّمَرَاتِ وَبَشِّرِ الصَّابِرِينَ',
      'البقرة',
      'Al-Baqarah',
      155,
      'الابتلاء مذكور بصراحة، وبعده «وبشر الصابرين». انتظارك مش فراغ، ده باب بشارة للصابرين.',
      'Trial is named plainly, then: “give glad tidings to the patient.” Your waiting is not emptiness; it is a door to glad tidings.'),
  QuranVerse(
      QuranStateId.patience,
      'وَجَاءُوا عَلَىٰ قَمِيصِهِ بِدَمٍ كَذِبٍ قَالَ بَلْ سَوَّلَتْ لَكُمْ أَنفُسُكُمْ أَمْرًا فَصَبْرٌ جَمِيلٌ وَاللَّهُ الْمُسْتَعَانُ عَلَىٰ مَا تَصِفُونَ',
      'يوسف',
      'Yusuf',
      18,
      '«فصبر جميل والله المستعان» — صبر جميل من غير شكوى للناس، واستعانة بالله على ما تصفون.',
      '“Beautiful patience, and Allah is the One sought for help.” Patience without complaining to people, seeking His help.'),
  QuranVerse(
      QuranStateId.patience,
      'فَاصْبِرْ صَبْرًا جَمِيلًا',
      'المعارج',
      'Al-Maarij',
      5,
      '«فاصبر صبرا جميلا» — أمر قصير وواضح. الصبر الجميل مش استسلام، ده ثبات بقلب راضي.',
      '“Be patient with beautiful patience.” Short and clear: beautiful patience is not surrender, it is steadfastness with a content heart.'),
  QuranVerse(
      QuranStateId.patience,
      'وَاصْبِرْ وَمَا صَبْرُكَ إِلَّا بِاللَّهِ وَلَا تَحْزَنْ عَلَيْهِمْ وَلَا تَكُ فِي ضَيْقٍ مِّمَّا يَمْكُرُونَ',
      'النحل',
      'An-Nahl',
      127,
      '«واصبر وما صبرك إلا بالله» — صبرك مش بقوتك لوحدها، فاطلبه من ربنا في دعائك النهارده.',
      '“Be patient, and your patience is only through Allah.” Your patience is not by your strength alone; ask Him for it today.'),
  QuranVerse(
      QuranStateId.decision,
      'فَبِمَا رَحْمَةٍ مِّنَ اللَّهِ لِنتَ لَهُمْ وَلَوْ كُنتَ فَظًّا غَلِيظَ الْقَلْبِ لَانفَضُّوا مِنْ حَوْلِكَ فَاعْفُ عَنْهُمْ وَاسْتَغْفِرْ لَهُمْ وَشَاوِرْهُمْ فِي الْأَمْرِ فَإِذَا عَزَمْتَ فَتَوَكَّلْ عَلَى اللَّهِ إِنَّ اللَّهَ يُحِبُّ الْمُتَوَكِّلِينَ',
      'آل عمران',
      'Aal-e-Imran',
      159,
      'مشورة، ثم عزم، ثم توكل: «فإذا عزمت فتوكل على الله». القرار المصيري خطواته واضحة، امشِها بالترتيب.',
      'Consult, then resolve, then trust: “when you have decided, rely upon Allah.” A weighty decision has clear steps; walk them in order.'),
  QuranVerse(
      QuranStateId.decision,
      'كُتِبَ عَلَيْكُمُ الْقِتَالُ وَهُوَ كُرْهٌ لَّكُمْ وَعَسَىٰ أَن تَكْرَهُوا شَيْئًا وَهُوَ خَيْرٌ لَّكُمْ وَعَسَىٰ أَن تُحِبُّوا شَيْئًا وَهُوَ شَرٌّ لَّكُمْ وَاللَّهُ يَعْلَمُ وَأَنتُمْ لَا تَعْلَمُونَ',
      'البقرة',
      'Al-Baqarah',
      216,
      '«وعسى أن تكرهوا شيئا وهو خير لكم» — إحساسك بالخيار مش دايمًا مقياس خيره، فاستعن بعلم ربنا وحكمته.',
      '“Perhaps you dislike a thing and it is good for you.” Your feeling about an option is not always the measure of its good.'),
  QuranVerse(
      QuranStateId.decision,
      'وَلَمَّا تَوَجَّهَ تِلْقَاءَ مَدْيَنَ قَالَ عَسَىٰ رَبِّي أَن يَهْدِيَنِي سَوَاءَ السَّبِيلِ',
      'القصص',
      'Al-Qasas',
      22,
      'موسى عليه السلام وهو متوجه لمدين قال: «عسى ربي أن يهديني سواء السبيل». ادعي بيها وانت بتختار طريقك.',
      'Heading toward Madyan, Musa said: “Perhaps my Lord will guide me to the sound way.” Pray it as you choose your path.'),
  QuranVerse(
      QuranStateId.illness,
      'وَإِذَا مَرِضْتُ فَهُوَ يَشْفِينِ',
      'الشعراء',
      'Ash-Shuara',
      80,
      '«وإذا مرضت فهو يشفين» — الشفا من عند ربنا، والأخذ بالأسباب والعلاج جزء من التوكل. ربنا يشفيك ويعافيك.',
      '“When I am ill, it is He who cures me.” Healing is from Allah, and seeking treatment is part of trust. May He heal you.'),
  QuranVerse(
      QuranStateId.illness,
      'وَأَيُّوبَ إِذْ نَادَىٰ رَبَّهُ أَنِّي مَسَّنِيَ الضُّرُّ وَأَنتَ أَرْحَمُ الرَّاحِمِينَ',
      'الأنبياء',
      'Al-Anbiya',
      83,
      'أيوب عليه السلام نادى ربه بأدب: «أني مسني الضر وأنت أرحم الراحمين». ادعي بنفس الأدب واليقين.',
      'Ayyub called his Lord with courtesy: “Adversity has touched me, and You are the Most Merciful.” Pray with the same courtesy and certainty.'),
  QuranVerse(
      QuranStateId.illness,
      'يَا أَيُّهَا النَّاسُ قَدْ جَاءَتْكُم مَّوْعِظَةٌ مِّن رَّبِّكُمْ وَشِفَاءٌ لِّمَا فِي الصُّدُورِ وَهُدًى وَرَحْمَةٌ لِّلْمُؤْمِنِينَ',
      'يونس',
      'Yunus',
      57,
      'القرآن «شفاء لما في الصدور» وهدى ورحمة للمؤمنين. اقرأ منه على قد طاقتك، ولو آيات قليلة بهدوء.',
      'The Quran is “healing for what is in the chests”, guidance and mercy for the believers. Read a little, calmly, as your strength allows.'),
  QuranVerse(
      QuranStateId.loss,
      'الَّذِينَ إِذَا أَصَابَتْهُم مُّصِيبَةٌ قَالُوا إِنَّا لِلَّهِ وَإِنَّا إِلَيْهِ رَاجِعُونَ',
      'البقرة',
      'Al-Baqarah',
      156,
      '«إنا لله وإنا إليه راجعون» — كلمة الصابرين وقت المصيبة، بتفكرنا إننا وكل أحبابنا راجعين لربنا.',
      '“We belong to Allah and to Him we return” — the words of the patient in calamity, reminding us we and our loved ones return to Him.'),
  QuranVerse(
      QuranStateId.loss,
      'أُولَٰئِكَ عَلَيْهِمْ صَلَوَاتٌ مِّن رَّبِّهِمْ وَرَحْمَةٌ وَأُولَٰئِكَ هُمُ الْمُهْتَدُونَ',
      'البقرة',
      'Al-Baqarah',
      157,
      'على الصابرين «صلوات من ربهم ورحمة». صبرك على الفقد مش بيعدي من غير رحمة واصلة من ربنا.',
      'Upon the patient are “blessings from their Lord and mercy.” Your patience in loss is met with mercy from Him.'),
  QuranVerse(
      QuranStateId.loss,
      'كُلُّ نَفْسٍ ذَائِقَةُ الْمَوْتِ ثُمَّ إِلَيْنَا تُرْجَعُونَ',
      'العنكبوت',
      'Al-Ankabut',
      57,
      '«كل نفس ذائقة الموت ثم إلينا ترجعون» — الرجوع لربنا هو نهاية الفراق، فادعي لمن فقدت وتصدق عنه إن قدرت.',
      '“Every soul will taste death, then to Us you will be returned.” Return to Allah is the end of separation; pray for the one you lost.'),
  QuranVerse(
      QuranStateId.newBeginning,
      'بِسْمِ اللَّهِ الرَّحْمَٰنِ الرَّحِيمِ أَلَمْ نَشْرَحْ لَكَ صَدْرَكَ',
      'الشرح',
      'Ash-Sharh',
      1,
      '«ألم نشرح لك صدرك» — بداية جديدة بتبدأ بصدر منشرح. اطلب من ربنا شرح الصدر قبل أي خطوة.',
      '“Did We not expand for you your chest?” A new beginning starts with an expanded chest; ask Allah for it before any step.'),
  QuranVerse(
      QuranStateId.newBeginning,
      'لَهُ مُعَقِّبَاتٌ مِّن بَيْنِ يَدَيْهِ وَمِنْ خَلْفِهِ يَحْفَظُونَهُ مِنْ أَمْرِ اللَّهِ إِنَّ اللَّهَ لَا يُغَيِّرُ مَا بِقَوْمٍ حَتَّىٰ يُغَيِّرُوا مَا بِأَنفُسِهِمْ وَإِذَا أَرَادَ اللَّهُ بِقَوْمٍ سُوءًا فَلَا مَرَدَّ لَهُ وَمَا لَهُم مِّن دُونِهِ مِن وَالٍ',
      'الرعد',
      'Ar-Rad',
      11,
      '«إن الله لا يغير ما بقوم حتى يغيروا ما بأنفسهم» — التغيير بيبدأ من جواك، بخطوة صغيرة صادقة النهارده.',
      '“Allah does not change a people until they change what is in themselves.” Change begins within you, with one honest small step today.'),
  QuranVerse(
      QuranStateId.newBeginning,
      'وَالَّذِينَ جَاهَدُوا فِينَا لَنَهْدِيَنَّهُمْ سُبُلَنَا وَإِنَّ اللَّهَ لَمَعَ الْمُحْسِنِينَ',
      'العنكبوت',
      'Al-Ankabut',
      69,
      '«والذين جاهدوا فينا لنهدينهم سبلنا» — ابذل جهدك بصدق، والهداية لسبل ربنا وعد منه، وهو مع المحسنين.',
      '“Those who strive for Us, We will surely guide them to Our paths.” Strive sincerely; guidance is His promise, and He is with the doers of good.'),
];

List<QuranVerse> versesFor(QuranStateId state) =>
    quranVerses.where((v) => v.state == state).toList();

/// Suggested starting باب from today's recorded mood score (1–4).
/// A suggestion only — the user always chooses their own state.
QuranStateId? suggestedStateForMoodScore(int score) => switch (score) {
      1 => QuranStateId.sadness,
      2 => QuranStateId.tired,
      4 => QuranStateId.gratitude,
      _ => null,
    };

/// Look up a verse by its saved id; null for unknown/stale ids.
QuranVerse? verseById(String id) {
  for (final v in quranVerses) {
    if (v.id == id) return v;
  }
  return null;
}

QuranState stateOf(QuranVerse verse) =>
    quranStates.firstWhere((s) => s.id == verse.state);

/// Plain-text share payload: verbatim verse + reference + source
/// attribution. No reflection, no claim about the reader's state.
String verseShareText(QuranVerse verse, {required bool ar}) => ar
    ? '﴿${verse.text}﴾\nسورة ${verse.surahAr} — الآية ${verse.ayah}\n'
        'من «الإجابة القرآنية» في كراستي — النص من Tanzil (tanzil.net)'
    : '﴿${verse.text}﴾\nSurah ${verse.surahEn} — ayah ${verse.ayah}\n'
        'From “Quranic answer” in Karasti — text: Tanzil (tanzil.net)';
