import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/page_lines.dart';
import '../data/together_lines.dart';
import '../factories/section_factory.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/day_score.dart' show fardPrayers;
import '../logic/next_step.dart';
import '../logic/prayer_schedule.dart';
import '../logic/room_map.dart';
import '../logic/season_life.dart';
import '../logic/together.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/garden_provider.dart';
import '../providers/next_step_provider.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/ai/next_step_card.dart';
import '../widgets/companion/companion_card.dart' show openToday;
import '../widgets/dashboard/hero_header.dart' show formatGregorian, formatHijri;
import '../widgets/dashboard/prayer_widgets.dart' show fmtTime, setFard;
import '../widgets/garden/window_route.dart';
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/flipbook.dart';
import '../widgets/illustrations/room.dart';
import '../widgets/illustrations/sheep_pet.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/ink_text.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/room/nook_card.dart';
import '../widgets/room/pop_up.dart';
import '../widgets/sky/coach_stage.dart' show answerTo;
import '../widgets/sky/page_scene.dart';
import '../widgets/sky/sky_strip.dart' show SkySpeech, coachFigure;
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';
import 'together_screen.dart';

/// Whether the notebook's cover has been turned since the app started.
final bookOpenProvider = StateProvider<bool>((ref) => false);

/// Away for longer than this, the user comes back to the whole room.
const awhile = Duration(minutes: 10);

/// Whether today is shown as a list, rather than as the room.
final dayListProvider = StateProvider<bool>((ref) => false);

/// The home: the notebook opens and the coach's room stands up out of it. Every
/// part of the day has its corner there. Going to one, the eye moves closer,
/// the coach walks over, and the corner's card stands up in front of it. What
/// is done together is done right there, in the room.
class RoomHome extends ConsumerStatefulWidget {
  /// Kept free at the bottom, for the tabs.
  final double below;
  const RoomHome({super.key, this.below = 0});

  @override
  ConsumerState<RoomHome> createState() => _RoomHomeState();
}

class _RoomHomeState extends ConsumerState<RoomHome> with TickerProviderStateMixin, FlipbookState {
  static const _whole = Offset(180, 176), _close = 1.85, _coach = 112.0;
  static final _spot = roomAt(6.0, 4.0); // where the coach is when nothing's going on

