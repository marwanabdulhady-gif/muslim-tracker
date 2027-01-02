import 'package:flutter/material.dart';

import '../logic/companion.dart' show Say;
import 'sport_moves.dart';
import 'training_plans.dart';

/// "5 minutes", as Arabic counts them.
String arMinutes(int n) => switch (n) { 1 => 'دقيقة', 2 => 'دقيقتين', >= 3 && <= 10 => '$n دقايق', _ => '$n دقيقة' };

/// One line of a workout: a move, and how much of it.
class SportStep {
  final String move;
  final int sets, reps, repsTo, secs, secsTo, mins;
  final int rest; // seconds, after each set
  final bool each; // for each side
  final bool walk; // the walk at the end: the first to go when time is short
  final Say? as; // said instead of the numbers
  const SportStep(this.move, {this.sets = 1, this.reps = 0, this.repsTo = 0, this.secs = 0, this.secsTo = 0, this.mins = 0, this.rest = 0, this.each = false, this.walk = false, this.as});

  SportMove get what => sportMoves[move]!;

  /// Done set by set, with a rest between.
  bool get counted => mins == 0;

  SportStep copyWith({String? move, int? sets, int? rest}) =>
      SportStep(move ?? this.move, sets: sets ?? this.sets, reps: reps, repsTo: repsTo, secs: secs, secsTo: secsTo, mins: mins, rest: rest ?? this.rest, each: each, walk: walk, as: as);

  /// "10 to 12, each side".
  String once(String lang) {
    final ar = lang == 'ar';
    if (as != null) return as!.of(lang);
    if (mins > 0) return ar ? arMinutes(mins) : '$mins min';
    String span(int from, int to) => to > from ? (ar ? '$from لـ $to' : '$from–$to') : '$from';
    final n = secs > 0 ? '${span(secs, secsTo)} ${ar ? 'ثانية' : 's'}' : span(reps, repsTo);
    return each ? '$n ${ar ? 'لكل جنب' : 'each side'}' : n;
  }

  /// "3 sets of 10 to 12".
  String dose(String lang) => sets == 1
      ? once(lang)
      : lang == 'ar'
          ? '${sets == 2 ? 'مرتين' : '$sets مرات'}، كل مرة ${once(lang)}'
          : '$sets × ${once(lang)}';
}

/// One day's sport, whole and light. The light one is never "less": it's the
/// one for a day with little sleep or little time.
class Workout {
  final Say title;
  final int minutes, lightMinutes;
  final List<SportStep> steps, light;
  const Workout(this.title, this.minutes, this.steps, this.lightMinutes, this.light);

  /// On the feet or in the water, rather than set by set.
  bool get going => steps.every((s) => !s.counted || s.what.figure == MoveFigure.swim);
}

/// What someone wants from sport. It only decides which plan is offered first.
enum SportGoal {
  energy('home_body'),
  weight('walk_start'),
  strength('gym_full');

  final String first;
  const SportGoal(this.first);
}

const _sat = DateTime.saturday, _sun = DateTime.sunday, _mon = DateTime.monday, _tue = DateTime.tuesday, _wed = DateTime.wednesday, _thu = DateTime.thursday, _fri = DateTime.friday;

/// Before any set of moves; seven minutes.
const warmUp = [
  SportStep('march', mins: 2),
  SportStep('shoulderCircles', reps: 10),
  SportStep('hipCircles', reps: 10),
  SportStep('catCamel', reps: 10),
  SportStep('halfSquat', reps: 10),
  SportStep('sideSteps', reps: 10),
];

/// After it; five minutes.
const stretching = [
  SportStep('hamstring', secs: 30, each: true),
  SportStep('quad', secs: 30, each: true),
  SportStep('chestStretch', secs: 30, each: true),
  SportStep('hipStretch', secs: 30, each: true),
  SportStep('childPose', secs: 30),
];

