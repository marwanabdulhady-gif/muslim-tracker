import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/fitness.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/sport_moves.dart';
import '../../data/sport_plans.dart';
import '../../logic/companion.dart' show Say;
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../logic/sport_day.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/rukhsah_provider.dart' show restDaysProvider;
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/move_figures.dart';
import '../room/notebook.dart';
import '../room/page_marks.dart';
import '../ui/motion.dart';
import 'fitness_widgets.dart' show syncDayFitness;

/// What the sport page and its sheets share.

typedef Speak = String Function(Say);

/// Says a line in the user's language, name and gender.
Speak speakOf(WidgetRef ref) {
  final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider), name = ref.watch(companionPrefsProvider).name;
  return (s) => s.named(name).of(lang, her: her);
}

/// The same outside a build.
Speak speakNow(WidgetRef ref) {
  final lang = ref.read(localeProvider).languageCode, her = ref.read(speaksToHerProvider), name = ref.read(companionPrefsProvider).name;
  return (s) => s.named(name).of(lang, her: her);
}

const _days = {
  DateTime.saturday: Say('السبت', 'Saturday'),
  DateTime.sunday: Say('الأحد', 'Sunday'),
  DateTime.monday: Say('الاتنين', 'Monday'),
  DateTime.tuesday: Say('التلات', 'Tuesday'),
  DateTime.wednesday: Say('الأربع', 'Wednesday'),
  DateTime.thursday: Say('الخميس', 'Thursday'),
  DateTime.friday: Say('الجمعة', 'Friday'),
};

/// "tomorrow", or the day's name.
Say dayName(DateTime day, DateTime today) => switch (DateUtils.dateOnly(day).difference(DateUtils.dateOnly(today)).inHours) {
      0 => const Say('النهارده', 'today'),
      >= 23 && <= 25 => const Say('بكرة', 'tomorrow'),
      >= -25 && <= -23 => const Say('امبارح', 'yesterday'),
      _ => _days[day.weekday]!,
    };

const _colors = {
  'walking': Color(0xFF3F9E5A),
  'running': Color(0xFFE5703F),
  'cycling': Color(0xFF2E9C9A),
  'gym': Color(0xFF7C5CC4),
  'swimming': Color(0xFF2F8FC4),
  'football': Color(0xFF8A7A3A),
  'stretching': Color(0xFFD9668F),
  'home': Color(0xFFE0A02E),
};
Color sportColor(String? id) => _colors[id] ?? const Color(0xFF6BAA8A);

/// A move's name on a line, and the one written on the machine under it.
String moveTitle(SportMove m, Speak say) => say(m.name).replaceFirst(' (', '\n').replaceFirst(')', '');

/// A move, being done.
class MovePicture extends ConsumerWidget {
  final SportMove move;
  final double size;
  const MovePicture(this.move, {super.key, this.size = 72});

  @override
  Widget build(BuildContext context, WidgetRef ref) => ExcludeSemantics(
        child: Illustration(
          key: ValueKey(move.figure),
          painter: movePainter(move.figure, her: ref.watch(userRoleProvider) == UserRole.adultFemale),
          color: CategoryColors.fitness,
          size: size,
          period: const Duration(milliseconds: 3600),
          smooth: true,
          still: 0.48,
        ),
      );
}

/// Pencilled words, smaller than what they're about.
class Pencilled extends StatelessWidget {
  final String text;
  final TextAlign? align;
  final Color? color;
  const Pencilled(this.text, {super.key, this.align, this.color});

  @override
  Widget build(BuildContext context) => Text(text, textAlign: align, style: context.text.bodyMedium?.copyWith(color: color ?? context.pencil, height: 1.5));
}

