import 'docs/season_jar.dart' show Season;
import '../logic/companion.dart' show Say;
import '../logic/kid_room.dart';

/// What the coach says to a child about each thing: asking for it, while it's
/// being done, the word that ends it, and after. A girl is spoken to as one.
typedef KidWords = ({Say ask, Say during, Say end, List<Say> after});

const kidWords = <KidDeed, KidWords>{
  KidDeed.prayer: (
    ask: Say('{p} دخل{n}.\nنصلّي جنب بعض؟', "It's time for {p}{n}.\nShall we pray side by side?"),
    during: Say('الله أكبر.\nأنا جنبك.', 'Allahu akbar.\nI am beside you.'),
    end: Say('صلّينا', 'We prayed'),
    after: [Say('تقبّل الله يا بطل!\nالفانوس نوّر.', 'May Allah accept it!\nThe lantern is lit.', 'تقبّل الله يا بطلة!\nالفانوس نوّر.')],
  ),
  KidDeed.water: (
    ask: Say('عطشان؟ اشرب معايا\nوشوف السمكة هتعمل إيه.', 'Thirsty? Drink with me\nand see what the fish does.', 'عطشانة؟ اشربي معايا\nوشوفي السمكة هتعمل إيه.'),
    during: Say('بسم الله...', 'Bismillah...'),
    end: Say('شربت', 'I drank'),
    after: [
      Say('هوبّااا! شفت النطّة؟\nفرحانة بيك.', 'Whee! Did you see that jump?\nIt is happy with you.', 'هوبّااا! شفتي النطّة؟\nفرحانة بيكي.'),
      Say('الحمد لله.\nالسمكة بترقص!', 'Alhamdulillah.\nThe fish is dancing!'),
    ],
  ),
  KidDeed.bed: (
    ask: Say('صباح الخير{n}!\nنفرد البطانية سوا؟', 'Good morning{n}!\nShall we make the bed?'),
    during: Say('شدّ من هنا، وأنا من هنا.', 'You pull that side, I pull this one.', 'شدّي من هنا، وأنا من هنا.'),
    end: Say('رتّبته', 'All made'),
    after: [Say('سرير ملوك!', 'A bed fit for a king!', 'سرير أميرات!')],
  ),
  KidDeed.teethAm: (
    ask: Say('السنان مستنية الفرشة.\nنغسلهم سوا؟', 'Your teeth are waiting.\nShall we brush them together?'),
    during: Say('فوق وتحت وجوّه...\nأنا كمان بغسل معاك.', 'Up, down and inside...\nI am brushing too.', 'فوق وتحت وجوّه...\nأنا كمان بغسل معاكي.'),
    end: Say('خلّصت', 'Finished'),
    after: [Say('بتلمع!', 'They shine!')],
  ),
  KidDeed.teethPm: (
    ask: Say('آخر حاجة قبل النوم:\nالسنان. يلا بينا؟', 'One last thing before bed:\nteeth. Shall we?'),
    during: Say('فوق وتحت وجوّه...\nبالراحة كده.', 'Up, down and inside...\nNice and slow.'),
    end: Say('خلّصت', 'Finished'),
    after: [Say('ناموا نضاف!\nتصبح على خير{n}.', 'They sleep clean!\nGood night{n}.', 'ناموا نضاف!\nتصبحي على خير{n}.')],
  ),
  KidDeed.wash: (
    ask: Say('نغسل وشّنا وإيدينا؟', 'Shall we wash our face and hands?'),
    during: Say('الصابون بيعمل فقاقيع!', 'Look at the bubbles!'),
    end: Say('نضفت', 'All clean'),
    after: [Say('وشّك منوّر!', 'Your face is glowing!')],
  ),
  KidDeed.shower: (
    ask: Say('دُش سريع يفوّقك؟', 'A quick shower?', 'دُش سريع يفوّقك؟'),
    during: Say('خد راحتك، أنا مستنيك هنا.', 'Take your time. I am here.', 'خدي راحتك، أنا مستنياكي هنا.'),
    end: Say('خلّصت الدُش', 'Done'),
    after: [Say('نعيمًا{n}!\nريحتك حلوة.', 'Fresh and lovely{n}!')],
  ),
  KidDeed.clothes: (
    ask: Say('الهدوم اللي عايزة تتغسل...\nمين يشوطها في السبت؟', 'The clothes to wash...\nwho can throw them in the basket?'),
    during: Say('واحد، اتنين، تلاتة...\nشوط!', 'One, two, three...\nthrow!', 'واحد، اتنين، تلاتة...\nشوطي!'),
    end: Say('في السبت', 'In the basket'),
    after: [Say('جوووون!\nالسبت شكرك.', 'Goooal!\nThe basket says thank you.')],
  ),
  KidDeed.bag: (
    ask: Say('الشنطة جاهزة؟\nتعالى نبصّ على الجدول.', 'Is the bag ready?\nLet us look at the timetable.', 'الشنطة جاهزة؟\nتعالي نبصّ على الجدول.'),
    during: Say('حصص {d}: {l}.\nكله في الشنطة؟', "{d}'s lessons: {l}.\nIs it all in?"),
    end: Say('كله جوّه', "It's all in"),
    after: [Say('كله جوّه الشنطة.\nجاهز يا بطل!', 'All packed.\nReady!', 'كله جوّه الشنطة.\nجاهزة يا بطلة!')],
  ),
  KidDeed.study: (
    ask: Say('وقت المذاكرة.\nأقعد جنبك؟', 'Study time.\nShall I sit with you?'),
    during: Say('ذاكر براحتك.\nأنا بقرا جنبك.', 'Take your time.\nI am reading beside you.', 'ذاكري براحتك.\nأنا بقرا جنبك.'),
    end: Say('خلّصت المذاكرة', 'I finished'),
    after: [Say('شاطر!\nدماغك كبرت النهارده.', 'Well done!\nYour mind grew today.', 'شاطرة!\nدماغك كبرت النهارده.')],
  ),
  KidDeed.training: (
    ask: Say('التمرين قرّب.\nنسخّن سوا؟', 'Practice is near.\nShall we warm up?'),
    during: Say('واحد، اتنين...\nكمان شوية!', 'One, two...\na little more!'),
    end: Say('خلّصت التمرين', 'I trained'),
    after: [Say('عضلات! ما شاء الله.', 'Such muscles, ma sha Allah!')],
  ),
  KidDeed.tidy: (
    ask: Say('اللعب عايز يروّح بيته.\nالمس كل لعبة.', 'The toys want to go home.\nTap each one.', 'اللعب عايز يروّح بيته.\nالمسي كل لعبة.'),
    during: Say('كمان واحدة...', 'One more...'),
    end: Say('كله في الصندوق', 'All in the box'),
    after: [Say('غلبتني!\nإيدك أسرع مني.', 'You win!\nYour hands are faster than mine.', 'غلبتيني!\nإيدك أسرع مني.')],
  ),
  KidDeed.quran: (
    ask: Say('المصحف مفتوح ومستنيك.\nنقرا سوا؟', 'The Quran is open for you.\nShall we read together?', 'المصحف مفتوح ومستنيكي.\nنقرا سوا؟'),
    during: Say('سمّعني براحة.\nأنا سامعك.', 'Read slowly.\nI am listening.', 'سمّعيني براحة.\nأنا سامعاكي.'),
    end: Say('قرأت وردي', 'I read'),
    after: [Say('صوتك حلو في القرآن.\nربنا يحفظك.', 'You read beautifully.\nMay Allah keep you.')],
  ),
  KidDeed.adhkarAm: (
    ask: Say('نقول أذكار الصباح؟', 'Shall we say the morning adhkar?'),
    during: Say('', ''),
    end: Say('قلتها', 'I said them'),
    after: [Say('يومك محفوظ بإذن الله.', 'May Allah guard your day.')],
  ),
  KidDeed.adhkarPm: (
    ask: Say('نقول أذكار المساء؟', 'Shall we say the evening adhkar?'),
    during: Say('', ''),
    end: Say('قلتها', 'I said them'),
    after: [Say('ليلتك في حفظ الله.', 'May Allah guard your night.')],
  ),
  KidDeed.adhkarSleep: (
    ask: Say('الأذكار، وبعدها ننام.\nنقولها سوا؟', 'Adhkar, then sleep.\nShall we say them together?'),
    during: Say('', ''),
    end: Say('قلتها', 'I said them'),
    after: [Say('تصبح على خير{n}.\nبُصّ على نجومك.', 'Good night{n}.\nLook at your stars.', 'تصبحي على خير{n}.\nبُصّي على نجومك.')],
  ),
  KidDeed.story: (
    ask: Say('نقرا قصة في الخيمة؟', 'A story in the tent?'),
    during: Say('اقرا وأنا سامع.\nوبعدين حصل إيه؟', 'Read, I am listening.\nAnd then what happened?', 'اقري وأنا سامعة.\nوبعدين حصل إيه؟'),
    end: Say('خلّصت قصة', 'I finished a story'),
    after: [Say('قصة جديدة عندك!\nحطّيتها جنب إخواتها.', 'A new story!\nI put it with the others.')],
  ),
  KidDeed.nap: (
    ask: Say('تنام شوية؟', 'A little nap?', 'تنامي شوية؟'),
    during: Say('شششش...', 'Shhh...'),
    end: Say('نمت شوية', 'I had a nap'),
    after: [Say('صحّ النوم{n}!', 'Hello again{n}!')],
  ),
  KidDeed.food: (
    ask: Say('أكلت كويس؟', 'Did you eat well?', 'أكلتي كويس؟'),
    during: Say('', ''),
    end: Say('أكلت أكلي', 'I ate my food'),
    after: [Say('بالهنا والشفا{n}.', 'Good for you{n}!')],
  ),
  KidDeed.helping: (
    ask: Say('ساعدت حد النهارده؟', 'Did you help someone today?', 'ساعدتي حد النهارده؟'),
    during: Say('', ''),
    end: Say('ساعدت في البيت', 'I helped at home'),
    after: [Say('إيدك في البيت بركة.\nأنا فخور بيك.', 'What you do at home is a blessing.\nI am proud of you.', 'إيدك في البيت بركة.\nأنا فخورة بيكي.')],
  ),
  KidDeed.drawing: (
    ask: Say('نرسم حاجة نعلّقها؟', 'Shall we draw something for the wall?'),
    during: Say('', ''),
    end: Say('علّقتها', 'It is hung'),
    after: [Say('الحيطة بقت معرضك\nيا فنان.', 'The wall is your gallery\nnow.', 'الحيطة بقت معرضك\nيا فنانة.')],
  ),
};