/// Two minutes after each prayer.
const salahMoves = <String, SportStep>{
  'fajr': SportStep('chairSquat', reps: 10),
  'dhuhr': SportStep('wallPush', reps: 10),
  'asr': SportStep('bridge', reps: 15),
  'maghrib': SportStep('plank', sets: 2, secs: 30, rest: 30),
  'isha': SportStep('eveningStretch', mins: 2),
};

Say _min(int n) => Say('مشي $n دقيقة', 'Walk $n min');
List<SportStep> _walk(int n) => [SportStep('walk', mins: n)];

// ------------------------------------------------------------------ the gym

const _gymA = [
  SportStep('gobletSquat', sets: 3, reps: 10, repsTo: 12, rest: 90),
  SportStep('chestPress', sets: 3, reps: 10, repsTo: 12, rest: 90),
  SportStep('pulldown', sets: 3, reps: 10, repsTo: 12, rest: 90),
  SportStep('rdl', sets: 3, reps: 10, rest: 120),
  SportStep('row', sets: 2, reps: 12, rest: 60),
  SportStep('plank', sets: 3, secs: 20, secsTo: 40, rest: 45),
  SportStep('hill', mins: 10, walk: true, as: Say('10 دقايق بميل 3 لـ 6%', '10 min at 3–6%')),
];
const _gymB = [
  SportStep('legPress', sets: 3, reps: 12, rest: 90),
  SportStep('inclinePress', sets: 3, reps: 10, rest: 90),
  SportStep('pullUp', sets: 3, reps: 8, repsTo: 10, rest: 90),
  SportStep('hipThrust', sets: 3, reps: 12, rest: 90),
  SportStep('shoulderPress', sets: 2, reps: 10, rest: 90),
  SportStep('deadBug', sets: 3, reps: 8, each: true, rest: 45),
];
const _gymC = [
  SportStep('splitSquat', sets: 3, reps: 10, each: true, rest: 90),
  SportStep('pushUp', sets: 3, reps: 8, repsTo: 12, rest: 90),
  SportStep('oneArmRow', sets: 3, reps: 10, repsTo: 12, each: true, rest: 60),
  SportStep('rdl', sets: 3, reps: 10, rest: 120),
  SportStep('row', sets: 2, reps: 12, rest: 60),
  SportStep('plank', sets: 3, secs: 20, secsTo: 40, rest: 45),
  SportStep('hill', mins: 10, walk: true, as: Say('10 دقايق بميل 3 لـ 6%', '10 min at 3–6%')),
];
const _gymLight = [
  SportStep('gobletSquat', sets: 2, reps: 10, rest: 90),
  SportStep('chestPress', sets: 2, reps: 10, rest: 90),
  SportStep('pulldown', sets: 2, reps: 10, rest: 90),
  SportStep('plank', sets: 2, secs: 30, rest: 45),
  SportStep('walk', mins: 5, walk: true),
];
const _gym = [
  Workout(Say('جيم أ', 'Gym A'), 45, _gymA, 25, _gymLight),
  Workout(Say('جيم ب', 'Gym B'), 45, _gymB, 25, _gymLight),
  Workout(Say('جيم ج', 'Gym C'), 45, _gymC, 25, _gymLight),
];

/// The first three moves, twice each.
Workout _half(Say title, List<SportStep> steps) => Workout(title, 50, steps, 25, [for (final s in steps.take(3)) s.copyWith(sets: 2)]);

