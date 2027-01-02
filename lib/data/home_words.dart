import '../logic/companion.dart' show Say;
import '../logic/kid_age.dart';
import '../logic/kid_room.dart';

/// The words of the family's ages and its tree. To a girl or a woman where it
/// makes a difference.

// ------------------------------------------------------------- a child's day

/// Each thing as a line of the day's list, for whoever keeps it themselves.
const deedLines = <KidDeed, Say>{
  KidDeed.prayer: Say('صلاة {p}', '{p} prayer'),
  KidDeed.water: Say('اشرب مية', 'Drink water', 'اشربي مية'),
  KidDeed.bed: Say('رتّب سريرك', 'Make your bed', 'رتّبي سريرك'),
  KidDeed.teethAm: Say('اغسل سنانك', 'Brush your teeth', 'اغسلي سنانك'),
  KidDeed.teethPm: Say('اغسل سنانك قبل النوم', 'Brush your teeth before bed', 'اغسلي سنانك قبل النوم'),
  KidDeed.clothes: Say('الهدوم في الغسيل', 'Clothes in the wash'),
  KidDeed.bag: Say('جهّز شنطة {d}', "Pack {d}'s bag", 'جهّزي شنطة {d}'),
  KidDeed.study: Say('المذاكرة', 'Study'),
  KidDeed.training: Say('التمرين', 'Practice'),
  KidDeed.tidy: Say('رتّب أوضتك', 'Tidy your room', 'رتّبي أوضتك'),
  KidDeed.quran: Say('وردك من القرآن', 'Your Quran reading'),
  KidDeed.adhkarAm: Say('أذكار الصباح', 'Morning adhkar'),
  KidDeed.adhkarPm: Say('أذكار المساء', 'Evening adhkar'),
  KidDeed.adhkarSleep: Say('أذكار النوم', 'Adhkar before sleep'),
  KidDeed.story: Say('اقرا شوية', 'Read a little', 'اقري شوية'),
};
const myDay = Say('يومي', 'My day');
const dayClear = Say('خلّصت اللي عليك دلوقتي. الوقت ليك.', 'Nothing left for now. The time is yours.', 'خلّصتي اللي عليكي دلوقتي. الوقت ليكي.');
const addMine = Say('أضيف حاجة', 'Add something');
const addMineAsk = Say('عايز تفتكر إيه النهارده؟', 'What do you want to remember today?', 'عايزة تفتكري إيه النهارده؟');
const keepIt = Say('اكتبها', 'Write it down', 'اكتبيها');
const timetable = Say('جدولي', 'My timetable');
const myTree = Say('شجرتنا', 'Our tree');
const treeAsk = Say('دي عيلتك{n}.\nنشوفهم؟', 'This is your family{n}.\nShall we see them?');
const treeSee = Say('نشوف عيلتي', 'See my family');
const grownDoor = Say('للكبار', 'For grown-ups');

// ------------------------------------------------------------------ the roof

const onRoof = Say('على السطح', 'On the roof');
const roofCalm = Say('قريب منهم، ولوحدك.', 'Near them, and by yourself.', 'قريبة منهم، ولوحدك.');
const roofNext = Say('{p} الساعة {t}.', '{p} at {t}.');
const roofNow = Say('{p} دخل.', "It's time for {p}.");
const roofPrayed = Say('صلّيت', 'I prayed');
const roofPray = Say('صلّيت {p}', 'I prayed {p}');
const roofDiary = Say('اكتب في كراستي', 'Write in my notebook');
const roofRoom = Say('أوضتي', 'My room');
const roofBack = Say('السطح', 'The roof');
const diaryTitle = Say('كراستي', 'My notebook');
const diaryHint = Say('اكتب اللي في بالك...', 'Write what is on your mind...', 'اكتبي اللي في بالك...');
const diaryKept = Say('بيتحفظ لوحده في حساب البيت.', "It's kept by itself, in the home's account.");
const diaryBefore = Say('اللي قبل كده', 'Before');

// --------------------------------------------------------- what parents keep

