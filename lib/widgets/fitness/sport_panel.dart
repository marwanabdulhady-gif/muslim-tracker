import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/fitness.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/sport_moves.dart';
import '../../data/sport_plans.dart';
import '../../data/training_plans.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/companion.dart' show Say;
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../logic/sport_day.dart';
import '../../providers/app_providers.dart';
import '../../providers/rukhsah_provider.dart' show restDaysProvider;
import '../../screens/session_screen.dart';
import '../../theme/app_palette.dart';
import '../room/notebook.dart';
import '../room/page_marks.dart';
import '../ui/undo.dart';
import 'fitness_widgets.dart';
import 'sport_ui.dart';

String _title(PlanDay p, Speak say) => say(p.workout.title);

/// A few minutes of [sport] more on the open day.
void _add(WidgetRef ref, String sport, int minutes) {
  final day = dayKey(ref.read(currentDateProvider)), had = ref.read(fitnessProvider).on(day)[sport] ?? 0;
  HapticFeedback.lightImpact();
  ref.read(fitnessProvider.notifier).setMinutes(day, sport, had + minutes);
  syncDayFitness(ref, day);
}

/// The plan's session of the open day: what it is, how today is, and the way
/// into it. Without a plan, one question that leads to the first.
class SessionNote extends ConsumerWidget {
  const SessionNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final say = speakOf(ref), t = ref.watch(sportTodayProvider), doc = ref.watch(fitnessProvider), day = ref.watch(currentDateProvider);
    final p = t.plan;
    if (p == null) {
      if (planById(doc.plan?.planId) != null) return const PlanCard(); // an older plan, as it was
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Handwritten(say(const Say('عايز الرياضة تخدمك في إيه؟', 'What do you want sport to do for you?', 'عايزة الرياضة تخدمك في إيه؟')), color: context.coachInk, size: 23),
        Wrap(spacing: 10, children: [
          for (final (goal, name) in const [
            (SportGoal.energy, Say('خفة وطاقة', 'Lightness and energy')),
            (SportGoal.weight, Say('نزول وزن', 'Losing weight')),
            (SportGoal.strength, Say('قوة وعضلات', 'Strength and muscle')),
          ])
            InkWord(say(name), patch: const Color(0xFF6BAA8A), onTap: () => showPlanPicker(context, ref, goal: goal)),
        ]),
        Align(alignment: AlignmentDirectional.centerStart, child: InkWord(say(const Say('كل الخطط الجاهزة', 'All the ready plans')), small: true, color: context.pencil, onTap: () => showPlanPicker(context, ref))),
      ]);
    }

    final plan = p.plan, lang = ref.watch(localeProvider).languageCode, mood = ref.watch(sportMoodProvider), ready = t.ready!;
    final change = InkWord(say(const Say('الخطط', 'Plans')), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: () => showPlanPicker(context, ref));
    Widget head(String title, String under) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          MovePicture(ready.steps.firstOrNull?.what ?? p.workout.steps.first.what, size: 84),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: context.text.titleLarge?.copyWith(color: context.myInk, height: 1.25)),
              const SizedBox(height: 5),
              Pencilled(under),
            ]),
          ),
          change,
        ]);

    String next() {
      final on = nextPlanned(plan, day);
      return say(Say('الحصة الجاية: ${planDayOf(doc, on)!.workout.title.ar} · ${dayName(on, ref.read(timeProvider)).ar}', 'Next: ${planDayOf(doc, on)!.workout.title.en} · ${dayName(on, ref.read(timeProvider)).en}'));
    }

    if (p.over) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        head(plan.nameIn(lang), say(const Say('خلصت الخطة كلها. ربنا يبارك في صحتك.', 'The whole plan is done. May Allah bless your health.', 'خلصتي الخطة كلها. ربنا يبارك في صحتك.'))),
        InkWord(say(const Say('نختار اللي بعدها', 'Choose the next one')), on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => showPlanPicker(context, ref)),
      ]);
    }
    if (p.done case final done?) {
      return head(_title(p, say), '${say(Say('خلصت · ${arMinutes(done.minutes)}${done.light ? '، النسخة الخفيفة' : ''}', 'Done · ${done.minutes} min${done.light ? ', the light version' : ''}'))}\n${next()}');
    }
    final forced = mood.light == null && !p.planned; // a planned rest, but they may still want to
    if ((t.resting && mood.light == null) || forced) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Handwritten(say(const Say('النهارده راحة، وده جزء من الخطة.', 'Today is for resting, and that is part of the plan.')), color: context.coachInk, size: 23),
        Pencilled(next()),
        Wrap(spacing: 10, children: [
          if (doc.rests.contains(dayKey(day)))
            InkWord(say(const Say('بقيت أحسن', 'I feel better')), small: true, onTap: () => ref.read(fitnessProvider.notifier).setRest(dayKey(day), false))
          else
            InkWord(say(const Say('عايز أتمرن النهارده', 'I want to train today', 'عايزة أتمرن النهارده')), small: true, onTap: () => ref.read(sportMoodProvider.notifier).light(false)),
          change,
        ]),
      ]);
    }

    final times = [for (final m in const [60, 40, 20, 10]) if (m < p.workout.minutes) m];
    final under = [
      say(Say(arMinutes(ready.minutes), '${ready.minutes} min')),
      if (ready.light) say(const Say('النسخة الخفيفة', 'light version')),
      say(Say('الأسبوع ${p.week} من ${plan.weeks}', 'week ${p.week} of ${plan.weeks}')),
    ].join(' · ');
    final tired = ready.light && mood.light == null && (mood.slept == Slept.badly);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      head(say(Say('النهارده: ${p.workout.title.ar}', 'Today: ${p.workout.title.en}')), under),
      const SizedBox(height: 6),
      _Ask(say(const Say('نومك كان عامل إيه؟', 'How was your sleep?')), [
        for (final (s, name) in const [
          (Slept.well, Say('تمام', 'Good')),
          (Slept.short, Say('5 لـ 6 ساعات', '5 to 6 hours')),
          (Slept.badly, Say('قليل وتعبان', 'Little, tired', 'قليل وتعبانة')),
          (Slept.ill, Say('عيان', 'I am ill', 'عيانة')),
        ])
          (say(name), mood.slept == s, () {
            ref.read(sportMoodProvider.notifier).slept(s);
            if (s == Slept.ill) ref.read(fitnessProvider.notifier).setRest(dayKey(day), true);
          }),
      ]),
      if (times.isNotEmpty)
        _Ask(say(const Say('معاك قد إيه؟', 'How long do you have?')), [
          for (final m in times) (say(Say('$m د', '$m min')), mood.minutes == m, () => ref.read(sportMoodProvider.notifier).has(m)),
        ]),
      if (tired || t.easyWeek || ref.watch(ambienceProvider).fasting)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Handwritten(
              say(ref.watch(ambienceProvider).fasting
                  ? const Say('وانت صايم، خليها بعد الفطار، ونص المجموعات كفاية.', 'While fasting, keep it for after iftar, and half the sets are enough.', 'وانتي صايمة، خليها بعد الفطار، ونص المجموعات كفاية.')
                  : tired
                      ? const Say('نومك كان قليل، فالنهارده النسخة الخفيفة.', 'You slept little, so today is the light version.')
                      : const Say('الأسبوع ده أسبوع تخفيف، على مهلك.', 'This is an easier week. Take it slowly.')),
              color: context.coachInk,
              size: 21),
        ),
      if (ready.quick) Pencilled(say(const Say('3 تمارين ورا بعض، 3 لفّات.', 'Three moves in a row, three rounds.'))),
      const SizedBox(height: 6),
      MoveStrip(ready.steps),
      if (plan.note case final note?) Pencilled(say(note)),
      Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
        InkWord(say(const Say('يلا نبدأ', 'Let us start')), on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => SessionScreen.open(context, ref)),
        InkWord(say(ready.light ? const Say('عايز الكاملة', 'The whole one', 'عايزة الكاملة') : const Say('النسخة الخفيفة', 'The light one')), small: true, onTap: () => ref.read(sportMoodProvider.notifier).light(!ready.light)),
        InkWord(say(const Say('خلّصتها', 'I did it')), small: true, color: context.pencil, onTap: () => writeWorkout(ref, minutes: ready.minutes, light: ready.light)),
        if (p.index < plan.intro) InkWord(say(const Say('بعرف أعوم', 'I can swim')), small: true, color: context.pencil, onTap: () => ref.read(fitnessProvider.notifier).goTo(plan.intro)),
      ]),
    ]);
  }
}