final _upperLower = [
  _half(const Say('علوي 1', 'Upper 1'), const [
    SportStep('benchPress', sets: 4, reps: 6, repsTo: 8, rest: 120),
    SportStep('row', sets: 4, reps: 8, rest: 120),
    SportStep('shoulderPress', sets: 3, reps: 8, repsTo: 10, rest: 90),
    SportStep('pulldown', sets: 3, reps: 10, rest: 90),
    SportStep('lateralRaise', sets: 3, reps: 12, repsTo: 15, rest: 60),
    SportStep('arms', sets: 2, reps: 12, rest: 60),
  ]),
  _half(const Say('سفلي 1', 'Lower 1'), const [
    SportStep('squat', sets: 4, reps: 6, repsTo: 8, rest: 120),
    SportStep('rdl', sets: 3, reps: 8, rest: 120),
    SportStep('walkingLunge', sets: 3, reps: 10, rest: 90),
    SportStep('legCurl', sets: 3, reps: 12, rest: 60),
    SportStep('calf', sets: 3, reps: 15, rest: 60),
    SportStep('pallof', sets: 3, reps: 10, each: true, rest: 45),
  ]),
  _half(const Say('علوي 2', 'Upper 2'), const [
    SportStep('inclinePress', sets: 4, reps: 8, rest: 120),
    SportStep('row', sets: 4, reps: 10, rest: 90),
    SportStep('arnoldPress', sets: 3, reps: 10, rest: 90),
    SportStep('pullUp', sets: 3, reps: 8, repsTo: 10, rest: 90),
    SportStep('arms', sets: 2, reps: 12, rest: 60),
  ]),
  _half(const Say('سفلي 2', 'Lower 2'), const [
    SportStep('legPress', sets: 4, reps: 10, rest: 120),
    SportStep('hipThrust', sets: 3, reps: 10, rest: 90),
    SportStep('stepUp', sets: 3, reps: 10, each: true, rest: 90),
    SportStep('backExtension', sets: 3, reps: 12, rest: 60),
    SportStep('deadBug', sets: 3, reps: 8, each: true, rest: 45),
  ]),
];

// ---------------------------------------------------------------- the others

const _home = [
  SportStep('chairSquat', sets: 3, reps: 12),
  SportStep('pushUp', sets: 3, reps: 8, repsTo: 10),
  SportStep('bridge', sets: 3, reps: 15),
  SportStep('towelRow', sets: 3, reps: 10),
  SportStep('lunge', sets: 3, reps: 8, each: true),
  SportStep('birdDog', sets: 3, reps: 8, each: true),
  SportStep('plank', sets: 3, secs: 20, secsTo: 40, rest: 90),
];
const _homeLight = [
  SportStep('chairSquat', sets: 2, reps: 10),
  SportStep('tablePush', sets: 2, reps: 8),
  SportStep('bridge', sets: 2, reps: 12),
  SportStep('plank', sets: 2, secs: 30, rest: 60),
];

const _faster = Say('5 مرات: 3 دقايق سريع و2 عادي', '5 times: 3 min fast, 2 easy');

List<Workout> _walks() => [
      for (var w = 1; w <= 12; w++)
        ...switch (w) {
          <= 4 => [
              for (var d = 0; d < 5; d++)
                Workout(_min(const [20, 25, 30, 30][w - 1]), const [20, 25, 30, 30][w - 1], [
                  ...switch (w) {
                    3 => const [SportStep('walk', mins: 13), SportStep('brisk', mins: 5), SportStep('walk', mins: 12)],
                    4 => const [SportStep('walk', mins: 7), SportStep('brisk', mins: 5), SportStep('walk', mins: 6), SportStep('brisk', mins: 5), SportStep('walk', mins: 7)],
                    _ => _walk(w == 1 ? 20 : 25),
                  },
                ], w <= 2 ? 10 : 15, _walk(w <= 2 ? 10 : 15)),
            ],
          <= 8 => () {
              final long = const [40, 45, 50, 60][w - 5];
              final steady = w <= 6 ? 35 : 40;
              final fast = Workout(const Say('مشي فواصل', 'Walk with bursts'), 30, const [SportStep('walk', mins: 3), SportStep('brisk', mins: 25, as: _faster), SportStep('walk', mins: 2)], 15, _walk(15));
              final even = Workout(_min(steady), steady, _walk(steady), 15, _walk(15));
              return [fast, even, fast, even, Workout(Say('مشي طويل $long دقيقة', 'Long walk, $long min'), long, _walk(long), 15, _walk(15))];
            }(),
          _ => () {
              final tilt = w - 6, floors = 2 + (w - 8) * 2, long = 60 + (w - 9) * 5; // 3 to 6%, 4 to 10 floors, 60 to 75
              final hill = Workout(const Say('مشاية بميل', 'Incline walk'), 35, [const SportStep('walk', mins: 5), SportStep('hill', mins: 25, as: Say('25 دقيقة، ميل $tilt%، سرعة 5', '25 min at $tilt%, 5 km/h')), const SportStep('walk', mins: 5)], 15, _walk(15));
              final stairs = Workout(const Say('مشي وسلالم', 'Walk and stairs'), 35, [const SportStep('walk', mins: 25), SportStep('stairs', mins: 10, as: Say('$floors أدوار على راحتك', '$floors floors, at your own pace'))], 15, _walk(15));
              return [hill, stairs, hill, stairs, Workout(Say('مشي طويل $long دقيقة', 'Long walk, $long min'), long, _walk(long), 15, _walk(15))];
            }(),
        },
    ];