  late final _cover = AnimationController(vsync: this, duration: const Duration(milliseconds: 1300));
  late final _rise = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500));
  late final _cam = AnimationController(vsync: this, duration: const Duration(milliseconds: 950), value: 1);
  late final _walk = AnimationController(vsync: this, value: 1)..addStatusListener((_) => _redraw());
  late final _fold = AnimationController(vsync: this, duration: const Duration(milliseconds: 620));
  late final _lift = AnimationController(vsync: this, duration: const Duration(milliseconds: 420)); // up, over the whole section
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  Offset _from = _spot, _to = _spot, _lookFrom = _whole, _lookTo = _whole;
  double _zoomFrom = 1, _zoomTo = 1;
  RoomNook? _at;
  String? _page; // the section that's open in the corner
  bool _wide = false; // the whole section, rather than its short card
  Deed? _with; // being done together now
  String? _fard; // the prayer it is
  DateTime _since = DateTime(0);
  CoachMood? _now;
  String? _says;
  VoidCallback? _answer; // what a tap on what it says does
  int? _lighting, _petted; // the lantern a spark is flying to; the page the cat was stroked on
  bool _leaving = false; // on the way out through the window
  int _turn = 0;
  Timer? _opening, _hush, _then;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  Offset get _feet => Offset.lerp(_from, _to, Curves.easeInOut.transform(_walk.value))!;
  double get _near => Curves.easeInOutCubic.transform(_cam.value);

  void _redraw() {
    if (mounted) setState(() {});
  }

  void _run(AnimationController c, {double from = 0}) => _still ? c.value = 1 : c.forward(from: from);

  /// Back after a while, it's the whole room again.
  late final AppLifecycleListener _life;
  DateTime? _gone;

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(
      onHide: () => _gone = DateTime.now(),
      onShow: () {
        if (_gone != null && _with == null && DateTime.now().difference(_gone!) > awhile) _go(null);
      },
    );
    if (ref.read(bookOpenProvider)) _cover.value = _rise.value = 1;
    _cover.addListener(() {
      if (_cover.value > 0.45 && !ref.read(bookOpenProvider)) ref.read(bookOpenProvider.notifier).state = true;
    });
    _rise.addStatusListener((s) => s.isCompleted ? _hello() : null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!DateUtils.isSameDay(ref.read(currentDateProvider), ref.read(timeProvider))) openToday(ref);
      scheduleCoachNote(ref, AppLocalizations.of(context));
      if (_rise.isCompleted) _hello();
    });
  }

  @override
  void dispose() {
    _life.dispose();
    if (_with != null) Flipbook.leave();
    for (final t in [_opening, _hush, _then]) {
      t?.cancel();
    }
    for (final c in [_cover, _rise, _cam, _walk, _fold, _lift, _fly]) {
      c.dispose();
    }
    super.dispose();
  }

  // -------------------------------------------------------- opening the book

  void _open() {
    _opening?.cancel();
    if (!mounted || _cover.value > 0) return;
    if (_still) {
      _cover.value = _rise.value = 1;
      return;
    }
    PaperSounds.play(PaperSound.page);
    _cover.forward();
    _then = Timer(const Duration(milliseconds: 750), () {
      if (mounted) _rise.forward();
    });
  }

  /// What the coach has to say in the whole room: a question of its own, or the
  /// next thing to do. A tap goes there.
  void _hello() {
    if (!mounted || _at != null || _now != null) return;
    final lang = ref.read(localeProvider).languageCode, her = ref.read(speaksToHerProvider), l10n = AppLocalizations.of(context);
    void answerIt() {
      final note = ref.read(showNoteProvider.notifier); // the list has it, and this page is gone by then
      ref.read(dayListProvider.notifier).state = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => note.state++);
    }

    if (ref.read(asksNameProvider)) return _say(l10n.get('companionAskName', her: her), CoachMood.wave, tap: answerIt);
    if (ref.read(openingProvider)?.of(lang, her: her) case final line?) return _say(line, CoachMood.wave, tap: answerIt);
    final step = ref.read(nextStepsProvider).firstOrNull;
    if (step == null) return;
    final tone = ref.read(coachToneProvider(step.id));
    _say('${step.emoji} ${stepText(l10n, step, her: her, tone: tone, name: ref.read(companionPrefsProvider).name)}', CoachMood.wave, tap: () => _follow(step));
  }

  /// Goes to what a suggestion is about.
  void _follow(NextStep step) {
    final page = pageOfStep(step);
    if (page != null && _sections().any((s) => s.id == page)) return _go(RoomNook.of(page), page);
    if ((step.lead ?? step.action) case final action?) runStep(context, ref, step, instead: action);
  }

  // ---------------------------------------------------- what the coach does

  void _say(String? text, CoachMood mood, {VoidCallback? tap, Duration? hold}) {
    setState(() {
      _says = text;
      _now = mood;
      _answer = tap;
    });
    _hush?.cancel();
    _hush = Timer(hold ?? Duration(milliseconds: tap == null ? 4200 : 7500), () {
      if (mounted) setState(() => _says = _now = _answer = null);
    });
  }

  void _act(CoachMood mood, [List<Say>? lines]) => _say(lines == null ? null : PageSceneState.line(ref, lines, _turn++), mood);

  void _recorded(DailyEntry? before, DailyEntry after) {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    if (before != null && before.id == after.id) {
      final lit = fardPrayers.indexWhere((k) => after.prayerStatus[k]?.fard == true && before.prayerStatus[k]?.fard != true);
      if (lit >= 0 && !_still) {
        setState(() => _lighting = lit);
        _fly.forward(from: 0).then((_) {
          if (mounted) setState(() => _lighting = null);
        });
      }
    }
    final answer = answerTo(ref, before, after, turn: _turn);
    if (answer != null) _act(answer.mood, answer.lines);
  }

  // ------------------------------------------------------ around the room

  /// Goes up to a corner, or back to the whole room.
  void _go(RoomNook? to, [String? page]) {
    _then?.cancel();
    if (to == _at) {
      if (page != null) setState(() => _page = page);
      return;
    }
    if (_with != null) _leave();
    HapticFeedback.selectionClick();
    _hush?.cancel();
    final look = Offset.lerp(_lookFrom, _lookTo, _near)!, zoom = _zoomFrom + (_zoomTo - _zoomFrom) * _near;
    setState(() {
      _lookFrom = look;
      _zoomFrom = zoom;
      _lookTo = to?.look ?? _whole;
      _zoomTo = to == null ? 1 : _close;
      _from = _feet;
      _to = to?.feet ?? _spot;
      _at = to;
      _page = page;
      _wide = false;
      _says = _now = _answer = null;
    });
    _fold.value = 0;
    _lift.reverse();
    _run(_cam);
    if (_still) {
      _walk.value = 1;
    } else {
      _walk.duration = Duration(milliseconds: (450 + (_to - _from).distance * 8).round());
      _walk.forward(from: 0);
    }
    if (to == null) return;
    _then = Timer(_still ? Duration.zero : const Duration(milliseconds: 800), () {
      if (!mounted || _at == null) return;
      PaperSounds.play(PaperSound.crinkle);
      _run(_fold);
      // days of rest have their own page there, with nothing to count
      if (_at == RoomNook.rug && (_page ?? 'prayer') == 'prayer' && ref.read(ambienceProvider).resting) {
        setState(() => _wide = true);
        _run(_lift);
      }
    });
  }

  void _back() {
    if (_with != null) return _leave();
    if (_wide) return _widen(false);
    _go(null);
  }

  /// The whole section, or its short card again.
  void _widen(bool wide) {
    PaperSounds.play(PaperSound.crinkle);
    setState(() => _wide = wide);
    wide ? _run(_lift, from: _lift.value) : (_still ? _lift.value = 0 : _lift.reverse());
  }

  /// Does it with the user, here.
  void _begin(Deed deed) {
    final fard = ref.read(scheduleProvider).currentFard(ref.read(timeProvider));
    if (deed == Deed.water || deed == Deed.iftar) {
      TogetherScreen.open(context, ref, deed);
      return;
    }
    if (deed == Deed.prayer && fard == null) return;
    if (_with == null) Flipbook.stay(); // nobody touches the phone meanwhile
    _hush?.cancel();
    setState(() {
      _with = deed;
      _fard = fard;
      _since = DateTime.now();
      _wide = false;
      _says = _now = _answer = null;
    });
    _lift.reverse();
  }

  void _leave({bool done = false}) {
    final deed = _with;
    if (deed == null) return;
    Flipbook.leave();
    setState(() => _with = null);
    if (!done) return;
    TogetherScreen.record(context, ref, deed, DateTime.now().difference(_since), fard: _fard);
    _then?.cancel();
    _then = Timer(const Duration(milliseconds: 4600), () => mounted && _with == null && !_wide ? _go(null) : null);
  }

  /// Out through the window to the garden. [floor] is the room's own box.
  /// The tags and the speech go first, so only the room itself comes closer.
  Future<void> _outside(BuildContext floor) async {
    if (_leaving) return;
    HapticFeedback.selectionClick();
    setState(() => _leaving = true);
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && floor.mounted) await openGardenThrough(floor, roomGlass, home: true);
    if (mounted) setState(() => _leaving = false);
  }

  void _tapped(Offset at, List<SectionDef> sections, BuildContext floor) {
    if (Rect.fromCenter(center: roomCat + const Offset(0, -5), width: 40, height: 28).contains(at)) {
      HapticFeedback.lightImpact();
      return setState(() => _petted = page.value);
    }
    if (_with != null) return;
    if (Rect.fromLTWH(_feet.dx - 24, _feet.dy - 96, 48, 96).contains(at) && !_walk.isAnimating) {
      HapticFeedback.lightImpact();
      if (_at == null && _says == null) return _hello();
      final around = ref.read(ambienceProvider), season = seasonSays(around), about = pageLines[_page ?? ''] ?? anyPageLines;
      final moods = around.resting ? const [CoachMood.flower, CoachMood.cat, CoachMood.hug] : const [CoachMood.happy, CoachMood.wave, CoachMood.cat];
      return _act(moods[_turn % 3], season.isNotEmpty && _turn.isOdd ? season : about);
    }
    if ((_at == null || _at == RoomNook.desk) && roomWindow.contains(at) && ref.read(gardenGlimpseProvider) != null) {
      _outside(floor);
      return;
    }
    final near = [
      for (final n in RoomNook.values)
        if (n.hit.contains(at) && sections.any((s) => RoomNook.of(s.id) == n)) n
    ]..sort((a, b) => (a.hit.center - at).distance.compareTo((b.hit.center - at).distance));
    if (near.isNotEmpty) _go(near.first);
  }

  List<SectionDef> _sections() => SectionFactoryProvider.getFactory(ref.read(userRoleProvider)).sections(context, ref, ref.read(dailyEntryProvider));

  // ------------------------------------------------------------- the page

  @override
  Widget build(BuildContext context) {
    ref.listen(dailyEntryProvider, _recorded);
    ref.listen(nextStepsProvider.select((s) => s.firstOrNull?.id), (_, id) {
      // once it's done being glad about the last one
      if (id != null && _at == null) {
        _then?.cancel();
        _then = Timer(const Duration(seconds: 5), _hello);
      }
    });
    if (_cover.value == 0 && _opening == null && (ModalRoute.of(context)?.isCurrent ?? true)) {
      _opening = Timer(const Duration(milliseconds: 450), () {
        _opening = null;
        // a page may have come over it meanwhile: it opens once that's closed
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) _open();
      });
    }
    final data = ref.watch(dailyEntryProvider);
    final sections = SectionFactoryProvider.getFactory(ref.watch(userRoleProvider)).sections(context, ref, data);
    final step = ref.watch(nextStepsProvider).firstOrNull, next = step == null ? null : pageOfStep(step);
    final here = [for (final s in sections) if (_at != null && RoomNook.of(s.id) == _at) s];
    final open = here.where((s) => s.id == _page).firstOrNull ?? here.firstOrNull;
    final quick = _quick(context, step);
    return PopScope(
      canPop: _at == null,
      onPopInvokedWithResult: (popped, _) => popped ? null : _back(),
      child: LayoutBuilder(builder: (context, box) {
        final size = box.biggest, typing = MediaQuery.viewInsetsOf(context).bottom > 0;
        final view = _View(this, size, top: MediaQuery.viewPaddingOf(context).top, below: typing ? 8 : widget.below, chips: quick.isEmpty ? 0 : 58 * MediaQuery.textScalerOf(context).scale(1));
        return Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
          const PaperBackground(topOffset: 40, child: SizedBox.expand()),
          AnimatedBuilder(
            animation: Listenable.merge([_rise, _cam, _walk, _fold, _lift]),
            builder: (context, _) {
              final (at, z) = view.place;
              final room = roomSize * z;
              return Stack(clipBehavior: Clip.none, children: [
                Positioned(
                  left: at.dx,
                  top: at.dy,
                  width: room.width,
                  height: room.height,
                  child: StandingUp(rise: _rise.value, picture: () => FittedBox(child: _room(context, data, sections, next, open?.id))),
                ),
              ]);
            },
          ),
          _top(context, view),
          if (!typing && !_leaving) _speech(view),
          _bottom(context, view, quick),
          if (open != null && _with == null) _card(context, view, here, open),
          if (_with case final deed?) _together(context, view, deed),
          AnimatedBuilder(animation: _fly, builder: (context, _) => _spark(view)),
          TurningCover(open: _cover, name: ref.watch(companionPrefsProvider).name, onTap: _open),
        ]);
      }),
    );
  }

  Widget _room(BuildContext context, DailyEntry data, List<SectionDef> sections, String? next, String? open) {
    final around = ref.watch(ambienceProvider), now = currentTime(ref), walking = _walk.isAnimating;
    final idle = open == null ? (seasonMood(around) ?? CoachMood.calm) : seasonMoodOn(open, around) ?? moodForPage(open, resting: around.resting, fasting: around.fasting);
    final gentle = _with == Deed.sport && around.resting;
    final mood = walking ? CoachMood.walk : (gentle ? CoachMood.stretch : _with?.move) ?? _now ?? idle;
    final pop = _rise.isCompleted ? 1.0 : Curves.easeOutBack.transform(((_rise.value - 0.62) / 0.38).clamp(0.0, 1.0));
    final feet = _feet, stands = _at?.stands ?? true, garden = ref.watch(gardenGlimpseProvider);
    return SizedBox.fromSize(
      size: roomSize,
      child: Builder(builder: (floor) => Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) => _tapped(d.localPosition, sections, floor),
              child: Stack(clipBehavior: Clip.none, children: [
                Positioned.fill(
                  child: RoomStill(
                    scale: (1.4 * MediaQuery.devicePixelRatioOf(context)).clamp(2.0, 4.5),
                    painter: RoomPainter(
                      around: around,
                      hour: now.hour,
                      minute: now.minute,
                      water: data.waterIntake,
                      work: data.mainTaskCompleted ? 1 : (data.mainTask.trim().isEmpty ? 0 : 0.4),
                      reading: data.quranRead ? 1 : 0,
                      garden: garden,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: RepaintBoundary(
                    child: AnimatedBuilder(
                      animation: page,
                      builder: (context, _) {
                        final p = _petted == null ? null : (page.value - _petted!) / 30;
                        return CustomPaint(
                          painter: RoomLifePainter(
                            sheep: false,
                            petted: p == null || p > 1 ? null : p,
                            around: around,
                            lanterns: [for (final (i, k) in fardPrayers.indexed) i != _lighting && data.prayerStatus[k]?.fard == true],
                            frame: _still ? 12 : page.value,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                Positioned(
                  left: feet.dx - _coach / 2,
                  top: feet.dy - _coach * 0.95,
                  child: Transform.scale(
                    scaleY: pop,
                    alignment: const Alignment(0, 0.9),
                    child: CoachWhole(style: coachFigure(ref), look: ref.watch(coachLookProvider), mood: mood, size: _coach, sits: walking || mood == CoachMood.pray ? null : !stands, room: true),
                  ),
                ),
                if (around.sheep) Positioned(left: feet.dx + 4, top: feet.dy - 66, child: SheepPet(around: around, hops: walking, scale: 0.88)),
              ]),
            ),
          ),
        ),
        if (_at == null && _rise.isCompleted && !_leaving)
          for (final n in RoomNook.values)
            if ([for (final s in sections) if (RoomNook.of(s.id) == n) s] case final held when held.isNotEmpty)
              Positioned(
                left: n.tag.dx - 60,
                top: n.tag.dy - 18,
                width: 120,
                height: 36,
                child: Center(child: _Tag(n, held, next: held.where((s) => s.id == next).firstOrNull, resting: around.resting, page: page, onTap: () => _go(n, held.any((s) => s.id == next) ? next : null))),
              ),
        if (_at == null && _rise.isCompleted && !_leaving && garden != null)
          Positioned(left: 192, top: 40, width: 120, height: 36, child: Center(child: _GardenTag(onTap: () => _outside(floor)))),
      ])),
    );
  }

  Widget _top(BuildContext context, _View view) {
    final p = context.palette, lang = ref.watch(localeProvider).languageCode, day = ref.watch(currentDateProvider);
    return Positioned(
      left: 0,
      right: 0,
      top: view.top,
      child: AnimatedSwitcher(
        duration: AppMotion.medium,
        layoutBuilder: (now, old) => Stack(alignment: AlignmentDirectional.topStart, children: [...old, if (now != null) now]),
        child: _at == null
            ? Padding(
                key: const ValueKey('day'),
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(fit: BoxFit.scaleDown, child: Text(formatGregorian(day, lang), style: context.text.headlineSmall?.copyWith(color: p.ink, height: 1.3))),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(formatHijri(day, lang), style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.3))),
                ]),
              )
            : Padding(
                key: const ValueKey('back'),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
                child: _with != null
                    ? const SizedBox.shrink()
                    : DecoratedBox(
                        decoration: BoxDecoration(color: p.paper, borderRadius: BorderRadius.circular(10)),
                        child: PaperButton(label: AppLocalizations.of(context).get('roomBack', her: ref.watch(speaksToHerProvider)), onTap: () => _go(null)),
                      ),
              ),
      ),
    );
  }

  Widget _speech(_View view) => AnimatedBuilder(
        animation: Listenable.merge([_cam, _fold]),
        builder: (context, child) {
          final (at, z) = view.place;
          final feet = at + _to * z, left = feet.dx < view.size.width / 2 - 1, says = _says;
          final high = 40.0 + 34 * MediaQuery.textScalerOf(context).scale(1) * (_at == null ? 1.5 : 1);
          return Stack(children: [
            Positioned(
              left: left ? feet.dx + 32 * z : 10,
              right: left ? 10 : view.size.width - feet.dx + 32 * z,
              top: math.max(view.top + 4, feet.dy - 84 * z - high / 2 + 18),
              height: high,
              child: AnimatedSwitcher(
                duration: AppMotion.medium,
                child: says == null || _walk.isAnimating
                    ? const SizedBox.shrink()
                    : SkySpeech(
                        key: ValueKey(says),
                        text: says,
                        coachOnLeft: left,
                        lines: _at == null ? 4 : 2,
                        onTap: () {
                          final answer = _answer;
                          setState(() => _says = _answer = _now = null);
                          answer?.call();
                        },
                      ),
              ),
            ),
          ]);
        },
      );

  // ----------------------------------------------------- without going there

  /// What can be recorded with one tap from the whole room.
  List<_Quick> _quick(BuildContext context, NextStep? step) {
    final l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode;
    final around = ref.watch(ambienceProvider), data = ref.watch(dailyEntryProvider), hidden = {for (final n in RoomNook.values) ...n.pages}
        .difference({for (final s in _sections()) s.id});
    final prayers = ref.watch(scheduleProvider), now = currentTime(ref);
    final fard = prayers.currentFard(now), after = prayers.nextFard(now);
    const wood = Color(0xFFB07A2A), blue = Color(0xFF3E86B5), green = Color(0xFF3F6350);
    const said = {StepAction.morningAzkar, StepAction.eveningAzkar, StepAction.sleepAzkar, StepAction.doHabit, StepAction.finishTask};
    final prays = !around.resting && !hidden.contains('prayer');
    return [
      if (prays && fard != null && data.prayerStatus[fard]?.fard != true)
        _Quick('🕌', l10n.fmt('roomPrayed', {'p': l10n.get(fard)}), l10n.get('roomOneTap'), wood, () => setFard(context, ref, fard, true))
      else if (step?.action case final action? when said.contains(action.type))
        _Quick(
            step!.emoji,
            switch (action.type) {
              StepAction.morningAzkar => l10n.get('restAdhkarAm'),
              StepAction.eveningAzkar => l10n.get('restAdhkarPm'),
              StepAction.sleepAzkar => l10n.get('restAdhkarSleep'),
              _ => '${step.args['h'] ?? step.args['t'] ?? l10n.get(action.label)}',
            },
            l10n.get(action.label),
            green,
            () => runStep(context, ref, step, instead: action)),
      if (!hidden.contains('water') && !around.fasting && data.waterIntake < 8)
        _Quick('💧', l10n.get('roomGlass'), '${data.waterIntake} / 8', blue, () {
          HapticFeedback.lightImpact();
          ref.read(dailyEntryProvider.notifier).updateWaterIntake(data.waterIntake + 1);
        }),
      if (prays && after != null) _Quick('🕌', l10n.get(after), fmtTime(prayers.timeOf(after)!, lang), wood, () => _go(RoomNook.rug, 'prayer')),
    ].take(2).toList();
  }

  Widget _bottom(BuildContext context, _View view, List<_Quick> quick) {
    final p = context.palette, home = _at == null && _rise.isCompleted;
    return AnimatedPositioned(
      duration: _still ? Duration.zero : AppMotion.medium,
      curve: AppMotion.emphasized,
      left: 18,
      right: 18,
      bottom: home ? view.below + 4 : -220,
      child: IgnorePointer(
        ignoring: !home,
        child: ExcludeSemantics(
          excluding: !home,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            IntrinsicHeight(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                for (final (i, q) in quick.indexed) ...[if (i > 0) const SizedBox(width: 10), Expanded(child: q)],
              ]),
            ),
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(48, 40)),
              onPressed: () {
                PaperSounds.play(PaperSound.page);
                ref.read(dayListProvider.notifier).state = true;
              },
              child: Text(AppLocalizations.of(context).get('roomList'), maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: p.muted, decoration: TextDecoration.underline, decorationColor: p.border)),
            ),
          ]),
        ),
      ),
    );
  }

  // ---------------------------------------------------------- in a corner

  /// Stands up from the bottom of the notebook.
  Widget _standing(BuildContext context, _View view, Widget card) => Positioned(
        left: 14,
        right: 14,
        bottom: view.below + 4,
        child: AnimatedBuilder(
          animation: _fold,
          builder: (context, child) => IgnorePointer(
            ignoring: _fold.value < 0.5,
            child: Transform(
              alignment: Alignment.bottomCenter,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0013)
                ..rotateX((1 - Curves.easeOutBack.transform(_fold.value)) * 1.5),
              child: Opacity(opacity: (_fold.value * 3).clamp(0.0, 1.0), child: child),
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(boxShadow: [BoxShadow(color: context.palette.shadow, blurRadius: 18, offset: const Offset(0, 8))]),
            child: card,
          ),
        ),
      );

  Widget _card(BuildContext context, _View view, List<SectionDef> here, SectionDef open) => _standing(
        context,
        view,
        AnimatedSize(
          duration: _still ? Duration.zero : AppMotion.medium,
          curve: AppMotion.emphasized,
          alignment: Alignment.bottomCenter,
          child: NookCard(
            sections: here,
            open: open,
            whole: _wide,
            high: math.max(120, (view.size.height - view.below - view.top) * 0.62 - 90),
            onSection: (id) => setState(() => _page = id),
            onDeed: _begin,
            onWhole: () => _widen(!_wide),
          ),
        ),
      );

  /// While it's being done: the coach does it above, and one button ends it.
  Widget _together(BuildContext context, _View view, Deed deed) {
    final p = context.palette, words = deedWords[deed]!, lang = ref.watch(localeProvider).languageCode;
    String say(Say s) => s.named(ref.watch(companionPrefsProvider).name).of(lang, her: ref.watch(speaksToHerProvider));
    final task = deed == Deed.task ? ref.watch(dailyEntryProvider).mainTask.trim() : '';
    return _standing(
      context,
      view,
      SketchBorder(
        color: p.border,
        fill: p.card,
        seed: 27,
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(say(words.title), textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.35)),
          const SizedBox(height: 4),
          Text(task.isEmpty ? say(words.line) : task, textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.muted, height: 1.4)),
          // prayer isn't timed
          if (deed != Deed.prayer)
            Flip(builder: (context, _, __) {
              final s = DateTime.now().difference(_since).inSeconds;
              return Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', textDirection: TextDirection.ltr, style: context.text.titleLarge?.copyWith(color: p.pen));
            }),
          const SizedBox(height: 12),
          PaperButton(label: say(words.done), filled: true, color: const Color(0xFF3F6350), onTap: () => _leave(done: true)),
          TextButton(onPressed: _leave, child: Text(AppLocalizations.of(context).get('nsLater'), style: context.text.titleSmall?.copyWith(color: p.muted))),
        ]),
      ),
    );
  }

  /// A prayer goes up to its lantern, as a spark.
  Widget _spark(_View view) {
    final i = _lighting;
    if (i == null || !_fly.isAnimating) return const SizedBox.shrink();
    final (at, z) = view.place;
    final v = Curves.easeInOut.transform(_fly.value);
    final o = Offset.lerp(at + (_to - const Offset(0, 40)) * z, at + (roomLantern(i) + const Offset(0, 14)) * z, v)! + Offset(math.sin(v * math.pi) * 40, 0);
    return Stack(children: [
      Positioned(
        left: o.dx - 30,
        top: o.dy - 30,
        child: const IgnorePointer(
          child: SizedBox.square(
            dimension: 60,
            child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0xFFFFF3C4), Color(0xCCFFC94A), Color(0x00FFC24A)], stops: [0.1, 0.32, 1]))),
          ),
        ),
      ),
    ]);
  }
}

