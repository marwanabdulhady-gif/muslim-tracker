import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/kid_room.dart';
import '../logic/companion.dart' show Say;
import '../logic/prayer_schedule.dart' show timeProvider;
import '../providers/app_providers.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../widgets/journal/paper.dart';
import '../widgets/kid/kid_room_art.dart';
import '../widgets/room/notebook.dart';
import '../widgets/room/page_marks.dart';
import '../widgets/ui/crayon.dart';
import '../widgets/ui/motion.dart';

const _title = Say('جدولي', 'My week'), _school = Say('المدرسة', 'School'), _study = Say('المذاكرة الساعة', 'Study at'), _sport = Say('التمرين', 'Sport'), _at = Say('الساعة', 'At');
const _back = Say('خلاص، نعلّقه', 'Hang it up'), _hint = Say('المس الحصص بترتيبها', 'Tap the lessons in order'), _rub = Say('امسح', 'Rub out'), _none = Say('مفيش', 'None');

/// The child's week, filled in by touch alone: a day, its lessons in order, and
/// when they study and train.
class KidTimetableScreen extends ConsumerStatefulWidget {
  const KidTimetableScreen({super.key});

  static Future<void> open(BuildContext context) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const KidTimetableScreen()));

  @override
  ConsumerState<KidTimetableScreen> createState() => _KidTimetableScreenState();
}

class _KidTimetableScreenState extends ConsumerState<KidTimetableScreen> {
  static const _week = [DateTime.sunday, DateTime.monday, DateTime.tuesday, DateTime.wednesday, DateTime.thursday, DateTime.friday, DateTime.saturday];
  late int _day = ref.read(timeProvider).weekday;

  void _set(KidDay day) {
    PaperSounds.play(PaperSound.rustle);
    ref.read(kidRoomProvider.notifier).setDay(_day, day);
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode, ar = lang == 'ar', room = ref.watch(kidRoomProvider), her = room.girl ?? false, day = room.on(_day);
    Widget head(Say s) => Padding(padding: const EdgeInsets.only(top: 16, bottom: 2), child: Text(s.of(lang), style: context.text.titleLarge?.copyWith(color: context.coachInk)));
    Widget hours(int now, ValueChanged<int> pick, {bool none = false}) => Wrap(spacing: 2, children: [
          if (none) InkWord(_none.of(lang), small: true, on: now == 0, onTap: () => pick(0)),
          for (var h = 1; h <= 9; h++) InkWord(figures(h, ar), small: true, on: h == now, onTap: () => pick(h)),
        ]);
    return Scaffold(
      backgroundColor: context.palette.paper,
      body: PaperBackground(
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Column(children: [
                Expanded(child: ListView(padding: const EdgeInsetsDirectional.fromSTEB(44, 12, 20, 20), children: [
                Text(_title.of(lang), textAlign: TextAlign.center, style: context.text.displaySmall?.copyWith(color: context.palette.ink, fontSize: 32)),
                const SizedBox(height: 8),
                Wrap(alignment: WrapAlignment.center, spacing: 4, children: [
                  for (final d in _week) InkWord(kidDayName(d).of(lang), on: d == _day, onTap: () => setState(() => _day = d)),
                ]),
                head(_school),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 72),
                  child: day.lessons.isEmpty
                      ? Align(alignment: AlignmentDirectional.centerStart, child: Text(_hint.of(lang, her: her), style: context.text.bodyLarge?.copyWith(color: context.pencil)))
                      : Row(children: [
                          Expanded(child: Wrap(spacing: 2, children: [for (final l in day.lessons) _Sign(l, null, ar: ar, small: true)])),
                          Semantics(
                            button: true,
                            label: _rub.of(lang),
                            child: TapScale(onTap: () => _set(day.copyWith(lessons: [...day.lessons]..removeLast())), child: SizedBox(width: 50, height: 50, child: Center(child: PageMark.eraser()))),
                          ),
                        ]),
                ),
                Wrap(spacing: 4, runSpacing: 4, children: [
                  for (final l in KidLesson.values)
                    _Sign(l, null, ar: ar, name: l.word.of(lang), onTap: day.lessons.length >= KidDay.most ? null : () => _set(day.copyWith(lessons: [...day.lessons, l]))),
                ]),
                head(_study),
                hours(day.study, (h) => _set(day.copyWith(study: h)), none: true),
                head(_sport),
                Wrap(spacing: 4, children: [
                  for (final s in KidSport.values) _Sign(null, s, ar: ar, name: s.word.of(lang), on: day.sport == s, onTap: () => _set(day.copyWith(sport: () => day.sport == s ? null : s))),
                ]),
                if (day.sport != null) ...[head(_at), hours(day.sportAt, (h) => _set(day.copyWith(sportAt: h)))],
                ])),
                InkWord(_back.of(lang), on: true, patch: const Color(0xFF6BAA8A), onTap: () {
                  PaperSounds.play(PaperSound.check);
                  Navigator.of(context).pop();
                }),
                const SizedBox(height: 8),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}

/// A lesson's or a sport's drawing, with its name when it can be picked.
class _Sign extends StatelessWidget {
  final KidLesson? lesson;
  final KidSport? sport;
  final bool ar, on, small;
  final String? name;
  final VoidCallback? onTap;
  const _Sign(this.lesson, this.sport, {required this.ar, this.name, this.on = false, this.small = false, this.onTap});

  @override
  Widget build(BuildContext context) {
    final mark = PageMark(Size(small ? 40 : 56, small ? 44 : 46), now: (lesson, sport, ar), (c, s, dark) {
      final at = Offset(s.width / 2, s.height / 2), k = small ? 2.4 : 2.9;
      if (lesson case final l?) lessonSign(c, c.plain, l, at, k, ar: ar);
      if (sport case final l?) sportSign(c, l, at, k);
    });
    if (name == null) return Semantics(label: lesson?.word.of(ar ? 'ar' : 'en'), child: mark);
    return Semantics(
      button: true,
      selected: on,
      child: TapScale(
        onTap: onTap,
        child: CustomPaint(
          painter: on ? SwashPainter(const Color(0xFFE9A93C).withValues(alpha: 0.4), seed: name!.length) : null,
          child: SizedBox(
            width: 72,
            child: Column(mainAxisSize: MainAxisSize.min, children: [mark, FittedBox(child: Text(name!, style: context.text.titleSmall?.copyWith(color: context.myInk))), const SizedBox(height: 4)]),
          ),
        ),
      ),
    );
  }
}
