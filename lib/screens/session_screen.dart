import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/sport_plans.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/sport_day.dart';
import '../providers/app_providers.dart';
import '../services/paper_sounds.dart';
import '../services/phone_power.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/fitness/sport_ui.dart';
import '../widgets/illustrations/coach_scenes.dart' show CoachScene;
import '../widgets/illustrations/figures.dart' show CoachMood;
import '../widgets/illustrations/flipbook.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/page_header.dart';
import '../widgets/journal/paper.dart';
import '../widgets/room/notebook.dart';
import '../widgets/ui/inputs.dart';
import '../widgets/ui/motion.dart';

enum _Part { warm, main, stretch }

/// One set, or one stretch of the way.
class _Turn {
  final SportStep step;
  final int number; // the set, from 1
  final int rest;
  final _Part part;
  const _Turn(this.step, this.number, this.rest, this.part);
}

List<_Turn> _turns(ReadyWorkout w, {required bool rounds, required bool going}) => [
      if (!going) for (final s in warmUp) _Turn(s, 1, 0, _Part.warm),
      if (rounds) ...[
        for (var r = 1; r <= w.steps.map((s) => s.sets).reduce(math.max); r++)
          for (final s in w.steps)
            if (r <= s.sets) _Turn(s, r, s == w.steps.last && r < s.sets ? math.max(60, s.rest) : 0, _Part.main),
      ] else ...[
        for (final s in w.steps)
          for (var n = 1; n <= s.sets; n++) _Turn(s, n, s.rest, _Part.main),
      ],
      if (!going) for (final s in stretching) _Turn(s, 1, 0, _Part.stretch),
    ];

/// Today's session, done together: one move at a time, a tap when a set is
/// done, and the coach resting along between sets. What was done is written
/// down at the end, whole or not.
class SessionScreen extends ConsumerStatefulWidget {
  final ReadyWorkout workout;
  final bool circuit, going;
  const SessionScreen(this.workout, {super.key, this.circuit = false, this.going = false});

  /// Opens the session of the open day and writes down what comes of it.
  static Future<void> open(BuildContext context, WidgetRef ref) async {
    final t = ref.read(sportTodayProvider);
    if (t.ready == null) return;
    final did = await Navigator.of(context).push<({int minutes, bool light, int effort})>(
        MaterialPageRoute(builder: (_) => SessionScreen(t.ready!, circuit: t.plan!.plan.circuit, going: t.plan!.workout.going)));
    if (did == null || !context.mounted) return;
    await WidgetsBinding.instance.endOfFrame; // the page below is awake again
    if (context.mounted) writeWorkout(ref, minutes: did.minutes, light: did.light, effort: did.effort);
  }

  @override
  ConsumerState<SessionScreen> createState() => _SessionScreenState();
}

class _SessionScreenState extends ConsumerState<SessionScreen> {
  late final List<_Turn> _all = _turns(widget.workout, rounds: widget.circuit || widget.workout.quick, going: widget.going);
  final _easier = <SportStep, SportStep>{}; // changed by hand for a lighter one
  final _began = DateTime.now();
  int _at = 0;
  DateTime? _rests; // until
  DateTime? _counts; // when this turn's count ends, or began for minutes
  Timer? _tick;
  bool _ends = false;
  int _effort = 0, _done = 0;
  late int _minutes;

  @override
  void initState() {
    super.initState();
    Flipbook.stay(); // the phone lies on the floor meanwhile
    PhonePower.stayOn(true);
    if (_all.first.step.mins > 0) _counts = DateTime.now();
    _tick = Timer.periodic(const Duration(milliseconds: 500), (_) => _beat());
  }

  @override
  void dispose() {
    _tick?.cancel();
    PhonePower.stayOn(false);
    Flipbook.leave();
    super.dispose();
  }

  void _beat() {
    if (_ends || (_rests == null && _counts == null)) return;
    final now = DateTime.now();
    if (_rests != null && !now.isBefore(_rests!)) {
      _ring();
      return setState(_begin);
    }
    if (_rests == null && _turn.step.secs > 0 && !now.isBefore(_counts!)) {
      _ring();
      return _next();
    }
    setState(() {});
  }

  void _ring() {
    HapticFeedback.heavyImpact();
    PaperSounds.play(PaperSound.check);
  }

  _Turn get _turn => _all[_at];
  SportStep get _step => _easier[_turn.step] ?? _turn.step;

  /// Ready for the turn at [_at].
  void _begin() {
    _rests = null;
    _counts = _turn.step.mins > 0 ? DateTime.now() : null;
  }