/// A small question with its answers in a row.
class _Ask extends StatelessWidget {
  final String question;
  final List<(String, bool, VoidCallback)> answers;
  const _Ask(this.question, this.answers);

  @override
  Widget build(BuildContext context) => Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
        Pencilled(question),
        for (final (name, on, tap) in answers) InkWord(name, small: true, on: on, onTap: tap),
      ]);
}

/// The move after the prayer just prayed, for whoever asked for them.
class AfterPrayerNote extends ConsumerWidget {
  const AfterPrayerNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final it = ref.watch(afterPrayerMoveProvider);
    if (it == null) return const SizedBox.shrink();
    final say = speakOf(ref);
    void over() => ref.read(afterPrayerDoneProvider.notifier).add(ref.read(timeProvider), it.prayer);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(children: [
        MovePicture(it.step.what, size: 66),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(say(Say('بعد الصلاة: ${it.step.what.name.ar}، ${it.step.dose('ar')}', 'After the prayer: ${it.step.what.name.en}, ${it.step.dose('en')}')), style: context.text.titleMedium?.copyWith(color: context.myInk, height: 1.35)),
            Wrap(spacing: 8, children: [
              InkWord(say(const Say('عملتها', 'Done')), small: true, color: context.coachInk, onTap: () {
                over();
                _add(ref, 'home', 2);
              }),
              InkWord(say(const Say('مش دلوقتي', 'Not now')), small: true, color: context.pencil, onTap: over),
            ]),
          ]),
        ),
      ]),
    );
  }
}

