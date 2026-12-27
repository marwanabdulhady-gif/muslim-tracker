import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/page_lines.dart';
import '../../data/together_lines.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_sounds.dart';
import '../../logic/companion.dart' show Say, finishedNow;
import '../../logic/day_score.dart';
import '../../logic/season_life.dart';
import '../../logic/together.dart';
import '../../models/daily_entry.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../screens/together_screen.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/coach.dart';
import '../illustrations/sheep_pet.dart';
import 'page_scene.dart';
import 'sky_strip.dart' show SkySpeech, coachFigure;

/// Whether the coach has left its circle beside the tabs for the page.
final coachOutProvider = StateProvider<bool>((ref) => false);

/// Whether a prayer, Quran or adhkar is among what changed.
bool worshipIn(DailyEntry before, DailyEntry after) =>
    before.quranRead != after.quranRead ||
    before.quranPages != after.quranPages ||
    before.azkar.toString() != after.azkar.toString() ||
    fardPrayers.any((k) => before.prayerStatus[k]?.fard != after.prayerStatus[k]?.fard);

/// What the coach does and says about something added to the day; no lines when
/// it was taken back, and null when it's nothing to it.
({CoachMood mood, List<Say>? lines})? answerTo(WidgetRef ref, DailyEntry? before, DailyEntry after, {bool worship = false, int turn = 0}) {
  if (before == null || before.id != after.id) return null;
  if (finishedNow(before, after) != null) return null; // the bigger celebration comes by itself
  final role = ref.read(userRoleProvider), habits = role == UserRole.child ? null : ref.read(habitsProvider);
  final was = DayScore.of(before, role, habits: habits).hasanat, now = DayScore.of(after, role, habits: habits).hasanat;
  if (now == was) return null;
  worship = worship || worshipIn(before, after);
  if (now < was) return (mood: worship ? CoachMood.care : CoachMood.shrug, lines: null);
  final act = actNow(ref, before, after), glad = gladMoods(ref.read(ambienceProvider));
  return (mood: act?.move ?? (worship ? CoachMood.happy : glad[turn % glad.length]), lines: act?.says ?? (worship ? acceptedLines : recordedLines));
}

/// A page the coach can come out into. When something is recorded it jumps
/// down beside it, does the same along with the user ([actFor]), and goes back where it was: to the room on
/// top ([PageScene]), or to its circle beside the tabs. Left alone for a while
/// it comes once to invite the user to do it together, and it sits writing on top of the
/// keyboard while they do.
class CoachStage extends ConsumerStatefulWidget {
  /// The section's id.
  final String page;

  /// Whether there's still something to do on this page.
  final bool unfinished;

  /// The circle beside the tabs is its home here, rather than a room.
  final bool circle;

  /// Something else on the page shows the coach already.
  final bool away;
  final Widget child;
  const CoachStage({super.key, required this.page, required this.child, this.unfinished = false, this.circle = false, this.away = false});

  static CoachStageState? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<_Stage>()?.state;

  @override
  ConsumerState<CoachStage> createState() => CoachStageState();
}

class _Stage extends InheritedWidget {
  final CoachStageState state;
  const _Stage({required this.state, required super.child});

  @override
  bool updateShouldNotify(_Stage old) => old.state != state;
}

class CoachStageState extends ConsumerState<CoachStage> with SingleTickerProviderStateMixin {
  static const _size = 124.0, _patience = Duration(seconds: 9);
  static const _act = Duration(milliseconds: 4200); // what's done beside the user, from its beginning to its end

  /// Whether the coach is on the page, so not in its room.
  final out = ValueNotifier(false);

  PageSceneState? _room;
  void enter(PageSceneState room) => _room = room;
  void leave(PageSceneState room) {
    if (_room == room) _room = null;
  }

  late final _jump = AnimationController(vsync: this, duration: const Duration(milliseconds: 620), reverseDuration: const Duration(milliseconds: 560));
  Rect _home = Rect.zero;
  Offset _feet = Offset.zero; // where it stands on the page
  CoachMood _mood = CoachMood.happy;
  Deed? _offer; // what it came to do together, opened by a tap
  String? _says;
  Timer? _back, _invite, _sound;
  int _turn = 0;
  Offset? _tap;
  DateTime _tappedAt = DateTime(0);
  final _invited = <String>{};
  bool _down = false; // the page is scrolled, so the title's empty side is gone