const _runs = <(int, Say)>[
  (24, Say('8 مرات: دقيقة جري خفيف ودقيقتين مشي', '8 times: run 1 min, walk 2')),
  (25, Say('7 مرات: دقيقة ونص جري ودقيقتين مشي', '7 times: run 1½ min, walk 2')),
  (24, Say('6 مرات: دقيقتين جري ودقيقتين مشي', '6 times: run 2 min, walk 2')),
  (23, Say('5 مرات: 3 دقايق جري ودقيقة ونص مشي', '5 times: run 3 min, walk 1½')),
  (21, Say('3 مرات: 5 دقايق جري ودقيقتين مشي', '3 times: run 5 min, walk 2')),
  (19, Say('8 دقايق جري، 3 مشي، 8 جري', 'Run 8 min, walk 3, run 8')),
  (20, Say('12 دقيقة جري، 2 مشي، 6 جري', 'Run 12 min, walk 2, run 6')),
  (16, Say('16 دقيقة جري متواصل', 'Run 16 min without stopping')),
  (20, Say('20 دقيقة جري متواصل', 'Run 20 min without stopping')),
];

const _swimLight = [SportStep('swim', mins: 15, as: Say('15 دقيقة على مهل، أو مشي في المية', '15 slow minutes, or walking in the water'))];
const _swims = [
  Workout(
      Say('نتعوّد على المية', 'Getting used to the water'),
      30,
      [
        SportStep('waterWalk', mins: 10),
        SportStep('kick', sets: 6, secs: 30, rest: 30),
        SportStep('board', sets: 6, as: Say('عرض الحمام', 'one width'), rest: 30),
        SportStep('breathe', reps: 20),
      ],
      15,
      [SportStep('waterWalk', mins: 15)]),
  Workout(
      Say('سباحة 500 متر', 'Swim 500 m'),
      35,
      [
        SportStep('swim', sets: 4, as: Say('25 متر إحماء', '25 m to warm up'), rest: 30),
        SportStep('swim', sets: 8, as: Say('25 متر', '25 m'), rest: 45),
        SportStep('swimLegs', sets: 4, as: Say('25 متر', '25 m'), rest: 30),
        SportStep('swim', as: Say('100 متر تهدئة', '100 m, winding down')),
      ],
      15,
      _swimLight),
  Workout(
      Say('سباحة 800 متر', 'Swim 800 m'),
      40,
      [
        SportStep('swim', as: Say('200 متر إحماء', '200 m to warm up'), rest: 30),
        SportStep('swim', sets: 6, as: Say('50 متر', '50 m'), rest: 40),
        SportStep('swimFast', sets: 4, as: Say('25 متر', '25 m'), rest: 40),
        SportStep('swimDrill', sets: 4, as: Say('25 متر', '25 m'), rest: 30),
        SportStep('swim', as: Say('100 متر تهدئة', '100 m, winding down')),
      ],
      15,
      _swimLight),
];