/// A session whose day went by, pencilled in the margin; and the offer of an
/// easier week after three light days.
class MarginNotes extends ConsumerWidget {
  const MarginNotes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = ref.watch(timeProvider), day = ref.watch(currentDateProvider);
    if (!DateUtils.isSameDay(now, day)) return const SizedBox.shrink();
    final say = speakOf(ref), doc = ref.watch(fitnessProvider), n = ref.read(fitnessProvider.notifier), today = DateUtils.dateOnly(day);
    if (ref.watch(ambienceProvider).resting) return const SizedBox.shrink();
    if (needsEasierWeek(doc, today)) {
      return _Margin(say(const Say('الأيام دي خفيفة، وده طبيعي. نخلي الأسبوع ده تخفيف، وبعده نرجع للأسبوع اللي فات؟', 'These days are light, and that is normal. Shall we make this week an easier one, then go back a week?')), [
        (say(const Say('تمام', 'Yes')), () {
          final p = planDayOf(doc, today);
          n.ease(dayKey(today.add(const Duration(days: 6, hours: 12))), p == null || p.plan.byDay ? null : (doc.plan!.next - p.plan.days.length).clamp(0, 999));
        }),
        (say(const Say('لأ، زي ما احنا', 'No, as we are')), () => n.ease(dayKey(today.subtract(const Duration(hours: 12))), null)),
      ]);
    }
    final p = passedSession(doc, today, resting: ref.watch(restDaysProvider).touches);
    if (p == null) return const SizedBox.shrink();
    final was = dayName(p.day, now), on = dayName(p.makeUpOn, now), key = dayKey(p.day);
    if (p.makingUp == true) {
      return _Margin(say(Say('${p.title.ar}: يتعوّض بمشي 20 دقيقة ${on.ar}.', '${p.title.en}: made up with a 20-minute walk ${on.en}.')), [
        if (DateUtils.isSameDay(p.makeUpOn, today)) (say(const Say('مشيتها', 'I walked it')), () => _add(ref, 'walking', 20)),
        (say(const Say('خلاص، مش لازم', 'Never mind')), () => n.answerPassed(key, makeUp: false)),
      ]);
    }
    return _Margin(say(Say('${p.title.ar} فات ${was.ar}. نعوّضه بمشي 20 دقيقة ${on.ar}؟', '${p.title.en} went by ${was.en}. Shall we walk 20 minutes ${on.en} instead?')), [
      (say(const Say('نعوّضه', 'Yes')), () => n.answerPassed(key, makeUp: true)),
      (say(const Say('مش هعوّضه', 'No need')), () => n.answerPassed(key, makeUp: false)),
    ]);
  }
}