/// Where the room is on the screen.
class _View {
  final _RoomHomeState room;
  final Size size;
  final double top, below, chips;
  const _View(this.room, this.size, {required this.top, required this.below, required this.chips});

  (Offset, double) get place {
    final v = room._near, look = Offset.lerp(room._lookFrom, room._lookTo, v)!, zoom = room._zoomFrom + (room._zoomTo - room._zoomFrom) * v;
    final near = ((zoom - 1) / (_RoomHomeState._close - 1)).clamp(0.0, 1.0);
    // from afar it all fits between the day's name and what's under it
    final from = top + 78, to = size.height - below - chips - 48;
    final afar = math.min(size.width / roomSize.width, math.max(0.5, (to - from) / (roomSize.height - 14)));
    final close = size.width / roomSize.width;
    final z = zoom * (afar + (close - afar) * near);
    // up close, over the card that stands in front
    final up = Curves.easeInOut.transform(room._fold.value), over = Curves.easeInOut.transform(room._lift.value);
    final eye = lerpY((from + to) / 2, size.height * (0.45 - 0.144 * up - 0.1 * over), near);
    return (Offset(size.width / 2, eye) - look * z, z);
  }

  static double lerpY(double a, double b, double t) => a + (b - a) * t;
}

/// A corner's little paper tag. The one with the next thing to do is named.
class _Tag extends StatelessWidget {
  final RoomNook nook;
  final List<SectionDef> held;
  final SectionDef? next;
  final bool resting;
  final ValueNotifier<int> page;
  final VoidCallback onTap;
  const _Tag(this.nook, this.held, {required this.next, required this.resting, required this.page, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final next = this.next, counted = held.map((s) => s.progress).nonNulls, done = counted.isNotEmpty && counted.every((v) => v >= 1);
    final icon = resting && nook == RoomNook.rug ? '🌸' : nook.icon;
    return Semantics(
      button: true,
      label: held.map((s) => s.title).join('، '),
      excludeSemantics: true,
      child: TapScale(
        onTap: onTap,
        child: AnimatedBuilder(
          animation: page,
          builder: (context, child) => Transform.translate(offset: Offset(0, next == null ? 0 : math.sin(page.value * 0.55) * 2.2), child: child),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: next == null ? 5 : 9, vertical: 4),
            decoration: BoxDecoration(
              color: next == null ? const Color(0xF2FFFBF2) : const Color(0xFF3F6350),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [BoxShadow(color: Color(0x44352A40), blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: next == null
                ? EmojiGlyph(done ? '✅' : icon, size: 19, color: const Color(0xFF3B2A22))
                : FittedBox(fit: BoxFit.scaleDown, child: Text(next.title, maxLines: 1, style: context.text.labelMedium?.copyWith(color: Colors.white, fontWeight: FontWeight.w800, height: 1.2))),
          ),
        ),
      ),
    );
  }
}

/// The window's tag, by the curtain: the way out to the garden.
class _GardenTag extends StatelessWidget {
  final VoidCallback onTap;
  const _GardenTag({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: AppLocalizations.of(context).get('gardenOpen'),
        excludeSemantics: true,
        child: TapScale(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xF2FFFBF2),
              borderRadius: BorderRadius.circular(14),
              boxShadow: const [BoxShadow(color: Color(0x44352A40), blurRadius: 4, offset: Offset(0, 2))],
            ),
            child: const EmojiGlyph('🌳', size: 19, color: Color(0xFF3B2A22)),
          ),
        ),
      );
}

class _Quick extends StatelessWidget {
  final String icon, name, note;
  final Color color;
  final VoidCallback onTap;
  const _Quick(this.icon, this.name, this.note, this.color, this.onTap);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      child: TapScale(
        onTap: onTap,
        child: SketchBorder(
          color: color,
          fill: Color.alphaBlend(color.withValues(alpha: 0.1), p.card),
          seed: name.length,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(children: [
            EmojiGlyph(icon, size: 26),
            const SizedBox(width: 8),
            Expanded(
              child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                FittedBox(fit: BoxFit.scaleDown, child: InkText(name, maxLines: 1, style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800, height: 1.25))),
                FittedBox(fit: BoxFit.scaleDown, child: Text(note, maxLines: 1, style: context.text.labelMedium?.copyWith(color: p.muted))),
              ]),
            ),
          ]),
        ),
      ),
    );
  }
}