final _afterPrayers = Workout(const Say('ركعات الحركة', 'A move after each prayer'), 10, salahMoves.values.toList(), 4, [salahMoves['dhuhr']!, salahMoves['asr']!]);

List<Workout> _mixed() => [
      for (var w = 1; w <= 12; w++) ...[
        Workout(const Say('مشي الصبح وجيم أ', 'A morning walk, then gym A'), 75, [const SportStep('walk', mins: 30, walk: true), ..._gymA.where((s) => !s.walk)], 25, _gymLight),
        _afterPrayers,
        Workout(const Say('مشي فواصل وجيم ب', 'Walk with bursts, then gym B'), 75, const [SportStep('brisk', mins: 25, as: _faster, walk: true), ..._gymB], 25, _gymLight),
        w <= 4 ? _swims[1] : _swims[2],
        Workout(const Say('مشي الصبح وجيم ج', 'A morning walk, then gym C'), 75, [const SportStep('walk', mins: 30, walk: true), ..._gymC.where((s) => !s.walk)], 25, _gymLight),
        _afterPrayers,
        Workout(Say('مشي طويل ${w <= 2 ? 45 : 60} دقيقة', 'Long walk, ${w <= 2 ? 45 : 60} min'), w <= 2 ? 45 : 60, _walk(w <= 2 ? 45 : 60), 15, _walk(15)),
      ],
    ];

List<T> _times<T>(int n, List<T> of) => [for (var i = 0; i < n; i++) ...of];

const _beginner = {'ar': 'مبتدئ', 'en': 'Beginner'}, _middle = {'ar': 'متوسط', 'en': 'Intermediate'};