class _Margin extends StatelessWidget {
  final String text;
  final List<(String, VoidCallback)> answers;
  const _Margin(this.text, this.answers);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Handwritten(text, color: context.pencil, size: 20),
          Wrap(spacing: 8, children: [for (final (name, tap) in answers) InkWord(name, small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: tap)]),
        ]),
      );
}

/// What to keep in mind whatever the sport: how to warm up and stretch, the
/// parts to be kind to, and when to stop.
class SportCare extends ConsumerStatefulWidget {
  const SportCare({super.key});

  @override
  ConsumerState<SportCare> createState() => _SportCareState();
}

class _SportCareState extends ConsumerState<SportCare> {
  int? _open;
  bool _allSigns = false; // the rest of when to stop, past the one that can't wait

  @override
  Widget build(BuildContext context) {
    final say = speakOf(ref), sore = ref.watch(soreProvider);
    Widget lines(List<Say> of) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (final s in of) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(say(s), style: context.text.bodyMedium?.copyWith(color: context.myInk, height: 1.55))),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Pencilled(say(const Say('فيه حاجة نراعيها؟ هنبدّل التمارين اللي تتعبها. ده بيفضل على موبايلك بس.', 'Anything to be kind to? We will swap the moves that strain it. This stays on your phone.'))),
      Wrap(spacing: 8, children: [
        for (final (s, name) in const [(Sore.back, Say('ضهري', 'My back')), (Sore.knee, Say('ركبتي', 'My knee')), (Sore.shoulder, Say('كتفي', 'My shoulder'))])
          InkWord(say(name), small: true, on: sore.contains(s), onTap: () => ref.read(soreProvider.notifier).toggle(s)),
      ]),
      Wrap(spacing: 8, children: [
        for (final (i, name) in const [Say('إحماء 7 دقايق', 'Warm-up, 7 min'), Say('إطالة 5 دقايق', 'Stretch, 5 min'), Say('الجو حر', 'In the heat')].indexed)
          InkWord(say(name), small: true, color: context.pencil, on: _open == i, onTap: () => setState(() => _open = _open == i ? null : i)),
      ]),
      if (_open == 0) const MoveStrip(warmUp),
      if (_open == 1) const MoveStrip(stretching),
      if (_open == 2)
        lines(const [
          Say('خليها بعد الفجر أو بعد العشا، أو في مول أو على مشاية. اشرب قبل ما تعطش، وابدأ على مهلك. لو حسيت بهبوط أو ضعف، وقّف وروح مكان بارد.', 'Go after dawn or after Isha, in a mall or on a treadmill. Drink before you are thirsty and start slowly. If you feel faint or weak, stop and go somewhere cool.',
              'خليها بعد الفجر أو بعد العشا، أو في مول أو على مشاية. اشربي قبل ما تعطشي، وابدئي على مهلك. لو حسيتي بهبوط أو ضعف، وقّفي وروحي مكان بارد.'),
        ]),
      const SizedBox(height: 8),
      Text(say(const Say('إمتى نوقّف', 'When to stop')), style: context.text.titleMedium?.copyWith(color: context.myInk)),
      const SizedBox(height: 4),
      // The sign that can't wait is always on the page; the rest a tap away.
      lines([stopSigns.first, if (_allSigns) ...[...stopSigns.skip(1), askDoctor]]),
      if (!_allSigns)
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkWord(say(const Say('باقي إمتى نوقّف', 'The rest of when to stop')), small: true, color: context.pencil, onTap: () => setState(() => _allSigns = true)),
        ),
    ]);
  }
}

