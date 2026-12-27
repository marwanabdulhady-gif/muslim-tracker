import 'package:flutter/material.dart';

import '../logic/companion.dart' show Say;
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/illustrations/scenes.dart';
import 'sport_plans.dart';

/// One session of a training plan.
class PlanSession {
  final String title;
  final int minutes;
  final List<String> steps;
  const PlanSession(this.title, this.minutes, this.steps);
}

/// A ready-made training plan. Sessions are done in order, whenever the user
/// is ready ("session 4 of 18"), so missing a day never breaks the plan.
class TrainingPlan {
  final String id;
  final String sportId;
  final String emoji;
  final Color color;
  final Map<String, String> name;
  final Map<String, String> desc;
  final Map<String, String> level;
  final List<PlanSession> Function(bool ar) build;

  /// Each session's moves, for a plan that has them; empty for the older ones.
  final List<Workout> workouts;
  final int weeks;

  /// The days it falls on, Saturday first.
  final List<int> days;

  /// Each weekday has its own session, rather than the next in line.
  final bool byDay;

  /// The moves are done one after the other, round by round.
  final bool circuit;

  /// Sessions at the start that whoever knows the sport can skip.
  final int intro;
  final Say? note;

  const TrainingPlan({
    required this.id,
    required this.sportId,
    required this.emoji,
    required this.color,
    required this.name,
    required this.desc,
    required this.level,
    required this.build,
  })  : workouts = const [],
        weeks = 0,
        days = const [],
        byDay = false,
        circuit = false,
        intro = 0,
        note = null;

  TrainingPlan.guided({
    required this.id,
    required this.sportId,
    required this.emoji,
    required this.color,
    required this.name,
    required this.desc,
    required this.level,
    required this.workouts,
    required this.weeks,
    required this.days,
    this.byDay = false,
    this.circuit = false,
    this.intro = 0,
    this.note,
  }) : build = ((ar) => [
              for (final w in workouts) PlanSession(w.title.of(ar ? 'ar' : 'en'), w.minutes, [for (final s in w.steps) '${s.what.name.of(ar ? 'ar' : 'en')}: ${s.dose(ar ? 'ar' : 'en')}']),
            ]);

  bool get guided => workouts.isNotEmpty;

  String nameIn(String lang) => name[lang] ?? name['en']!;
  String descIn(String lang) => desc[lang] ?? desc['en']!;
  String levelIn(String lang) => level[lang] ?? level['en']!;
  List<PlanSession> sessions(String lang) => build(lang == 'ar');

  IlloPainterFn painter({bool female = false}) => switch (sportId) {
        'running' => runnerPainter,
        'swimming' => swimmerPainter,
        _ => fitnessPainter(female ? FigureStyle.woman : FigureStyle.man),
      };
}

String _n(int v, bool ar) {
  if (!ar) return '$v';
  const d = ['٠', '١', '٢', '٣', '٤', '٥', '٦', '٧', '٨', '٩'];
  return '$v'.split('').map((c) => d[int.parse(c)]).join();
}

/// Everything that can be started. The older plans stay for whoever is in the
/// middle of one; those a newer plan replaces are no longer offered.
final trainingPlans = <TrainingPlan>[...guidedPlans, ..._older];
const _replaced = {'run5k', 'walk21', 'swim12', 'home20'};

/// What to choose from, with the plan being followed among them.
List<TrainingPlan> offeredPlans(String? current) => [for (final p in trainingPlans) if (p.id == current || !_replaced.contains(p.id)) p];