const kidHello = [
  Say('أهلاً{n}! وحشتني.\nالمس أي حاجة في غرفتك.', 'Hello{n}! I missed you.\nTouch anything in your room.', 'أهلاً{n}! وحشتيني.\nالمسي أي حاجة في غرفتك.'),
  Say('غرفتك نوّرت بيك{n}.\nنعمل إيه؟', 'Your room lights up with you{n}.\nWhat shall we do?', 'غرفتك نوّرت بيكي{n}.\nنعمل إيه؟'),
  Say('كل نجمة على الحيطة\nحاجة حلوة إنت عملتها.', 'Every star on the wall\nis something good you did.', 'كل نجمة على الحيطة\nحاجة حلوة إنتي عملتيها.'),
];
const kidWhose = Say('الغرفة دي بتاعة مين؟\nالمس صورتك.', 'Whose room is this?\nTap your picture.');
const kidYes = Say('يلا!', "Let's go!");
const kidLater = Say('مش دلوقتي', 'Not now');
const kidUndo = Say('مش أنا، امسحها', 'Undo that');
const kidLit = Say('فانوس {p} منوّر.\nتقبّل الله.', "{p}'s lantern is lit.\nMay Allah accept it.");
const kidNotYet = Say('{p} لسه ماجاش وقته.\nهناديك لما ييجي.', '{p} has not come yet.\nI will call you when it does.', '{p} لسه ماجاش وقته.\nهناديكي لما ييجي.');
const kidDidPray = Say('صلّيت {p}؟', 'Did you pray {p}?', 'صلّيتي {p}؟');
const kidDidIt = Say('صلّيت', 'I did');
const kidPutOut = Say('ماصلّيتش، اطفيه', "I didn't, put it out");
const kidSame = Say('خلاص عملناها النهارده.\nشاطر!', 'We have done that today.\nWell done!', 'خلاص عملناها النهارده.\nشاطرة!');
const kidNoPlan = Say('الجدول لسه فاضي.\nنادي ماما أو بابا نملاه سوا.', 'The timetable is still empty.\nCall Mum or Dad and we will fill it in.');
const kidToday = Say('النهارده {d}: {l}.', "Today is {d}: {l}.");
const kidDayOff = Say('النهارده {d}. مفيش حاجة\nفي الجدول، نلعب!', 'Today is {d}. Nothing planned,\nlet us play!');
const kidEditPlan = Say('نكتب الجدول', 'Fill it in');
const kidMoodAsk = Say('الدبدوب بيسأل:\nعامل إيه دلوقتي؟', 'Teddy asks:\nhow do you feel?', 'الدبدوب بيسأل:\nعاملة إيه دلوقتي؟');
const kidMoodGlad = Say('الله! الفرحة دي\nخلّيني أفرح معاك.', 'Lovely!\nYou make me happy too.', 'الله! الفرحة دي\nخلّتني أفرح معاكي.');
const kidMoodLow = Say('تعالى في حضن الدبدوب.\nاحكي لماما أو بابا، بيحبوا يسمعوك.', 'Come hug teddy.\nTell Mum or Dad, they love to listen.', 'تعالي في حضن الدبدوب.\nاحكي لماما أو بابا، بيحبوا يسمعوكي.');
const kidMoodTired = Say('ارتاح شوية.\nأنا جنبك.', 'Rest a little.\nI am here.', 'ارتاحي شوية.\nأنا جنبك.');
const kidTable = Say('نذاكر ولا نرسم؟', 'Study or draw?');
const kidTent = Say('الخيمة للهدوء.\nنعمل إيه جوّه؟', 'The tent is for quiet things.\nWhat shall we do?');
const kidBasin = Say('نغسل إيه؟', 'What shall we wash?');
const kidBed = Say('السرير مترتّب.\nتنام شوية؟', 'The bed is made.\nA little nap?', 'السرير مترتّب.\nتنامي شوية؟');
const kidChat = Say('أنا هنا{n}.\nقولّي، نعمل إيه؟', 'I am here{n}.\nWhat shall we do?', 'أنا هنا{n}.\nقوليلي، نعمل إيه؟');
const kidSurah = Say('اختار السورة', 'Pick the surah', 'اختاري السورة');
const kidStories = Say('دي القصص اللي خلّصتها.\nكل ما تخلّص واحدة، تزيد.', 'The stories you finished.\nThe pile grows with each one.', 'دي القصص اللي خلّصتيها.\nكل ما تخلّصي واحدة، تزيد.');
const kidStoryName = Say('القصة اسمها إيه؟', 'What is it called?');
const kidHide = Say('نلعب استغماية', 'Hide and seek');
const kidHideCount = Say('غمّض وعدّ لعشرة...\nوأنا هستخبى!', 'Close your eyes, count to ten...\nI will hide!', 'غمّضي وعدّي لعشرة...\nوأنا هستخبى!');
const kidHideSeek = Say('أنا مش هنا خالص...\nدوّر كويس.', 'I am not here at all...\nlook well.', 'أنا مش هنا خالص...\nدوّري كويس.');
const kidHideCold = [Say('لأ، مش هنا!', 'No, not here!'), Say('بارد... بارد...', 'Cold... cold...'), Say('هههه، قرّبت!', 'Haha, you are close!', 'هههه، قرّبتي!')];
const kidHideFound = Say('هههه لقيتني!\nعليك المرة الجاية.', 'Haha, you found me!\nYour turn next.', 'هههه لقيتيني!\nعليكي المرة الجاية.');
const kidDraw = Say('أرسم', 'Draw');
const kidPhoto = Say('أصوّر رسمتي', 'Photograph mine');
const kidMyWall = Say('رسوماتك على الحيطة.\nنعلّق واحدة جديدة؟', 'Your drawings.\nShall we hang a new one?');
const kidJar = Say('البرطمان ده لأفكار الخير{n}.\nعندك فكرة نعملها سوا؟', 'This jar is for good ideas{n}.\nDo you have one we could do together?');
const kidJarOpen = Say('عندي فكرة', 'I have one');
const kidSeason = {
  Season.ramadan: Say('الفوانيس دي لليلة رمضان{n}.\nحطّينا في البرطمان النهارده؟', 'These lanterns are for the night of Ramadan{n}.\nDid we put some in the jar today?'),
  Season.adha: Say('البرطمان ده لخروف العيد{n}.\nحطّينا فيه النهارده؟', 'This jar is for the Eid sheep{n}.\nDid we put some in today?'),
};
const kidSeasonAny = Say('البرطمان ده بنحوّش فيه سوا{n}.\nحطّينا فيه النهارده؟', 'We save up together in this jar{n}.\nDid we put some in today?');
const kidSeasonLit = Say('أيوه، نوّر فانوس', 'Yes, light a lantern'), kidSeasonYes = Say('أيوه، حطّينا', 'Yes, we did');
const kidSeasonLitIn = Say('فانوس جديد نوّر{n}!', 'A new lantern is lit{n}!'), kidSeasonIn = Say('البرطمان زاد شوية{n}!', 'The jar has a little more{n}!');
const kidSeasonDone = Say('حطّينا فيه النهارده{n}.\nتسلم إيديكم.', 'We put some in today{n}.\nWell done, all of you.');
const kidSeasonFull = Say('البرطمان اتملى{n}!\nمستنيين نفتحه سوا.', 'The jar is full{n}!\nWe are waiting to open it together.');
const kidReadAdhkar = Say('أذكار', 'Adhkar');
const kidReadQuran = Say('قرآن', 'Quran');
const kidReadStory = Say('قصة', 'A story');
const kidTeeth = Say('سناني', 'My teeth');
const kidFace = Say('وشّي وإيديّ', 'Face and hands');
const kidShowerWord = Say('دُش', 'A shower');
const kidStudyWord = Say('أذاكر', 'Study');
const kidPack = Say('نجهّز الشنطة', 'Pack the bag');