/// The plans with moves, from Marwan's own sport file, with its loads made
/// gentler where published advice asks for it.
final guidedPlans = <TrainingPlan>[
  TrainingPlan.guided(
    id: 'walk_start',
    sportId: 'walking',
    emoji: '🚶',
    color: const Color(0xFF16A34A),
    name: {'ar': 'ابدأ بالمشي', 'en': 'Start with walking'},
    desc: {'ar': 'من 20 دقيقة لـ 40، وبتزيد بالراحة', 'en': 'From 20 minutes to 40, a little at a time'},
    level: _beginner,
    weeks: 12,
    days: const [_sat, _sun, _tue, _wed, _fri],
    workouts: _walks(),
    note: const Say('المشي للمسجد يتحسب مشي.', 'Walking to the mosque counts.'),
  ),
  TrainingPlan.guided(
    id: 'home_body',
    sportId: 'home',
    emoji: '🤸',
    color: const Color(0xFFE59A12),
    name: {'ar': 'تمارين البيت', 'en': 'Home workout'},
    desc: {'ar': 'من غير أدوات، 30 دقيقة', 'en': 'No equipment, 30 minutes'},
    level: _beginner,
    weeks: 8,
    days: const [_sat, _mon, _wed],
    circuit: true,
    workouts: _times(24, const [Workout(Say('تمارين البيت', 'Home workout'), 30, _home, 10, _homeLight)]),
    note: const Say('دايرة: كل التمارين ورا بعض، وبعدها راحة دقيقة ونص، ونعيد.', 'A circuit: every move in turn, a minute and a half of rest, then again.'),
  ),
  TrainingPlan.guided(
    id: 'gym_full',
    sportId: 'gym',
    emoji: '🏋️',
    color: const Color(0xFF7C3AED),
    name: {'ar': 'جيم جسم كامل', 'en': 'Gym, full body'},
    desc: {'ar': '3 حصص، كل حصة 45 دقيقة', 'en': '3 sessions of 45 minutes'},
    level: _beginner,
    weeks: 4,
    days: const [_sat, _mon, _wed],
    workouts: _times(4, _gym),
    note: const Say('لو خلّصت كل المجموعات بأعلى عدد مرتين ورا بعض، زوّد الوزن 2.5 لـ 5%.', 'When you finish every set at the top number twice running, add 2.5 to 5%.', 'لو خلّصتي كل المجموعات بأعلى عدد مرتين ورا بعض، زوّدي الوزن 2.5 لـ 5%.'),
  ),
  TrainingPlan.guided(
    id: 'gym_ul',
    sportId: 'gym',
    emoji: '💪',
    color: const Color(0xFF5B5BD6),
    name: {'ar': 'جيم علوي وسفلي', 'en': 'Gym, upper and lower'},
    desc: {'ar': 'بعد خطة الجسم الكامل', 'en': 'After the full body plan'},
    level: _middle,
    weeks: 8,
    days: const [_sat, _sun, _tue, _wed],
    workouts: _times(8, _upperLower),
    note: const Say('سيب تكرارين في كل مجموعة قبل ما الشكل يبوظ.', 'Leave two reps in every set before your form goes.', 'سيبي تكرارين في كل مجموعة قبل ما الشكل يبوظ.'),
  ),
  TrainingPlan.guided(
    id: 'swim_start',
    sportId: 'swimming',
    emoji: '🏊',
    color: const Color(0xFF0EA5E9),
    name: {'ar': 'سباحة من الأول', 'en': 'Swimming from the start'},
    desc: {'ar': 'من المية للـ 800 متر', 'en': 'From getting wet to 800 metres'},
    level: _beginner,
    weeks: 10,
    days: const [_sun, _wed],
    intro: 4,
    workouts: [..._times(4, [_swims[0]]), ..._times(8, [_swims[1]]), ..._times(8, [_swims[2]])],
    note: const Say('ما تعومش لوحدك، وابدأ في الحتة اللي رجلك فيها تلمس الأرض.', 'Never swim alone, and start where your feet touch the floor.', 'ما تعوميش لوحدك، وابدئي في الحتة اللي رجلك فيها تلمس الأرض.'),
  ),
  TrainingPlan.guided(
    id: 'run_start',
    sportId: 'running',
    emoji: '🏃',
    color: const Color(0xFFE5703F),
    name: {'ar': 'من المشي للجري', 'en': 'From walking to running'},
    desc: {'ar': 'لحد 20 دقيقة جري متواصل', 'en': 'Up to 20 minutes without stopping'},
    level: _beginner,
    weeks: 9,
    days: const [_sun, _tue, _thu],
    workouts: [
      for (final (i, (mins, how)) in _runs.indexed)
        for (var d = 0; d < 3; d++)
          Workout(Say('جري، أسبوع ${i + 1}', 'Run, week ${i + 1}'), mins + 10, [const SportStep('brisk', mins: 5), SportStep('jog', mins: mins, as: how), const SportStep('walk', mins: 5)], 20, const [SportStep('brisk', mins: 20)]),
    ],
    note: const Say('يوم راحة بين كل جريتين. ولو الركبة وجعت، بدّل الحصة بعجلة أو ارجع أسبوع.', 'A day of rest between runs. If a knee hurts, cycle instead or go back a week.', 'يوم راحة بين كل جريتين. ولو الركبة وجعت، بدّلي الحصة بعجلة أو ارجعي أسبوع.'),
  ),
  TrainingPlan.guided(
    id: 'mixed_week',
    sportId: 'gym',
    emoji: '🗓️',
    color: const Color(0xFFD9467A),
    name: {'ar': 'الأسبوع المدموج', 'en': 'The mixed week'},
    desc: {'ar': 'جيم ومشي وسباحة مع بعض', 'en': 'Gym, walking and swimming together'},
    level: _middle,
    weeks: 12,
    days: const [_sat, _sun, _mon, _tue, _wed, _thu, _fri],
    byDay: true,
    workouts: _mixed(),
    note: const Say('التلات سباحة أو راحة. وفي أسبوع زحمة، النسخة الخفيفة كفاية.', 'Tuesday is a swim or a rest. In a busy week the light version is enough.'),
  ),
];