/// A sport's own page: how long on a good day and on a tired one, how to begin
/// and when to stop.
Future<void> showSportSheet(BuildContext context, WidgetRef ref, Sport sport) {
  const warm = {
    'running': Say('5 دقايق مشي', '5 min walking'),
    'cycling': Say('5 دقايق خفيف', '5 easy min'),
    'gym': Say('إحماء 7 دقايق', 'the 7-minute warm-up'),
    'swimming': Say('4 مرات 25 متر على مهل', '4 slow lengths of 25 m'),
    'football': Say('10 دقايق جري خفيف ودوران', '10 min of easy running and circles'),
    'home': Say('إحماء 7 دقايق', 'the 7-minute warm-up'),
  };
  const whole = {
    'walking': Say('30 لـ 45 دقيقة مريح', '30 to 45 easy minutes'),
    'running': Say('حسب خطة «من المشي للجري»', 'by the plan "From walking to running"'),
    'cycling': Say('30 دقيقة، مقاومة متوسطة', '30 min, medium resistance'),
    'gym': Say('حصة الخطة، 45 دقيقة', 'the plan\'s session, 45 min'),
    'swimming': Say('حسب خطة «سباحة من الأول»', 'by the plan "Swimming from the start"'),
    'football': Say('ماتش 60 دقيقة', 'a 60-minute match'),
    'stretching': Say('15 دقيقة للجسم كله', '15 min for the whole body'),
    'home': Say('خطة «تمارين البيت»، 30 دقيقة', 'the plan "Home workout", 30 min'),
  };
  const little = {
    'walking': Say('10 دقايق', '10 min'),
    'running': Say('مشي سريع 15 دقيقة', 'a brisk walk, 15 min'),
    'cycling': Say('10 دقايق خفيف', '10 easy min'),
    'swimming': Say('15 دقيقة على مهل', '15 slow min'),
    'football': Say('20 دقيقة تمرير وتحكم', '20 min of passing and control'),
    'stretching': Say('5 دقايق', '5 min'),
  };
  const stop = {
    'walking': Say('دوخة أو ألم في الصدر', 'dizziness or chest pain'),
    'running': Say('ألم حاد في الركبة أو الكاحل', 'sharp pain in the knee or ankle'),
    'cycling': Say('ألم في الركبة', 'knee pain'),
    'gym': Say('ألم حاد في مفصل', 'sharp pain in a joint'),
    'swimming': Say('نهجان مش طبيعي', 'unusual breathlessness'),
    'football': Say('التواء أو ألم في الكاحل', 'a twist or ankle pain'),
    'home': Say('ألم ضهر نازل في الرجل', 'back pain running down the leg'),
  };
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (sheet) => Consumer(builder: (sheet, ref, _) {
      final say = speakOf(ref);
      Widget row(Say name, Say? value) => value == null
          ? const SizedBox.shrink()
          : Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(width: 96, child: Pencilled(say(name))),
                Expanded(child: Text(say(value), style: sheet.text.titleMedium?.copyWith(height: 1.4))),
              ]),
            );
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SportName(sport),
            const SizedBox(height: 8),
            row(const Say('كاملة', 'Whole'), whole[sport.id] ?? Say(arMinutes(sport.usual), '${sport.usual} min')),
            row(const Say('خفيفة', 'Light'), little[sport.id] ?? Say(arMinutes(sport.least), '${sport.least} min')),
            row(const Say('الإحماء', 'Warm-up'), warm[sport.id]),
            row(const Say('وقّف لو', 'Stop for', 'وقّفي لو'), stop[sport.id]),
            const SizedBox(height: 6),
            Wrap(spacing: 10, children: [
              InkWord(say(const Say('أكتب دقايقه', 'Log minutes')), on: true, onTap: () {
                Navigator.pop(sheet);
                showLogMinutesSheet(context, ref, sport);
              }),
              if (sport.custom)
                InkWord(say(const Say('أشيله من رياضاتي', 'Remove from my sports')), small: true, color: sheet.pencil, onTap: () {
                  final n = ref.read(fitnessProvider.notifier), was = ref.read(fitnessProvider).customSports, gone = say(const Say('اتشالت من رياضاتي', 'Removed from my sports'));
                  final messenger = ScaffoldMessenger.of(context), l10n = AppLocalizations.of(context);
                  Navigator.pop(sheet);
                  n.removeSport(sport.id);
                  offerUndo(messenger, l10n, gone, () => n.putSports(was));
                }),
            ]),
          ]),
        ),
      );
    }),
  );
}