const keeperTitle = Say('صفحة الكبار', "The grown-ups' page");
const keeperHow = Say('عنده كام سنة؟', 'How old?');
const keeperHowHer = Say('عندها كام سنة؟', 'How old?');
const keeperHowPlain = Say('الطفل عنده كام سنة؟', 'How old is the child?');
const yearsOne = Say('{n} سنين', '{n} years'), yearsMany = Say('{n} سنة', '{n} years');
const bornIn = Say('مواليد {y}', 'Born in {y}');
const ageSays = {
  KidAge.little: Say('روضة: يشوف ويسمع، من غير قراية.', 'Kindergarten: sees and hears, nothing to read.'),
  KidAge.small: Say('أولى لتالتة: سطر قصير، وزرار واحد كبير.', 'Grades 1 to 3: a short line and one big button.'),
  KidAge.big: Say('رابعة لسادسة: يومه قايمة، وهو اللي بيمشّيها.', 'Grades 4 to 6: the day is a list, and it is theirs to run.'),
  KidAge.teen: Say('إعدادي وبعدها: مكان هادي على السطح، وكراسة.', 'Grade 7 and up: a quiet place on the roof, and a notebook.'),
};
const ageSaysHer = {
  KidAge.little: Say('روضة: تشوف وتسمع، من غير قراية.', 'Kindergarten: sees and hears, nothing to read.'),
  KidAge.small: Say('أولى لتالتة: سطر قصير، وزرار واحد كبير.', 'Grades 1 to 3: a short line and one big button.'),
  KidAge.big: Say('رابعة لسادسة: يومها قايمة، وهي اللي بتمشّيها.', 'Grades 4 to 6: the day is a list, and it is hers to run.'),
  KidAge.teen: Say('إعدادي وبعدها: مكان هادي على السطح، وكراسة.', 'Grade 7 and up: a quiet place on the roof, and a notebook.'),
};
const ageNone = Say('لسه من غير سنة: الأوضة زي ما هي.', 'No year yet: the room stays as it is.');
const agePick = Say('اختار السن', 'Pick the age', 'اختاري السن');
const ageClear = Say('رجّعها زي ما كانت', 'Put it back as it was', 'رجّعيها زي ما كانت');
const keeperWhose = Say('الأوضة بتاعة', 'The room is for a'), aBoy = Say('ولد', 'boy'), aGirl = Say('بنت', 'girl');
const keeperHair = Say('شكلها', 'How she looks'), hairScarf = Say('بطرحة', 'With a scarf'), hairPlaits = Say('بضفاير', 'With plaits');
const keeperWho = Say('في «أهلي» يبقى مين؟', 'Who is he among «My people»?'), keeperWhoHer = Say('في «أهلي» تبقى مين؟', 'Who is she among «My people»?');
const whoNone = Say('مش مكتوب', 'Not written there');
const keeperSide = Say('«أهلي» اللي هنا أهل مين؟', 'Whose people are these?'), sideDad = Say('بابا', 'Dad'), sideMum = Say('ماما', 'Mum');
const keeperCode = Say('رقم للباب', 'A number for the door');
const codeOff = Say('دلوقتي على الباب عملية حساب صغيرة.', 'For now a small sum stands at the door.');
const codeOn = Say('الباب بيفتح برقمك. لو نسيته، اخرج من الحساب وادخل تاني.', 'The door opens with your number. If you forget it, sign out and in again.', 'الباب بيفتح برقمك. لو نسيتيه، اخرجي من الحساب وادخلي تاني.');
const codeSet = Say('حط رقم', 'Set a number', 'حطي رقم'), codeDrop = Say('شيل الرقم', 'Remove it', 'شيلي الرقم'), codeNew = Say('اكتب أربع أرقام', 'Type four digits', 'اكتبي أربع أرقام'), codeAgain = Say('اكتبهم تاني', 'Type them again', 'اكتبيهم تاني');
const codeDiffers = Say('مش زي بعض. من الأول.', "They don't match. Once more.");
const keeperAll = Say('كل الإعدادات', 'All settings'), keeperSwap = Say('ارجع لصفحتي', 'Back to my own pages', 'ارجعي لصفحتي');
const keeperCards = Say('يوم الطفل كروت', "The child's day as cards");
const keeperLink = Say('سنّه وشكل أوضته', 'Their age and room');

const doorAsk = Say('الباب ده للكبار', 'This door is for grown-ups');
const doorSum = Say('{a} × {b} كام؟', 'What is {a} × {b}?');
const doorCode = Say('اكتب رقمك', 'Type your number', 'اكتبي رقمك');
const doorNo = Say('لأ، مش ده.', 'Not that one.');
const doorForgot = Say('نسيته', 'I forgot it');
const doorForgotLine = Say('اخرج من الحساب وادخل تاني، والرقم هيتشال. كل حاجة محفوظة.', 'Sign out and in again and the number goes. Everything is kept.', 'اخرجي من الحساب وادخلي تاني، والرقم هيتشال. كل حاجة محفوظة.');
const doorSignOut = Say('اخرج من الحساب', 'Sign out', 'اخرجي من الحساب');

// ------------------------------------------------------------------ the tree