/// The week in seven ink squares, Saturday first, and what it comes to.
class SportWeek extends ConsumerWidget {
  const SportWeek({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final say = speakOf(ref), doc = ref.watch(fitnessProvider), day = ref.watch(currentDateProvider), now = ref.watch(timeProvider);
    final rest = ref.watch(restDaysProvider), lang = ref.watch(localeProvider).languageCode;
    final week = weekOf(doc, day, resting: rest.touches), today = doc.minutesOn(dayKey(day)), all = minutesInWeek(doc, day);
    final line = DateUtils.isSameDay(day, now)
        ? Say('${arMinutes(today)} النهارده · ${arMinutes(all)} الأسبوع ده', '$today min today · $all min this week')
        : Say('${arMinutes(today)} اليوم ده · ${arMinutes(all)} في أسبوعه', '$today min that day · $all min that week');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        for (final s in week)
          Expanded(
            child: Semantics(
              label: '${say(_days[s.day.weekday]!)}: ${doc.minutesOn(dayKey(s.day))}',
              child: ExcludeSemantics(
                child: Column(children: [
                  FittedBox(child: _square(s, DateUtils.isSameDay(s.day, day))),
                  Text(lang == 'ar' ? const {6: 'س', 7: 'ح', 1: 'ن', 2: 'ت', 3: 'ر', 4: 'خ', 5: 'ج'}[s.day.weekday]! : say(_days[s.day.weekday]!).substring(0, 1),
                      style: context.text.labelMedium?.copyWith(color: DateUtils.isSameDay(s.day, day) ? context.myInk : context.pencil, fontWeight: DateUtils.isSameDay(s.day, day) ? FontWeight.w800 : null)),
                ]),
              ),
            ),
          ),
      ]),
      const SizedBox(height: 2),
      Pencilled(say(line)),
    ]);
  }

  Widget _square(WeekSquare s, bool today) => PageMark(const Size(42, 42), now: (s.sport, s.light, s.rest, today), (c, size, dark) {
        const r = Rect.fromLTRB(6, 7, 36, 36);
        final box = Path()
          ..moveTo(r.left + 1, r.top)
          ..lineTo(r.right, r.top + 1)
          ..lineTo(r.right - 1, r.bottom)
          ..lineTo(r.left, r.bottom - 1)
          ..close();
        if (s.sport != null) {
          final fill = s.light
              ? (Path()
                ..moveTo(r.left, r.bottom - 1)
                ..lineTo(r.right, r.top + 1)
                ..lineTo(r.right - 1, r.bottom)
                ..close())
              : box;
          c.drawPath(fill, fillP(sportColor(s.sport)));
        } else if (s.rest) {
          c.drawPath(
              Path()
                ..moveTo(13, 23)
                ..quadraticBezierTo(17, 16.5, 21, 21.5)
                ..quadraticBezierTo(25, 27, 29.5, 20),
              strokeP(dark ? const Color(0xFF9A9080) : const Color(0xFF9A8E80), 2));
        }
        c.drawPath(box, strokeP(today ? (dark ? const Color(0xFFC9D6F5) : const Color(0xFF2A3350)) : (dark ? const Color(0xFF9A9080) : const Color(0xFF9A8E80)), today ? 2.4 : 1.5));
      });
}

/// A move with all there is to know about it.
Future<void> showMoveSheet(BuildContext context, WidgetRef ref, SportStep step) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => Consumer(builder: (context, ref, _) {
        final say = speakOf(ref), lang = ref.watch(localeProvider).languageCode, sore = ref.watch(soreProvider), light = easier(step, sore);
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              MovePicture(step.what, size: 190),
              const SizedBox(height: 6),
              Text(moveTitle(step.what, say), textAlign: TextAlign.center, style: context.text.titleLarge),
              Text(step.dose(lang), style: context.text.titleMedium?.copyWith(color: CategoryColors.fitness)),
              const SizedBox(height: 6),
              Pencilled(say(step.what.how), align: TextAlign.center),
              if (step.what.harder case final h?) Pencilled(say(Say('لو بقى سهل: ${h.ar}.', 'When it gets easy: ${h.en}.')), align: TextAlign.center),
              if (light != null) ...[
                const Divider(height: 26),
                Row(children: [
                  MovePicture(light.what, size: 74),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Pencilled(say(const Say('بديل أخف', 'An easier one'))),
                      Text(say(light.what.name), style: context.text.titleMedium),
                      Pencilled(say(light.what.how)),
                    ]),
                  ),
                ]),
              ],
            ]),
          ),
        );
      }),
    );