final _older = <TrainingPlan>[
  TrainingPlan(
    id: 'run5k',
    sportId: 'running',
    emoji: '🏃',
    color: const Color(0xFFE5484D),
    name: {'ar': 'ابدأ الجري: ٥ كم في ٦ أسابيع', 'en': 'Start running: 5 km in 6 weeks'},
    desc: {'ar': '٣ جلسات في الأسبوع، جري ومشي بالتبادل لحد ما تجري ٣٠ دقيقة متواصلة.', 'en': '3 sessions a week, run/walk intervals until you run 30 minutes non-stop.'},
    level: {'ar': 'مبتدئ', 'en': 'Beginner'},
    build: (ar) {
      const runs = [1, 2, 3, 5, 8, 12, 15, 20, 25];
      return List.generate(18, (i) {
        final w = i ~/ 3;
        final run = runs[(i * runs.length / 18).floor()];
        final walk = run >= 12 ? 2 : 1;
        final reps = run >= 20 ? 1 : (run >= 8 ? 2 : (run >= 3 ? 4 : 6));
        final last = i == 17;
        final steps = last
            ? (ar
                ? ['إحماء: مشي سريع ٥ دقائق', 'جري متواصل ٣٠ دقيقة 🎉', 'تهدئة: مشي ٥ دقائق وإطالة']
                : ['Warm up: brisk walk 5 min', 'Run 30 minutes non-stop 🎉', 'Cool down: walk 5 min + stretch'])
            : (ar
                ? ['إحماء: مشي سريع ٥ دقائق', 'جري ${_n(run, ar)} د ثم مشي ${_n(walk, ar)} د — كرر ${_n(reps, ar)} مرات', 'تهدئة: مشي ٥ دقائق']
                : ['Warm up: brisk walk 5 min', 'Run $run min, walk $walk min — repeat $reps×', 'Cool down: walk 5 min']);
        final minutes = last ? 40 : 10 + reps * (run + walk);
        return PlanSession(ar ? 'الأسبوع ${_n(w + 1, ar)} · الجلسة ${_n(i % 3 + 1, ar)}' : 'Week ${w + 1} · Session ${i % 3 + 1}', minutes, steps);
      });
    },
  ),
  TrainingPlan(
    id: 'walk21',
    sportId: 'walking',
    emoji: '🚶',
    color: const Color(0xFF16A34A),
    name: {'ar': 'مشي يومي ٢١ يوم', 'en': '21-day daily walk'},
    desc: {'ar': 'تبدأ بـ ١٥ دقيقة وتزود شوية كل يوم لحد ٤٥ دقيقة. أسهل بداية لأي حد.', 'en': 'Start at 15 minutes and add a little each day up to 45. The easiest start.'},
    level: {'ar': 'للجميع', 'en': 'Everyone'},
    build: (ar) => List.generate(21, (i) {
      final m = (15 + i * 1.5).round();
      return PlanSession(
        ar ? 'اليوم ${_n(i + 1, ar)}' : 'Day ${i + 1}',
        m,
        ar
            ? ['مشي ${_n(m, ar)} دقيقة بخطوة سريعة مريحة', if (i % 7 == 6) 'جرّب طريق جديد النهارده 🌳', 'اشرب مية بعدها 💧']
            : ['Walk $m minutes at a brisk, comfortable pace', if (i % 7 == 6) 'Try a new route today 🌳', 'Drink water afterwards 💧'],
      );
    }),
  ),
  TrainingPlan(
    id: 'strength30',
    sportId: 'home',
    emoji: '💪',
    color: const Color(0xFF7C3AED),
    name: {'ar': '٣٠ يوم ضغط وبطن', 'en': '30 days push-ups & core'},
    desc: {'ar': 'ضغط وبطن وبلانك في البيت، العدد بيزيد بالتدريج كل يوم.', 'en': 'Push-ups, sit-ups and plank at home, a little more every day.'},
    level: {'ar': 'مبتدئ - متوسط', 'en': 'Beginner–Intermediate'},
    build: (ar) => List.generate(30, (i) {
      final rest = i % 7 == 6;
      final push = 5 + i;
      final sit = 10 + i * 2;
      final plank = 20 + i * 3;
      return PlanSession(
        ar ? 'اليوم ${_n(i + 1, ar)}${rest ? ' · راحة نشطة' : ''}' : 'Day ${i + 1}${rest ? ' · active rest' : ''}',
        rest ? 10 : 15,
        rest
            ? (ar ? ['إطالة خفيفة ١٠ دقائق', 'مشي هادي لو حابب'] : ['Light stretching 10 min', 'Easy walk if you like'])
            : (ar
                ? ['ضغط × ${_n(push, ar)}', 'بطن × ${_n(sit, ar)}', 'بلانك ${_n(plank, ar)} ثانية', 'كرر الدورة مرتين']
                : ['Push-ups × $push', 'Sit-ups × $sit', 'Plank $plank s', 'Repeat the circuit twice']),
      );
    }),
  ),
  TrainingPlan(
    id: 'swim12',
    sportId: 'swimming',
    emoji: '🏊',
    color: const Color(0xFF0EA5E9),
    name: {'ar': 'سباحة للمبتدئين ٤ أسابيع', 'en': 'Beginner swimming, 4 weeks'},
    desc: {'ar': 'من التنفس والرفس لحد ما تعوم ٢٠٠ متر حرة.', 'en': 'From breathing and kicking to swimming 200 m freestyle.'},
    level: {'ar': 'مبتدئ', 'en': 'Beginner'},
    build: (ar) {
      final titlesAr = ['التنفس تحت المية', 'الطفو والانزلاق', 'رفس الرجلين', 'حركة الدراعين', 'تنسيق الحرة', 'لفات قصيرة'];
      final titlesEn = ['Breathing underwater', 'Floating & gliding', 'Flutter kick', 'Arm stroke', 'Freestyle timing', 'Short laps'];
      return List.generate(12, (i) {
        final k = (i * titlesAr.length / 12).floor();
        final laps = 2 + i;
        return PlanSession(
          ar ? 'الجلسة ${_n(i + 1, ar)}: ${titlesAr[k]}' : 'Session ${i + 1}: ${titlesEn[k]}',
          20 + i * 2,
          ar
              ? ['إحماء ٥ دقائق في المية', 'تمرين ${titlesAr[k]} ١٠ دقائق', 'لفات سهلة × ${_n(laps, ar)} (٢٥ م)', 'استرخاء وتنفس']
              : ['Warm up 5 min in the water', '${titlesEn[k]} drill 10 min', 'Easy laps × $laps (25 m)', 'Relax & breathe'],
        );
      });
    },
  ),
  TrainingPlan(
    id: 'stretch14',
    sportId: 'stretching',
    emoji: '🧘',
    color: const Color(0xFFD9467A),
    name: {'ar': 'إطالة ومرونة ١٤ يوم', 'en': '14-day stretch & mobility'},
    desc: {'ar': '١٠ دقايق الصبح لرقبة وضهر وأكتاف أرحم، ومناسبة بعد القعدة الطويلة.', 'en': '10 minutes in the morning for a kinder neck, back and shoulders.'},
    level: {'ar': 'للجميع', 'en': 'Everyone'},
    build: (ar) {
      final focusAr = ['الرقبة والأكتاف', 'الضهر', 'الوسط', 'خلف الفخذ', 'الحوض', 'الصدر', 'الجسم كله'];
      final focusEn = ['Neck & shoulders', 'Back', 'Hips', 'Hamstrings', 'Pelvis', 'Chest', 'Full body'];
      return List.generate(14, (i) {
        final k = i % 7;
        return PlanSession(
          ar ? 'اليوم ${_n(i + 1, ar)}: ${focusAr[k]}' : 'Day ${i + 1}: ${focusEn[k]}',
          10,
          ar
              ? ['نفس عميق ١ دقيقة', 'إطالات ${focusAr[k]} — كل وضع ٣٠ ثانية', 'استرخاء ودعاء 🤲']
              : ['Deep breathing 1 min', '${focusEn[k]} stretches — 30 s each', 'Relax 🤲'],
        );
      });
    },
  ),
  TrainingPlan(
    id: 'home20',
    sportId: 'home',
    emoji: '🤸',
    color: const Color(0xFFE59A12),
    name: {'ar': 'تمارين البيت ٢٠ دقيقة', 'en': '20-minute home workout'},
    desc: {'ar': 'دايرة تمارين للجسم كله من غير أدوات، ٤ مرات في الأسبوع.', 'en': 'A no-equipment full-body circuit, 4 times a week.'},
    level: {'ar': 'متوسط', 'en': 'Intermediate'},
    build: (ar) => List.generate(16, (i) {
      final rounds = 2 + i ~/ 5;
      final secs = 30 + (i % 4) * 5;
      return PlanSession(
        ar ? 'التمرين ${_n(i + 1, ar)}' : 'Workout ${i + 1}',
        20,
        ar
            ? ['قفز (Jumping jacks) ${_n(secs, ar)} ث', 'سكوات ${_n(secs, ar)} ث', 'ضغط ${_n(secs, ar)} ث', 'طعن (Lunges) ${_n(secs, ar)} ث', 'بلانك ${_n(secs, ar)} ث', 'كرر ${_n(rounds, ar)} دورات · راحة ٣٠ ث بين كل تمرين']
            : ['Jumping jacks $secs s', 'Squats $secs s', 'Push-ups $secs s', 'Lunges $secs s', 'Plank $secs s', '$rounds rounds · 30 s rest between moves'],
      );
    }),
  ),
];

TrainingPlan? planById(String? id) {
  for (final p in trainingPlans) {
    if (p.id == id) return p;
  }
  return null;
}