/// Stories a child is likely to have read, to pick a name with one tap.
const kidStoryNames = [
  Say('قصة نوح', 'Nuh'), Say('قصة إبراهيم', 'Ibrahim'), Say('قصة يوسف', 'Yusuf'), Say('قصة موسى', 'Musa'), Say('قصة يونس', 'Yunus'), //
  Say('قصة سليمان', 'Sulayman'), Say('قصة صالح', 'Salih'), Say('أصحاب الكهف', 'The cave'), Say('أصحاب الفيل', 'The elephant'),
];

const kidBoy = Say('أنا ولد', 'I am a boy'), kidGirl = Say('أنا بنت', 'I am a girl');
const kidFull = Say('الحيطة مليانة.\nنزّل واحدة الأول.', 'The wall is full.\nTake one down first.', 'الحيطة مليانة.\nنزّلي واحدة الأول.');
const kidHear = Say('اسمع', 'Listen');

/// What each thing in the room is called, for whoever hears the screen.
const kidPlaceNames = <String, Say>{
  'boy': kidBoy,
  'girl': kidGirl,
  'coach': Say('المرشد', 'The coach'),
  'toy': Say('لعبة على الأرض', 'A toy on the floor'),
  'teddy': Say('الدبدوب', 'Teddy'),
  'lantern': Say('فانوس {p}', "{p}'s lantern"),
  'bowl': Say('السمكة: اشرب مية', 'The fish: drink water', 'السمكة: اشربي مية'),
  'mushaf': Say('المصحف', 'The Quran'),
  'stories': Say('القصص', 'Stories'),
  'bag': Say('شنطة المدرسة', 'School bag'),
  'basket': Say('سبت الغسيل', 'Washing basket'),
  'basin': Say('الحوض', 'The basin'),
  'table': Say('الترابيزة', 'The table'),
  'box': Say('صندوق اللعب', 'The toy box'),
  'jar': Say('حصالة البيت', 'The house jar'),
  'seasonJar': Say('برطمان الموسم', 'The season\'s jar'),
  'timetable': Say('الجدول', 'The timetable'),
  'wall': Say('رسمتي', 'My drawing'),
  'bed': Say('السرير', 'The bed'),
  'tent': Say('الخيمة', 'The tent'),
  'tree': Say('صورة العيلة', "The family's picture"),
};