  void _next() {
    HapticFeedback.lightImpact();
    if (_turn.part == _Part.main) _done++;
    final rest = _turn.rest;
    if (_at == _all.length - 1) return _finish();
    setState(() {
      _at++;
      _begin();
      if (rest > 0 && _turn.part == _Part.main) _rests = DateTime.now().add(Duration(seconds: rest));
    });
  }

  void _skipPart() {
    final to = _all.indexWhere((t) => t.part.index > _turn.part.index);
    if (to < 0) return _finish();
    setState(() {
      _at = to;
      _begin();
    });
  }

  void _finish() {
    if (_done == 0) return Navigator.of(context).pop();
    final took = (DateTime.now().difference(_began).inSeconds / 60).round(), all = _all.where((t) => t.part == _Part.main).length;
    // tapped through at the end, or left the phone in the locker
    _minutes = took * 2 >= widget.workout.minutes || _done < all ? took.clamp(1, 240) : widget.workout.minutes;
    setState(() => _ends = true);
  }

  bool get _light => widget.workout.light || _done * 2 < _all.where((t) => t.part == _Part.main).length;

  static String _clock(int s) => '${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => PopScope(
        canPop: _done == 0 || _ends,
        onPopInvokedWithResult: (did, _) => did ? null : _finish(),
        child: Scaffold(
          backgroundColor: context.palette.paper,
          body: PaperBackground(
            kind: PaperKind.ruled,
            child: Column(children: [
              const CoverStrip(),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: LayoutBuilder(
                    builder: (context, box) => SingleChildScrollView(
                      padding: const EdgeInsetsDirectional.fromSTEB(44, 12, 22, 16),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(minHeight: box.maxHeight - 26),
                        child: Column(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: _ends ? _theEnd(context) : (_rests != null ? _resting(context) : _moving(context))),
                      ),
                    ),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _top(BuildContext context, Speak say) {
    final main = [for (final t in _all) if (t.part == _Part.main) t.step], moves = <SportStep>[];
    for (final s in main) {
      if (!moves.contains(s)) moves.add(s);
    }
    final where = switch (_turn.part) {
      _Part.warm => const Say('إحماء 7 دقايق', 'Warming up, 7 minutes'),
      _Part.stretch => const Say('إطالة 5 دقايق', 'Stretching, 5 minutes'),
      _ => Say('${moves.indexOf(_turn.step) + 1} من ${moves.length}', '${moves.indexOf(_turn.step) + 1} of ${moves.length}'),
    };
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(say(widget.workout.title), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleLarge?.copyWith(color: context.myInk, height: 1.2)),
          const SizedBox(height: 5),
          Pencilled(say(where)),
        ]),
      ),
      InkWord(say(const Say('كفاية كده', 'Enough for now')), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: _finish),
    ]);
  }

  List<Widget> _moving(BuildContext context) {
    final say = speakOf(ref), lang = ref.watch(localeProvider).languageCode, s = _step, light = easier(s, ref.watch(soreProvider));
    final now = DateTime.now();
    final String? clock = s.mins > 0
        ? _clock(now.difference(_counts!).inSeconds)
        : (s.secs > 0 && _counts != null ? _clock((_counts!.difference(now).inMilliseconds / 1000).ceil().clamp(0, 999)) : null);
    final sets = _turn.step.sets;
    return [
      _top(context, say),
      Column(children: [
        MovePicture(s.what, size: 220),
        const SizedBox(height: 10),
        Text(moveTitle(s.what, say), textAlign: TextAlign.center, style: bigTitle(context, size: 25)),
        const SizedBox(height: 2),
        Text(
          sets > 1 ? say(Say('المرة ${_turn.number} من $sets: ${s.once('ar')}', 'Set ${_turn.number} of $sets: ${s.once('en')}')) : s.once(lang),
          textAlign: TextAlign.center,
          style: context.text.titleMedium?.copyWith(color: CategoryColors.fitness, height: 1.4),
        ),
        if (clock != null) Text(clock, textDirection: TextDirection.ltr, style: context.text.displaySmall?.copyWith(color: context.palette.pen, height: 1.3)),
        const SizedBox(height: 6),
        Pencilled(say(s.what.how), align: TextAlign.center),
      ]),
      Column(children: [
        const SizedBox(height: 14),
        if (s.secs > 0 && _counts == null)
          InkButton(label: say(const Say('ابدأ العد', 'Start the count', 'ابدئي العد')), onPressed: () => setState(() => _counts = DateTime.now().add(Duration(seconds: s.each ? s.secs * 2 : s.secs))))
        else
          InkButton(label: say(const Say('خلّصتها', 'Done')), onPressed: _next),
        Wrap(alignment: WrapAlignment.center, spacing: 14, children: [
          if (_turn.part != _Part.main)
            InkWord(say(_turn.part == _Part.warm ? const Say('عملت الإحماء', 'I am warm already') : const Say('هعملها بعدين', 'I will stretch later')), small: true, color: context.pencil, onTap: _skipPart),
          if (_turn.part == _Part.main && light != null)
            InkWord(say(const Say('بديل أخف', 'An easier one')), small: true, color: context.coachInk, onTap: () => setState(() => _easier[_turn.step] = light)),
          InkWord(say(const Say('حاسس بوجع', 'Something hurts', 'حاسة بوجع')), small: true, color: context.pencil, onTap: () => _hurts(context)),
        ]),
      ]),
    ];
  }

  List<Widget> _resting(BuildContext context) {
    final say = speakOf(ref), left = (_rests!.difference(DateTime.now()).inMilliseconds / 1000).ceil().clamp(0, 999);
    final dry = ref.watch(ambienceProvider).fasting, s = _step;
    return [
      _top(context, say),
      Column(children: [
        CoachPicture(CoachScene.hello, size: 210, doing: dry || _at.isEven ? CoachMood.breathe : CoachMood.water),
        Text(say(const Say('راحة', 'Rest')), style: bigTitle(context)),
        Text(_clock(left), textDirection: TextDirection.ltr, style: context.text.displayMedium?.copyWith(color: context.palette.pen, height: 1.2)),
        const SizedBox(height: 8),
        Row(mainAxisSize: MainAxisSize.min, children: [
          MovePicture(s.what, size: 64),
          const SizedBox(width: 10),
          Flexible(child: Pencilled('${say(const Say('اللي بعده', 'Next'))}: ${moveTitle(s.what, say).split('\n').first}')),
        ]),
      ]),
      InkButton(label: say(const Say('جاهز، نكمّل', 'Ready, go on', 'جاهزة، نكمّل')), onPressed: () => setState(_begin)),
    ];
  }

  List<Widget> _theEnd(BuildContext context) {
    final say = speakOf(ref);
    return [
      const SizedBox.shrink(),
      Column(children: [
        const CoachPicture(CoachScene.proud, size: 210),
        Text(say(const Say('خلصت! ربنا يبارك في صحتك.', 'Done! May Allah bless your health.', 'خلصتي! ربنا يبارك في صحتك.')), textAlign: TextAlign.center, style: bigTitle(context)),
        const SizedBox(height: 14),
        Pencilled(say(const Say('كان عامل إزاي؟', 'How was it?'))),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          for (var e = 1; e <= 3; e++)
            Expanded(
              child: Semantics(
                button: true,
                selected: _effort == e,
                child: TapScale(
                  onTap: () => setState(() => _effort = e),
                  child: Column(children: [
                    EffortFace(e, on: _effort == e),
                    Text(say(effortNames[e - 1]), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: _effort == e ? context.myInk : context.pencil, height: 1.35)),
                  ]),
                ),
              ),
            ),
        ]),
        if (_effort == 3) Pencilled(say(const Say('في أول 8 أسابيع، ده السقف. المرة الجاية أخف شوية.', 'In the first 8 weeks this is the ceiling. A little easier next time.')), align: TextAlign.center),
        const SizedBox(height: 16),
        NumberStepper(value: _minutes, min: 1, max: 240, color: CategoryColors.fitness, unit: say(const Say('دقيقة', 'minutes')), onChanged: (v) => setState(() => _minutes = v)),
      ]),
      Column(children: [
        const SizedBox(height: 16),
        InkButton(label: say(const Say('نكتبها', 'Write it down')), onPressed: () => Navigator.of(context).pop((minutes: _minutes, light: _light, effort: _effort))),
        InkWord(say(const Say('من غير ما نكتب', 'Without writing it')), small: true, color: context.pencil, onTap: () => Navigator.of(context).pop()),
      ]),
    ];
  }

  void _hurts(BuildContext context) => showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => Consumer(builder: (context, ref, _) {
          final say = speakOf(ref);
          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 0, 22, 20),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(say(const Say('وقّف دلوقتي وخد نفسك', 'Stop now and breathe', 'وقّفي دلوقتي وخدي نفسك')), style: context.text.titleLarge),
                for (final s in stopSigns) Padding(padding: const EdgeInsets.only(top: 10), child: Text(say(s), style: context.text.bodyLarge?.copyWith(height: 1.5))),
              ]),
            ),
          );
        }),
      );
}