/// The moves of a session side by side; a tap tells how each is done.
class MoveStrip extends ConsumerWidget {
  final List<SportStep> steps;
  const MoveStrip(this.steps, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final say = speakOf(ref), lang = ref.watch(localeProvider).languageCode;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final s in steps)
          Semantics(
            button: true,
            child: TapScale(
              onTap: () => showMoveSheet(context, ref, s),
              child: SizedBox(
                width: 104,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(children: [
                    MovePicture(s.what, size: 82),
                    Text(moveTitle(s.what, say), maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: context.text.labelLarge?.copyWith(color: context.myInk, height: 1.25)),
                    Text(s.dose(lang), maxLines: 3, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: context.pencil, height: 1.3)),
                  ]),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// When to stop, and when to see someone. Always on the page.
const stopSigns = [
  Say('وقّف فوراً لو حسيت بألم في الصدر، أو دوخة شديدة، أو نهجان مش طبيعي، أو ألم حاد في مفصل. لو ما راحش مع الراحة، اطلب الإسعاف.', 'Stop at once for chest pain, strong dizziness, unusual breathlessness or a sharp pain in a joint. If it does not go with rest, call an ambulance.',
      'وقّفي فوراً لو حسيتي بألم في الصدر، أو دوخة شديدة، أو نهجان مش طبيعي، أو ألم حاد في مفصل. لو ما راحش مع الراحة، اطلبي الإسعاف.'),
  Say('ألم خفيف لحد 3 من 10 وبيروح في خلال ساعة: كمّل بحذر. لو زاد، أو نزل في الرجل، أو معاه تنميل، وقّف وروح لدكتور أو أخصائي علاج طبيعي.', 'A mild ache, up to 3 out of 10 and gone within the hour: carry on with care. If it grows, runs down the leg or comes with numbness, stop and see a doctor or a physiotherapist.',
      'ألم خفيف لحد 3 من 10 وبيروح في خلال ساعة: كمّلي بحذر. لو زاد، أو نزل في الرجل، أو معاه تنميل، وقّفي وروحي لدكتور أو أخصائي علاج طبيعي.'),
  Say('ألم ضهر معاه تنميل أو ضعف في الرجلين الاتنين، أو تنميل بين الفخدين، أو تغيّر مفاجئ في التحكم في البول أو البراز: طوارئ على طول.', 'Back pain with numbness or weakness in both legs, numbness between the thighs, or a sudden change in bladder or bowel control: go to emergency at once.'),
];

const askDoctor = Say('لو عندك مشكلة في القلب أو الضغط أو السكر أو المفاصل، أو عملت عملية قريب، أو بقالك كتير من غير حركة، كلّم دكتور قبل ما تبدأ.', 'With a heart condition, blood pressure, diabetes, joint trouble or a recent operation, or after a long time without moving, talk to a doctor before you start.',
    'لو عندك مشكلة في القلب أو الضغط أو السكر أو المفاصل، أو حامل، أو ولدتي أو عملتي عملية قريب، أو بقالك كتير من غير حركة، كلّمي دكتور قبل ما تبدئي.');

/// The three faces of an effort.
const effortNames = [
  Say('مرتاح، كنت بتكلم عادي', 'Easy, I could chat', 'مرتاحة، كنت بتكلم عادي'),
  Say('شغّال، والعضلة ولّعت', 'Working, the muscle was warm', 'شغّالة، والعضلة ولّعت'),
  Say('قريب من آخري', 'Close to my limit'),
];

class EffortFace extends StatelessWidget {
  final int effort;
  final bool on;
  const EffortFace(this.effort, {super.key, this.on = false});

  @override
  Widget build(BuildContext context) => PageMark(const Size(58, 58), now: on, (CrayonCanvas c, s, dark) => effortFace(c, const Offset(29, 30), 20, effort, dark ? const Color(0xFFE8DEC8) : const Color(0xFF3B2A22), on ? const Color(0xFFF6C453) : (dark ? const Color(0xFF4A4336) : const Color(0xFFFFF1CF))));
}

/// Which sport a session's minutes are written under.
String sportIdOf(Workout w, String planSport) {
  if (w.steps.every((s) => s.what.figure == MoveFigure.swim || s.move == 'waterWalk')) return 'swimming';
  if (w.going && w.steps.every((s) => s.what.figure == MoveFigure.walk || s.what.figure == MoveFigure.climb)) return 'walking';
  return w.lightMinutes < 5 ? 'home' : planSport;
}

/// Writes the plan's session of the open day down.
void writeWorkout(WidgetRef ref, {required int minutes, required bool light, int effort = 0}) {
  final p = ref.read(sportTodayProvider).plan, day = dayKey(ref.read(currentDateProvider));
  if (p == null) return;
  HapticFeedback.mediumImpact();
  final sport = sportIdOf(p.workout, p.plan.sportId);
  ref.read(fitnessProvider.notifier).finishWorkout(day, DoneWorkout(p.index, minutes, light: light, effort: effort), sport,
      total: p.plan.workouts.length, waits: ref.read(sportTodayProvider).easyWeek && !p.plan.byDay, byDay: p.plan.byDay);
  syncDayFitness(ref, day);
}