  @override
  void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(_touched);
    _waitToInvite();
  }

  @override
  void didUpdateWidget(CoachStage old) {
    super.didUpdateWidget(old);
    if (old.page == widget.page) return;
    if (out.value) _gone();
    _down = false;
    _waitToInvite();
  }

  @override
  void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_touched);
    _back?.cancel();
    _invite?.cancel();
    _sound?.cancel();
    _jump.dispose();
    out.dispose();
    super.dispose();
  }

  void _touched(PointerEvent e) {
    if (e is! PointerDownEvent) return;
    _tap = e.position;
    _tappedAt = DateTime.now();
    _waitToInvite();
  }

  bool get _free => mounted && (ModalRoute.of(context)?.isCurrent ?? true) && TickerMode.valuesOf(context).enabled && MediaQuery.viewInsetsOf(context).bottom == 0;

  void _waitToInvite() {
    _invite?.cancel();
    if (widget.circle || _invited.contains(widget.page)) return;
    _invite = Timer(_patience, () {
      if (!_free || _down || out.value || !widget.unfinished || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) return;
      final worship = _worship, box = context.findRenderObject() as RenderBox?, room = _room?.coachRect;
      if (box == null || room == null || (worship && ref.read(ambienceProvider).resting)) return;
      _invited.add(widget.page);
      final deed = ref.read(deedProvider(widget.page));
      visit(_besideTitle(box, room), worship ? CoachMood.care : CoachMood.come,
          deed == null ? pageLines[widget.page] ?? anyPageLines : [deedWords[deed]!.call], offer: deed);
    });
  }

  /// The empty side of the page's title, under the [room].
  Offset _besideTitle(RenderBox box, Rect room) =>
      Offset(Directionality.of(context) == TextDirection.rtl ? 66 : box.size.width - 66, box.globalToLocal(room.bottomLeft).dy + 232);

  /// Up in the room, for something that isn't recorded on the day.
  void comfort(CoachMood mood, List<Say> lines) => _room?.act(mood, lines);

  bool get _worship => widget.page == 'prayer' || widget.page == 'quran' || widget.page == 'niyyah';

  /// Something was added to the day, or taken back, on this page.
  void _recorded(DailyEntry? before, DailyEntry after) {
    if (widget.away || !_free) return;
    final answer = answerTo(ref, before, after, worship: _worship, turn: _turn);
    if (answer == null) return;
    final (:mood, :lines) = answer;
    final heard = !_worship && !worshipIn(before!, after);
    if (lines == null) {
      _room?.act(mood);
      return;
    }
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || (MediaQuery.maybeDisableAnimationsOf(context) ?? false)) {
      _room?.act(mood, lines);
      return;
    }
    final size = box.size, tap = _tap != null && DateTime.now().difference(_tappedAt).inSeconds < 3 ? box.globalToLocal(_tap!) : size.center(Offset.zero);
    final room = _room?.coachRect;
    if (room != null && tap.dy < box.globalToLocal(room.bottomLeft).dy) return visit(_besideTitle(box, room), mood, lines, heard: heard); // touched up in the room
    // beside what was touched, on the side with more room
    visit(tap + Offset(tap.dx < size.width / 2 ? 70 : -70, 44), mood, lines, heard: heard);
  }

  Rect? get _from {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return null;
    if (!widget.circle) {
      final r = _room?.coachRect;
      return r == null ? null : box.globalToLocal(r.topLeft) & r.size;
    }
    final rtl = Directionality.of(context) == TextDirection.rtl, s = box.size;
    return Rect.fromCenter(center: Offset(rtl ? 50 : s.width - 50, s.height - 46 - MediaQuery.viewPaddingOf(context).bottom), width: 60, height: 60);
  }

  /// Comes to stand at [feet] on the page, does [mood] and says one of [lines].
  /// [offer]: a tap on it, or on what it says, begins that. [heard]: with the
  /// light sound of what it does; never when it comes by itself, or for worship.
  void visit(Offset feet, CoachMood mood, List<Say> lines, {Deed? offer, bool heard = false}) {
    final from = _from, box = context.findRenderObject() as RenderBox?;
    if (from == null || box == null) {
      _room?.act(mood, lines);
      return;
    }
    final size = box.size;
    final edge = !widget.circle && ref.read(ambienceProvider).sheep ? 100.0 : 58.0; // room for the sheep
    final to = Offset(feet.dx.clamp(edge, size.width - edge), feet.dy.clamp(_size + 20, size.height - (widget.circle ? 104 : 16)));
    setState(() {
      _mood = mood;
      _offer = offer;
      _says = null;
      if (!out.value) _home = from;
      _feet = to;
    });
    _back?.cancel();
    _sound?.cancel();
    _set(true);
    _jump.forward(from: 0).then((_) {
      if (!mounted || !out.value) return;
      if (heard) {
        PaperSounds.play(PaperSound.land);
        final does = soundOf(mood);
        if (does != null) _sound = Timer(_act * does.at, () => PaperSounds.play(does.sound));
      }
      setState(() => _says = PageSceneState.line(ref, lines, _turn++));
      _back = Timer(offer == null ? _act * 0.9 : const Duration(seconds: 6), goBack);
    });
  }

  void _begin(Deed deed) {
    dismiss();
    TogetherScreen.open(context, ref, deed);
  }

  void goBack() {
    if (!mounted || !out.value) return;
    _back?.cancel();
    _sound?.cancel();
    setState(() => _says = _offer = null);
    _home = _from ?? _home;
    _jump.reverse().then((_) {
      if (mounted && _jump.isDismissed) _gone();
    });
  }

  /// Off the page at once: it's needed elsewhere.
  void dismiss() {
    _jump.stop();
    if (out.value) setState(_gone);
  }

  void _gone() {
    _back?.cancel();
    _sound?.cancel();
    _jump.value = 0;
    _says = _offer = null;
    _set(false);
  }

  void _set(bool v) {
    out.value = v;
    if (widget.circle) ref.read(coachOutProvider.notifier).state = v;
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(dailyEntryProvider, _recorded);
    final typing = !widget.circle && MediaQuery.viewInsetsOf(context).bottom > 0;
    final figure = coachFigure(ref), look = ref.watch(coachLookProvider);
    return _Stage(
      state: this,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n.metrics.axis == Axis.vertical) _down = n.metrics.pixels > 8;
          if (n is ScrollStartNotification && n.dragDetails != null && _jump.isCompleted) goBack();
          return false;
        },
        child: Stack(children: [
          Positioned.fill(child: widget.child),
          Positioned.fill(
            child: ListenableBuilder(
              listenable: Listenable.merge([out, _jump]),
              builder: (context, _) => IgnorePointer(
                ignoring: _offer == null,
                child: ExcludeSemantics(
                  excluding: _offer == null,
                  child: !out.value
                      ? const SizedBox.shrink()
                      : _onPage(context, CoachWhole(style: figure, look: look, mood: _jump.isCompleted ? _mood : CoachMood.jump, size: _size, sits: false, period: _jump.isCompleted ? _act : null)),
                ),
              ),
            ),
          ),
          PositionedDirectional(
            end: 4,
            bottom: 0,
            child: IgnorePointer(
              child: ExcludeSemantics(
                child: AnimatedSwitcher(
                  duration: AppMotion.medium,
                  transitionBuilder: (child, a) => SlideTransition(position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(a), child: child),
                  child: typing ? CoachWhole(key: const ValueKey('typing'), style: figure, look: look, mood: CoachMood.write, size: 92, sits: true) : const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _onPage(BuildContext context, Widget coach) {
    final v = Curves.easeInOut.transform(_jump.value), landed = _jump.isCompleted;
    final size = lerpDouble(_home.width, _size, v);
    final home = Offset(_home.center.dx, _home.top + _home.height * 0.95);
    final at = Offset.lerp(home, _feet, v)! - Offset(0, math.sin(v * math.pi) * 70);
    // squashes a little as it lands
    final press = _jump.value > 0.9 && !landed ? 1 - 0.1 * math.sin((_jump.value - 0.9) * 10 * math.pi) : 1.0;
    final around = ref.watch(ambienceProvider);
    final box = MediaQuery.sizeOf(context), left = _feet.dx < box.width / 2, says = _says, offer = _offer;
    return Stack(clipBehavior: Clip.none, children: [
      if (v > 0.5)
        Positioned(
          left: _feet.dx - 30,
          top: _feet.dy - 7,
          child: Opacity(
            opacity: (v - 0.5) * 2,
            child: Container(width: 60, height: 12, decoration: const BoxDecoration(borderRadius: BorderRadius.all(Radius.elliptical(30, 6)), color: Color(0x2E2A2016))),
          ),
        ),
      Positioned(
        left: at.dx - size / 2,
        top: at.dy - size * 0.95,
        child: GestureDetector(
          onTap: offer == null ? null : () => _begin(offer),
          child: Transform.scale(scaleY: press, alignment: Alignment.bottomCenter, child: SizedBox.square(dimension: size, child: FittedBox(child: coach))),
        ),
      ),
      // the sheep comes along, on the coach's outer side
      if (!widget.circle && around.sheep)
        Positioned(
          left: at.dx + (left ? -46 : 46) * v - SheepPet.box.width * 0.45,
          top: at.dy - SheepPet.box.height * 0.88 + 5,
          child: SheepPet(around: around, hops: !landed, flipped: left, scale: 0.88),
        ),
      if (says != null)
        Positioned(
          left: left ? _feet.dx + 30 : 10,
          right: left ? 10 : box.width - _feet.dx + 30,
          top: _feet.dy - _size * 0.92,
          height: 62,
          child: SkySpeech(text: says, coachOnLeft: left, lines: 2, onTap: () => offer == null ? null : _begin(offer)),
        ),
    ]);
  }
}

double lerpDouble(double a, double b, double t) => a + (b - a) * t;
