import '../logic/companion.dart' show Say;

/// What a body may ask to be spared. It changes the moves offered, and is kept
/// on this phone only.
enum Sore { back, knee, shoulder }

/// How a move is drawn: from its first position to its last.
enum MoveFigure { walk, run, climb, squat, lunge, hinge, bridge, push, wallPush, press, pressOut, overhead, pull, row, raise, plank, deadBug, birdDog, legs, swim, circles, catCamel, foldForward, quad, chest, hips, child }

/// One movement: its name as the machine or the book has it, and how it is
/// done in a line.
class SportMove {
  final Say name, how;
  final MoveFigure figure;

  /// The easier one, for any day.
  final String? lighter;

  /// When it has become easy.
  final Say? harder;

  /// What takes its place for a sore back, knee or shoulder; '' leaves it out.
  final Map<Sore, String> instead;
  const SportMove(this.name, this.how, this.figure, {this.lighter, this.harder, this.instead = const {}});
}

/// Every movement of the plans, by id.
///
/// Substitutes were checked against published advice: for the back, bridges,
/// planks, bird dogs and dead bugs rather than deadlifts and deep squats (UCI
/// Health); for the knee, no full squats or lunges, and shallow presses (NSCA);
/// for the shoulder, nothing pressed overhead, no deep push-ups, no lateral
/// raises (Baptist Health).
const sportMoves = <String, SportMove>{
  // ------------------------------------------------------------- on the feet
  'walk': SportMove(Say('مشي', 'Walk'), Say('خطوة مريحة، وتقدر تتكلم جمل كاملة.', 'An easy pace: you can speak in full sentences.'), MoveFigure.walk),
  'brisk': SportMove(Say('مشي سريع', 'Brisk walk'), Say('نفسك أسرع، ولسه تقدر تتكلم.', 'Breathing faster, still able to talk.'), MoveFigure.walk, lighter: 'walk'),
  'hill': SportMove(Say('مشاية بميل', 'Incline walk'), Say('من غير ما تتسند على المشاية. لو السمانة شدّت، قلّل الميل.', 'Without leaning on the rails. If your calves pull, lower the incline.'), MoveFigure.climb, lighter: 'walk', instead: {Sore.knee: 'walk'}),
  'stairs': SportMove(Say('سلالم', 'Stairs'), Say('طلوع بهدوء، والنزول على مهل وإيد على الدرابزين.', 'Up calmly, down slowly with a hand on the rail.'), MoveFigure.climb, lighter: 'walk', instead: {Sore.knee: 'walk'}),
  'jog': SportMove(Say('جري خفيف ومشي', 'Easy run and walk'), Say('جري بطيء كفاية إنك تتكلم وانت بتجري.', 'Run slowly enough to talk.', 'جري بطيء كفاية إنك تتكلمي وانتي بتجري.'), MoveFigure.run, lighter: 'brisk', instead: {Sore.knee: 'bike'}),
  'bike': SportMove(Say('عجلة', 'Cycling'), Say('مقاومة خفيفة لمتوسطة، والركبة ما تتفردش للآخر.', 'Light to medium resistance; the knee never locks straight.'), MoveFigure.legs),

  // ------------------------------------------------------------------- legs
  'chairSquat': SportMove(Say('سكوات على كرسي', 'Chair squat'), Say('نزول لحد ما تلمس الكرسي، وطلوع بالكعبين.', 'Down until you touch the chair, up through the heels.'), MoveFigure.squat,
      lighter: 'chairSquatHeld', harder: Say('نزول بطيء 3 ثواني', 'Take 3 seconds down'), instead: {Sore.knee: 'halfSquat'}),
  'chairSquatHeld': SportMove(Say('سكوات على كرسي مع سند الترابيزة', 'Chair squat holding a table'), Say('إيد على الترابيزة، ونزول على مهل.', 'A hand on the table, slowly down.'), MoveFigure.squat, instead: {Sore.knee: 'halfSquat'}),
  'halfSquat': SportMove(Say('سكوات لنص المدى', 'Half squat'), Say('نزول لنص المسافة بس، وقبل أي ألم.', 'Only half way down, and never into pain.'), MoveFigure.squat, lighter: 'bridge'),
  'gobletSquat': SportMove(Say('سكوات بدمبل (Goblet Squat)', 'Goblet squat'), Say('الدمبل قدام الصدر، والضهر مفرود.', 'The dumbbell at your chest, back long.'), MoveFigure.squat,
      lighter: 'legPress', instead: {Sore.knee: 'halfSquat', Sore.back: 'legPress'}),
  'squat': SportMove(Say('سكوات أو Goblet تقيل', 'Squat, or a heavy goblet'), Say('الضهر مفرود طول الحركة. لو اتنى، الوزن تقيل.', 'Back long all the way. If it rounds, the weight is too much.'), MoveFigure.squat,
      lighter: 'gobletSquat', instead: {Sore.knee: 'halfSquat', Sore.back: 'legPress'}),
  'legPress': SportMove(Say('ضغط رجل (Leg Press)', 'Leg press'), Say('الضهر لازق في الكرسي. والركبة تتني على قد ما ترتاح.', 'Back flat on the seat. Bend the knee only as far as is comfortable.'), MoveFigure.legs, lighter: 'bridge'),
  'splitSquat': SportMove(Say('سبليت سكوات (Split Squat)', 'Split squat'), Say('رجل قدام ورجل ورا، ونزول مستقيم لتحت.', 'One foot ahead, one behind, straight down.'), MoveFigure.lunge, lighter: 'halfSquat', instead: {Sore.knee: 'bridge'}),
  'lunge': SportMove(Say('لانج لورا', 'Reverse lunge'), Say('خطوة لورا ونزول بهدوء، والصدر مرفوع.', 'A step back and calmly down, chest up.'), MoveFigure.lunge,
      lighter: 'lungeHeld', harder: Say('بشنطة كتب على الضهر', 'With a bag of books'), instead: {Sore.knee: 'bridge'}),
  'lungeHeld': SportMove(Say('لانج لورا مع سند الحيطة', 'Reverse lunge at a wall'), Say('إيد على الحيطة، ونزول لنص المسافة.', 'A hand on the wall, half way down.'), MoveFigure.lunge, instead: {Sore.knee: 'bridge'}),
  'walkingLunge': SportMove(Say('لانج ماشي (Walking Lunges)', 'Walking lunges'), Say('خطوة طويلة، والركبة اللي ورا قريبة من الأرض.', 'A long step, the back knee near the floor.'), MoveFigure.lunge, lighter: 'lungeHeld', instead: {Sore.knee: 'hipThrust'}),
  'stepUp': SportMove(Say('طلوع صندوق (Step-ups)', 'Step-ups'), Say('القدم كلها على الصندوق، والنزول ببطء.', 'The whole foot on the box, slowly down.'), MoveFigure.climb, lighter: 'halfSquat', instead: {Sore.knee: 'bridge'}),
  'bridge': SportMove(Say('جسر الحوض', 'Glute bridge'), Say('رفع الحوض بعضلة المؤخرة، وثانية فوق.', 'Lift the hips with the glutes, a second at the top.'), MoveFigure.bridge, harder: Say('برجل واحدة', 'On one leg')),
  'hipThrust': SportMove(Say('Hip Thrust', 'Hip thrust'), Say('الكتف على البنش، والضلوع لتحت وانت فوق.', 'Shoulders on the bench, ribs down at the top.', 'الكتف على البنش، والضلوع لتحت وانتي فوق.'), MoveFigure.bridge, lighter: 'bridge'),
  'rdl': SportMove(Say('رومانيان ديدلفت بدمبلز', 'Romanian deadlift'), Say('الحوض يرجع لورا، والدمبلز قريبة من الرجل، والضهر مفرود.', 'Hips back, dumbbells close to the legs, back long.'), MoveFigure.hinge, lighter: 'hipThrust', instead: {Sore.back: 'hipThrust'}),
  'legCurl': SportMove(Say('ثني رجل (Leg Curl)', 'Leg curl'), Say('الحركة على مهل في الراجعة.', 'Slowly on the way back.'), MoveFigure.legs, lighter: 'bridge'),
  'calf': SportMove(Say('سمانة (Calf Raise)', 'Calf raise'), Say('طلوع على المشط، وثانية فوق.', 'Up on the toes, a second at the top.'), MoveFigure.walk),
  'backExtension': SportMove(Say('Back Extension خفيف', 'Light back extension'), Say('طلوع لحد ما الجسم يبقى خط واحد، من غير تقويس.', 'Up until the body is one line, no arching.'), MoveFigure.hinge, lighter: 'birdDog', instead: {Sore.back: 'birdDog'}),

  // --------------------------------------------------------------- pushing
  'pushUp': SportMove(Say('ضغط', 'Push-up'), Say('الجسم خط واحد، والكوع قريب من الجنب.', 'The body in one line, elbows near the sides.'), MoveFigure.push,
      lighter: 'wallPush', harder: Say('الرجلين على الكنبة', 'Feet on the sofa'), instead: {Sore.shoulder: 'tablePush'}),
  'tablePush': SportMove(Say('ضغط على ترابيزة', 'Push-up on a table'), Say('إيدك على حافة ثابتة، ونزول لحد ما الكتف مرتاح.', 'Hands on a steady edge, down only as far as the shoulder likes.'), MoveFigure.wallPush, lighter: 'wallPush'),
  'wallPush': SportMove(Say('ضغط على الحيطة', 'Wall push-up'), Say('خطوة بعيد عن الحيطة، والجسم خط واحد.', 'A step from the wall, the body in one line.'), MoveFigure.wallPush),
  'chestPress': SportMove(Say('ضغط صدر مكنة (Chest Press)', 'Chest press machine'), Say('المقبض في مستوى نص الصدر.', 'Handles level with the middle of the chest.'), MoveFigure.press, lighter: 'tablePush', instead: {Sore.shoulder: 'tablePush'}),
  'benchPress': SportMove(Say('بنش أو مكنة صدر', 'Bench or chest press'), Say('الكتف لورا ولتحت، وحد يسندك مع البار.', 'Shoulders back and down, and someone to spot the bar.'), MoveFigure.press, lighter: 'chestPress', instead: {Sore.shoulder: 'tablePush'}),
  'inclinePress': SportMove(Say('صدر مايل بدمبلز (Incline)', 'Incline dumbbell press'), Say('ميل بسيط للبنش، ونزول لحد مستوى الصدر.', 'A slight incline, down to chest level.'), MoveFigure.press, lighter: 'chestPress', instead: {Sore.shoulder: 'tablePush'}),
  'shoulderPress': SportMove(Say('كتف وانت قاعد (Shoulder Press)', 'Seated shoulder press', 'كتف وانتي قاعدة (Shoulder Press)'), Say('الضهر مسنود، والوزن خفيف في الأول.', 'Back supported, light at first.'), MoveFigure.overhead, lighter: 'lateralRaise', instead: {Sore.shoulder: ''}),
  'arnoldPress': SportMove(Say('Arnold Press', 'Arnold press'), Say('لفّة هادية وانت طالع.', 'A calm turn on the way up.', 'لفّة هادية وانتي طالعة.'), MoveFigure.overhead, lighter: 'lateralRaise', instead: {Sore.shoulder: ''}),
  'lateralRaise': SportMove(Say('رفرفة جانبي (Lateral Raise)', 'Lateral raise'), Say('وزن خفيف، ولحد مستوى الكتف بس.', 'Light, and only to shoulder height.'), MoveFigure.raise, instead: {Sore.shoulder: ''}),
  'arms': SportMove(Say('باي وتراي', 'Biceps and triceps'), Say('الكوع ثابت مكانه.', 'Elbows stay where they are.'), MoveFigure.raise),

  // --------------------------------------------------------------- pulling
  'pulldown': SportMove(Say('سحب لتحت (Lat Pulldown)', 'Lat pulldown'), Say('البار لقدام الصدر، مش ورا الرقبة.', 'The bar to the chest, never behind the neck.'), MoveFigure.pull, lighter: 'bandPulldown', instead: {Sore.shoulder: 'neutralPulldown'}),
  'neutralPulldown': SportMove(Say('سحب لتحت بقبضة محايدة', 'Neutral-grip pulldown'), Say('كف الإيد يبص على كف الإيد.', 'Palms facing each other.'), MoveFigure.pull, lighter: 'bandPulldown'),
  'bandPulldown': SportMove(Say('سحب بأستيك (Band Pulldown)', 'Band pulldown'), Say('الأستيك مربوط في حاجة ثابتة.', 'The band tied to something steady.'), MoveFigure.pull),
  'pullUp': SportMove(Say('عقلة بمساعدة (Assisted Pull-up)', 'Assisted pull-up'), Say('المساعدة على قد ما تخلّص العدد.', 'As much help as it takes to finish the set.'), MoveFigure.pull, lighter: 'pulldown', instead: {Sore.shoulder: 'neutralPulldown'}),
  'row': SportMove(Say('سحب قاعد (Cable Row)', 'Seated cable row'), Say('الكوع لورا والصدر مفتوح، من غير ما الضهر يتهز.', 'Elbows back, chest open, no rocking.'), MoveFigure.row, lighter: 'chestRow', instead: {Sore.back: 'chestRow'}),
  'chestRow': SportMove(Say('سحب والصدر مسنود', 'Chest-supported row'), Say('الصدر على البنش، فالضهر مرتاح.', 'The chest on the bench, so the back rests.'), MoveFigure.row),
  'oneArmRow': SportMove(Say('سحب بإيد واحدة', 'One-arm row'), Say('إيد وركبة على البنش، والدمبل للجنب.', 'A hand and a knee on the bench, the dumbbell to your side.'), MoveFigure.row, lighter: 'chestRow', instead: {Sore.back: 'chestRow'}),
  'towelRow': SportMove(Say('سحب بالفوطة على الباب', 'Towel row at a door'), Say('الباب مقفول ناحيتك علشان ما يتفتحش، وتجربة بحمل خفيف الأول.', 'The door shut towards you so it cannot open, and a light try first.'), MoveFigure.row,
      lighter: 'towelRowEasy', harder: Say('ميل أكتر', 'Lean further')),
  'towelRowEasy': SportMove(Say('سحب بالفوطة، جسم أقرب للعمودي', 'Towel row, standing taller'), Say('نفس الحركة بميل بسيط، والباب مقفول ناحيتك.', 'The same with a small lean, the door shut towards you.'), MoveFigure.row),

  // ---------------------------------------------------------------- middle
  'plank': SportMove(Say('بلانك', 'Plank'), Say('الجسم خط واحد، والنفس ماشي.', 'One straight line, and keep breathing.'), MoveFigure.plank, lighter: 'kneePlank', harder: Say('رفع إيد بالتبادل', 'Lift one hand in turn'), instead: {Sore.shoulder: 'deadBug'}),
  'kneePlank': SportMove(Say('بلانك على الركب', 'Plank on the knees'), Say('من الركبة للكتف خط واحد.', 'One line from knee to shoulder.'), MoveFigure.plank, instead: {Sore.shoulder: 'deadBug', Sore.knee: 'deadBug'}),
  'deadBug': SportMove(Say('Dead Bug', 'Dead bug'), Say('الضهر لازق في الأرض، وإيد مع الرجل العكسية.', 'Back on the floor, an arm with the opposite leg.'), MoveFigure.deadBug),
  'birdDog': SportMove(Say('Bird Dog', 'Bird dog'), Say('إيد لقدام والرجل العكسية لورا، من غير ما الوسط يلف.', 'An arm ahead and the opposite leg back, hips level.'), MoveFigure.birdDog, lighter: 'birdDogHands', harder: Say('ثبات 3 ثواني', 'Hold for 3 seconds')),
  'birdDogHands': SportMove(Say('Bird Dog بالإيدين بس', 'Bird dog, arms only'), Say('إيد لقدام، والركبتين مكانهم.', 'One arm ahead, knees where they are.'), MoveFigure.birdDog),
  'pallof': SportMove(Say('Pallof Press', 'Pallof press'), Say('الأستيك أو الكيبل يشد لجنب، والوسط ثابت.', 'The cable pulls sideways, the middle stays still.'), MoveFigure.pressOut, lighter: 'deadBug'),

  // ----------------------------------------------------------------- water
  'waterWalk': SportMove(Say('مشي في المية', 'Walking in the water'), Say('المية لحد الصدر، والرجل تلمس الأرض.', 'Chest deep, feet on the floor.'), MoveFigure.walk),
  'kick': SportMove(Say('رفس على الحافة', 'Kicking at the wall'), Say('رجل مفرودة وحركة صغيرة.', 'Long legs, small kicks.'), MoveFigure.swim),
  'board': SportMove(Say('لوح طفو', 'With a kickboard'), Say('عرض الحمام، والوش في المية شوية بشوية.', 'Across the pool, the face in little by little.'), MoveFigure.swim),
  'breathe': SportMove(Say('تنفس في المية', 'Breathing in the water'), Say('زفير تحت المية، وشهيق فوق.', 'Out under the water, in above it.'), MoveFigure.swim),
  'swim': SportMove(Say('سباحة', 'Swim'), Say('على مهل، والنفس أهم من السرعة.', 'Slowly: breath before speed.'), MoveFigure.swim, lighter: 'waterWalk'),
  'swimFast': SportMove(Say('سباحة أسرع', 'Swim, faster'), Say('أسرع شوية، والشكل زي ما هو.', 'A little faster, the same form.'), MoveFigure.swim, lighter: 'swim'),
  'swimLegs': SportMove(Say('رجلين بس', 'Legs only'), Say('مع لوح الطفو.', 'With the board.'), MoveFigure.swim),
  'swimDrill': SportMove(Say('تقنية', 'Technique'), Say('إيد إيد، والتركيز على الشكل.', 'One arm at a time, mind the form.'), MoveFigure.swim, lighter: 'swim'),

  // ------------------------------------------------- warming up, stretching
  'march': SportMove(Say('مشي في المكان', 'March on the spot'), Say('بالراحة، والدراعات تتحرك.', 'Easily, arms moving.'), MoveFigure.walk),
  'shoulderCircles': SportMove(Say('دوران كتف', 'Shoulder circles'), Say('لورا أكتر من قدام.', 'More back than forward.'), MoveFigure.circles),
  'hipCircles': SportMove(Say('دوران حوض', 'Hip circles'), Say('دواير واسعة وهادية.', 'Wide and calm.'), MoveFigure.circles),
  'catCamel': SportMove(Say('قطة وجمل', 'Cat and camel'), Say('الضهر يعلى ويوطى مع النفس.', 'The back up and down with the breath.'), MoveFigure.catCamel),
  'sideSteps': SportMove(Say('خطوات جانبية', 'Side steps'), Say('ركبة متنية بسيط.', 'Knees a little bent.'), MoveFigure.lunge),
  'hamstring': SportMove(Say('فخذ خلفي', 'Hamstring stretch'), Say('رجل مفرودة وميل من الحوض.', 'One leg long, lean from the hips.'), MoveFigure.foldForward),
  'quad': SportMove(Say('فخذ أمامي', 'Quad stretch'), Say('إيد على الحيطة، والكعب للحوض.', 'A hand on the wall, heel to the hip.'), MoveFigure.quad),
  'chestStretch': SportMove(Say('صدر على الباب', 'Chest at a door'), Say('الدراع على حلق الباب، وخطوة لقدام.', 'The forearm on the frame, a step ahead.'), MoveFigure.chest),
  'hipStretch': SportMove(Say('حوض', 'Hip stretch'), Say('كعب على الركبة التانية وانت قاعد على كرسي.', 'An ankle on the other knee, sitting on a chair.', 'كعب على الركبة التانية وانتي قاعدة على كرسي.'), MoveFigure.hips),
  'eveningStretch': SportMove(Say('إطالة', 'Stretch'), Say('فخذ خلفي وصدر وحوض، نص دقيقة لكل واحدة.', 'Hamstrings, chest and hips, half a minute each.'), MoveFigure.foldForward),
  'childPose': SportMove(Say('ضهر (وضع الطفل)', 'Back (child\'s pose)'), Say('الحوض على الكعبين والدراعات لقدام.', 'Hips to the heels, arms ahead.'), MoveFigure.child),
};