/// The sport section, whole.
class FitnessPanel extends ConsumerWidget {
  final Color color;
  const FitnessPanel({super.key, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final say = speakOf(ref);
    Widget title(Say s) => Padding(padding: const EdgeInsets.only(top: 18, bottom: 6), child: Text(say(s), style: context.text.titleLarge?.copyWith(color: context.myInk)));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const AfterPrayerNote(),
      const SessionNote(),
      title(const Say('أسبوعك', 'Your week')),
      const SportWeek(),
      const MarginNotes(),
      title(const Say('رياضاتي', 'My sports')),
      SportChips(color: color),
      Padding(padding: const EdgeInsets.only(top: 4), child: Pencilled(say(const Say('دوسة تكتب الدقايق، ودوسة طويلة تفتح جدول الرياضة.', 'Tap to log minutes, press long for the sport\'s own page.', 'دوسة تكتب الدقايق، ودوسة طويلة تفتح جدول الرياضة.')))),
      title(const Say('خد بالك من جسمك', 'Look after your body', 'خدي بالك من جسمك')),
      const SportCare(),
    ]);
  }
}

/// The mat's short page: the week, and what comes next.
class SportGlance extends ConsumerWidget {
  const SportGlance({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final say = speakOf(ref), t = ref.watch(sportTodayProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SportWeek(),
      const SizedBox(height: 8),
      const AfterPrayerNote(),
      if (t.due)
        Row(children: [
          MovePicture(t.ready!.steps.first.what, size: 70),
          const SizedBox(width: 10),
          Expanded(child: Text(say(Say('النهارده ${t.plan!.workout.title.ar}، ${arMinutes(t.ready!.minutes)}. نبدأ؟', 'Today: ${t.plan!.workout.title.en}, ${t.ready!.minutes} minutes. Shall we?')), style: context.text.titleMedium?.copyWith(color: context.myInk, height: 1.4))),
        ])
      else if (t.plan case final p? when !p.over && !t.resting)
        Pencilled(say(Say('الحصة الجاية: ${planDayOf(ref.watch(fitnessProvider), nextPlanned(p.plan, ref.watch(currentDateProvider)))!.workout.title.ar} · ${dayName(nextPlanned(p.plan, ref.watch(currentDateProvider)), ref.watch(timeProvider)).ar}',
            'Next: ${planDayOf(ref.watch(fitnessProvider), nextPlanned(p.plan, ref.watch(currentDateProvider)))!.workout.title.en} · ${dayName(nextPlanned(p.plan, ref.watch(currentDateProvider)), ref.watch(timeProvider)).en}'))),
      if (t.due)
        Wrap(spacing: 10, children: [
          InkWord(say(const Say('نتحرك سوا', 'Move with me')), on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => SessionScreen.open(context, ref)),
          InkWord(say(t.ready!.light ? const Say('عايز الكاملة', 'The whole one', 'عايزة الكاملة') : const Say('النسخة الخفيفة', 'The light one')), small: true, onTap: () => ref.read(sportMoodProvider.notifier).light(!t.ready!.light)),
        ]),
    ]);
  }
}