const treeMine = Say('شجرة عيلتي', 'My family tree'), treeOf = Say('شجرة {n}', "{n}'s tree");
const treeSee2 = Say('شوف الشجرة', 'See the tree', 'شوفي الشجرة');
const treeFromMe = Say('من عندي', 'From me'), treeFrom = Say('من عند {n}', 'From {n}');
const treeHis = Say('بيت أبو بابا', "Dad's family"), treeHers = Say('بيت أبو ماما', "Mum's family");
const treeWith = Say('ومعاهم', 'And with them');
const treeAskCousin = Say('{n} ابن مين؟', 'Whose son is {n}?'), treeAskCousinHer = Say('{n} بنت مين؟', 'Whose daughter is {n}?');
const treeAskElder = Say('{n} أبو مين؟', 'Whose father is {n}?'), treeAskElderHer = Say('{n} أم مين؟', 'Whose mother is {n}?');
const treeAskWhy = Say('كلمة واحدة، ومكانه يتعرف في الشجرة.', 'One word, and the tree knows his place.'), treeAskWhyHer = Say('كلمة واحدة، ومكانها يتعرف في الشجرة.', 'One word, and the tree knows her place.');
const treeLater = Say('مش دلوقتي', 'Not now');
const treeEmpty = Say('الشجرة بتكبر من «أهلي». ضيف أول واحد.', 'The tree grows from «My people». Add the first one.', 'الشجرة بتكبر من «أهلي». ضيفي أول واحد.');
const treeAdd = Say('ضيف حد', 'Add someone', 'ضيفي حد'), treeEdit = Say('عدّل', 'Edit', 'عدّلي');
const callsHim = Say('كل واحد يناديه', 'What each calls him'), callsHer = Say('كل واحد يناديها', 'What each calls her');
const mercyHim = Say('الله يرحمه', 'May Allah have mercy on him'), mercyHer = Say('الله يرحمها', 'May Allah have mercy on her');
const sheetCousin = Say('ابن مين؟', 'Whose son?'), sheetCousinHer = Say('بنت مين؟', 'Whose daughter?');
const sheetElder = Say('أبو مين؟', 'Whose father?'), sheetElderHer = Say('أم مين؟', 'Whose mother?'), ofDad = Say('بابا', "Dad's"), ofMum = Say('ماما', "Mum's");
const cousinOf = {
  'paternalUncle': Say('عمي', "Dad's brother"),
  'paternalAunt': Say('عمتي', "Dad's sister"),
  'maternalUncle': Say('خالي', "Mum's brother"),
  'maternalAunt': Say('خالتي', "Mum's sister"),
};
const familyFaces = Say('عيلتي', 'My family');

// --------------------------------------------------------- the simple home

const simpleTitle = Say('الشكل البسيط', 'The simple look');
const simpleSub = Say('وشوش كبيرة وكلام قليل، لتيتة وجدو.', 'Large faces and few words, for grandparents.');
const simpleTell = Say('احكي', 'Tell a story'), simpleTelling = Say('سامعك...', "I'm listening...", 'سامعاك...');
const simpleHear = Say('اسمع حكايتك', 'Hear your story', 'اسمعي حكايتك');
const simpleKept = Say('على الموبايل ده', 'On this phone');
const simpleCalled = Say('كلّمته', 'I called him'), simpleCalledHer = Say('كلّمتها', 'I called her');
const simpleDone = Say('اتكلمنا النهارده', 'We spoke today');
const simpleAll = Say('الكل', 'Everyone');
const simpleMore = Say('باقي الكراسة', 'The rest of the notebook');
const simpleAdd = Say('ضيف أهلك', 'Add your people', 'ضيفي أهلك');

// ----------------------------------------------------------- the wardrobe
const wearChange = Say('غيّر الشكل', 'Change the look');
const wearMe = Say('أغيّر شكلي', 'Change my look');
const wearCoach = Say('نغيّر لبس المرشد', 'Dress the coach', 'نغيّر لبس المرشدة');
const wearMine = Say('شكلي ولبسي', 'My look');
const wearCoachs = Say('لبس المرشد', "The coach's clothes", 'لبس المرشدة');
const wearParts = [Say('اللبس', 'Clothes'), Say('على الراس', 'On the head'), Say('الوش', 'Face')];
const wearScarf = Say('الطرحة', 'Scarf');
const wearBack = Say('رجّعه زي ما كان', 'As it was');
const wearDone = Say('تمام كده', 'Looks good');
const wearMore = Say('تفاصيل أكتر', 'More details');
const wearI = Say('أنا', 'Me');
const wearHe = Say('المرشد', 'The coach', 'المرشدة');
const wearBare = Say('من غير نضارة', 'No glasses');
