import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/page_lines.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/companion.dart' show Say;
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/prayer_schedule.dart';
import '../../logic/season_life.dart';
import '../../logic/together.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/garden_provider.dart';
import '../../data/together_lines.dart';
import '../../screens/together_screen.dart';
import '../../theme/app_tokens.dart';
import '../ai/ai_widgets.dart' show coachColor;
import '../garden/window_route.dart';
import '../illustrations/base.dart';
import '../illustrations/coach.dart';
import '../illustrations/coach_pose.dart' show coachLoop;
import '../illustrations/figures.dart';
import '../illustrations/flipbook.dart';
import '../illustrations/room.dart';
import '../illustrations/sheep_pet.dart';
import '../room/heritage_room.dart';
import '../ui/paper_button.dart';
import 'coach_stage.dart';
import 'sky_strip.dart' show SkySpeech, coachFigure;

/// What the coach does on a section's page.
CoachMood moodForPage(String id, {bool resting = false, bool fasting = false}) => switch (id) {
      'prayer' => resting ? CoachMood.tea : CoachMood.dua,
      'quran' || 'hifz' => resting ? CoachMood.care : CoachMood.read,
      'tasks' || 'reflection' => CoachMood.write,
      'household' => CoachMood.sweep,
      'parents' => CoachMood.call,
      'knowledge' => CoachMood.read,
      'fitness' || 'activities' => resting ? CoachMood.stretch : CoachMood.run,
      'water' => fasting ? CoachMood.point : CoachMood.water,
      'money' => CoachMood.money,
      'habits' => CoachMood.brush,
      'us' || 'care' => CoachMood.flower,
      'mood' || 'voice' => CoachMood.listen,
      'ease' => CoachMood.tea,
      'niyyah' || 'selfCare' => CoachMood.care,
      'family' => CoachMood.hug,
      'treasure' => CoachMood.gift,
      'learnPlay' || 'stats' => CoachMood.think,
      'settings' => CoachMood.key,
      _ => CoachMood.calm,
    };

/// Where a page is in the coach's room: what is looked at, and where the coach
/// settles there.
class RoomPlace {
  final Offset look;
  final double x, y, up;
  final bool stands;
  const RoomPlace(this.look, this.x, this.y, {this.up = 0, this.stands = false});

  Offset get spot => roomAt(x, y, up);

  static const _rug = RoomPlace(Offset(128, 184), 2.6, 7.2);
  static const _books = RoomPlace(Offset(150, 162), 2.45, 4.45);
  static const _desk = RoomPlace(Offset(200, 150), 3.0, 2.9, stands: true);
  static const _counter = RoomPlace(Offset(232, 178), 6.0, 2.9, stands: true);
  static const _mat = RoomPlace(Offset(180, 232), 7.5, 7.5, stands: true);
  static const _sofa = RoomPlace(Offset(290, 174), 8.7, 1.5, up: 0.9);
  static const _middle = RoomPlace(Offset(183, 188), 5.1, 4.9, stands: true);

  static RoomPlace of(String page) => switch (page) {
        'prayer' || 'niyyah' => _rug,
        'quran' || 'hifz' || 'knowledge' => _books,
        'tasks' || 'money' || 'stats' || 'reflection' || 'learnPlay' => _desk,
        'water' || 'household' => _counter,
        'fitness' || 'activities' => _mat,
        'mood' || 'parents' || 'voice' || 'ease' || 'coach' => _sofa,
        _ => _middle,
      };
}

/// The top of every page but Today's: the part of the coach's room the page is
/// about, at this hour and in this season. Going to another page, the eye moves
/// across the same room and the coach walks along. It answers a tap, goes where
/// the floor is tapped, and leaves the room for the page when something is
/// recorded there ([CoachStage]).
class PageScene extends ConsumerStatefulWidget {
  /// How tall it is on a screen of [screen] high.
  static double heightOn(double screen) => (screen * 0.27).clamp(150.0, 232.0);

  /// The section's id, or 'stats', 'settings' or 'coach'.
  final String page;
  final CoachMood? mood;

  /// Laid over the wall, at the start of the line.
  final Widget? corner;

  /// Lower, to leave room for what is being read.
  final bool small;

  /// Taller, and the coach stays at what it's doing.
  final bool together;
  const PageScene({super.key, required this.page, this.mood, this.corner, this.small = false, this.together = false});

  @override
  ConsumerState<PageScene> createState() => PageSceneState();
}

class PageSceneState extends ConsumerState<PageScene> with TickerProviderStateMixin, FlipbookState {
  static const _coach = 112.0, _feet = 0.95; // its size in the room, and where its feet are in it
  static const _purr = 30; // pages

  String? _says;
  CoachMood? _now; // for a moment, instead of what the page is about
  Timer? _hush;
  int _turn = 0, _taps = 0;
  int? _petted;

  late RoomPlace _place = RoomPlace.of(widget.page);
  late Offset _lookFrom = _place.look, _from = _place.spot, _to = _place.spot;
  bool _wandered = false; // sent somewhere on the floor by a tap
  late final _pan = AnimationController(vsync: this, duration: const Duration(milliseconds: 800), value: 1);
  late final _walk = AnimationController(vsync: this, value: 1)
    ..addStatusListener((s) {
      if (s.isCompleted || s.isForwardOrCompleted) setState(() {});
    });
  CoachStageState? _stage;

  Offset get _look => widget.together ? Offset(_place.spot.dx, _place.look.dy) : Offset.lerp(_lookFrom, _place.look, Curves.easeInOutCubic.transform(_pan.value))!;
  Offset get _at => Offset.lerp(_from, _to, Curves.easeInOut.transform(_walk.value))!;
  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stage = CoachStage.maybeOf(context);
    if (stage == _stage) return;
    _stage?.leave(this);
    _stage = stage?..enter(this);
  }

  @override
  void didUpdateWidget(PageScene old) {
    super.didUpdateWidget(old);
    if (old.page == widget.page) return;
    _hush?.cancel();
    _says = _now = null;
    _wandered = false;
    final next = RoomPlace.of(widget.page);
    _lookFrom = _look;
    _place = next;
    _still ? _pan.value = 1 : _pan.forward(from: 0);
    _goTo(next.spot);
  }

  void _goTo(Offset spot) {
    if (spot == _to) return;
    _from = _at;
    _to = spot;
    if (_still) {
      _walk.value = 1;
      return;
    }
    _walk.duration = Duration(milliseconds: (450 + (_to - _from).distance * 8).round());
    _walk.forward(from: 0);
  }

  @override
  void dispose() {
    _stage?.leave(this);
    _hush?.cancel();
    _pan.dispose();
    _walk.dispose();
    super.dispose();
  }

  // ------------------------------------------------ what the coach does

  /// For a moment the coach does [mood], and says one of [lines].
  void act(CoachMood mood, [List<Say>? lines]) {
    setState(() {
      _says = lines == null ? null : line(ref, lines, _turn++);
      _now = mood;
    });
    _hush?.cancel();
    _hush = Timer(coachLoop * 0.55, () {
      if (mounted) setState(() => _says = _now = null);
    });
  }

  static String line(WidgetRef ref, List<Say> lines, int turn) =>
      lines[turn % lines.length].named(ref.read(companionPrefsProvider).name).of(ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider));

  final _floor = GlobalKey();

  void _tapped(Offset at) {
    // a room of the atlases has its own cat and its own window: what the
    // journal's room draws at those places isn't in the picture
    final picture = ref.read(ambienceProvider).picture != null;
    if (!picture && Rect.fromCenter(center: roomCat + const Offset(0, -5), width: 46, height: 32).contains(at)) {
      HapticFeedback.lightImpact();
      setState(() => _petted = page.value);
      return;
    }
    if (widget.together) return;
    if (Rect.fromLTWH(_at.dx - 26, _at.dy - 100, 52, 100).contains(at)) {
      if (_walk.isAnimating || (_stage?.out.value ?? false)) return;
      HapticFeedback.lightImpact();
      final around = ref.read(ambienceProvider), about = pageLines[widget.page] ?? anyPageLines, season = seasonSays(around);
      if (_now == CoachMood.highFive) return act(CoachMood.jump, highFiveLines); // you met its hand
      final n = _taps++;
      // about the page and about the season in turn
      final lines = season.isNotEmpty && n.isOdd ? [season[n ~/ 2 % season.length]] : [about[(season.isEmpty ? n : n ~/ 2) % about.length]];
      final busy = seasonMoodOn(widget.page, around) ?? seasonMood(around);
      if (season.isNotEmpty && n.isOdd && busy != null) return act(busy, lines);
      if (around.resting) return act(const [CoachMood.flower, CoachMood.cat, CoachMood.hug][n % 3], lines);
      const answers = [CoachMood.wave, CoachMood.highFive, CoachMood.happy, CoachMood.come, CoachMood.cat];
      final mood = answers[(season.isEmpty ? n : n ~/ 2) % answers.length];
      act(mood, mood == CoachMood.highFive ? highFiveAsks : lines);
      return;
    }
    if (!picture && roomWindow.contains(at) && ref.read(gardenGlimpseProvider) != null) {
      HapticFeedback.selectionClick();
      openGardenThrough(_floor.currentContext!, roomGlass);
      return;
    }
    // the open floor
    final a = (at.dx - 180) / 17, b = (at.dy - 150) / 8.7, x = (a + b) / 2, y = (b - a) / 2;
    if (x < 1.8 || y < 2.4 || x > 9 || y > 9) return;
    HapticFeedback.selectionClick();
    _hush?.cancel();
    setState(() {
      _says = _now = null;
      _wandered = true;
    });
    _goTo(roomAt(x, y));
    _hush = Timer(const Duration(seconds: 6), () {
      if (!mounted) return;
      setState(() => _wandered = false);
      _goTo(_place.spot);
    });
  }

  // ------------------------------------------------------------ the room

  double _zoom(Size box) => math.max(box.height / 152, box.width / 330);

  /// The room's own corner of the picture, for a box of this size.
  Offset _origin(Size box, double zoom) {
    final w = box.width / zoom, h = box.height / zoom, c = _look;
    final x = w > 344 ? 180.0 : c.dx.clamp(w / 2 + 4, 356 - w / 2);
    // looked at lower when there's less of it to see, so the coach stays whole
    return Offset(x - w / 2, c.dy + 76 - h);
  }

  /// The sheep keeps to the coach's side: the right, or the left where the
  /// page's corner of the room ends.
  bool _sheepLeft(Size box, double zoom) => _place.spot.dx + 88 > _origin(box, zoom).dx + box.width / zoom;
  Offset _sheepAt(Size box, double zoom) => _at + Offset(_sheepLeft(box, zoom) ? -52 : 50, 7);

  /// Where the coach is on the screen, and how big.
  Rect? get coachRect {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null || !box.attached || !box.hasSize || box.size.height < 60) return null;
    final zoom = _zoom(box.size), at = (_at - _origin(box.size, zoom)) * zoom, size = _coach * zoom;
    return box.localToGlobal(Offset(at.dx - size / 2, at.dy - size * _feet)) & Size.square(size);
  }

  @override
  Widget build(BuildContext context) {
    // a small phone with the keyboard open needs the room for writing
    if (MediaQuery.viewInsetsOf(context).bottom > 0) return const SizedBox(width: double.infinity);
    final around = ref.watch(ambienceProvider), light = around.light, still = _still;
    final data = ref.watch(dailyEntryProvider), now = currentTime(ref);
    final prayers = data.prayerStatus;
    final fards = [for (final k in fardPrayers) prayers[k]?.fard == true];
    final walking = _walk.isAnimating;
    final mood = walking ? CoachMood.walk : _now ?? (_wandered ? CoachMood.calm : widget.mood ?? seasonMoodOn(widget.page, around) ?? moodForPage(widget.page, resting: around.resting, fasting: around.fasting));
    final deed = widget.together ? null : ref.watch(deedProvider(widget.page));
    final stands = _wandered || _now == CoachMood.jump || _place.stands;
    final figure = coachFigure(ref), look = ref.watch(coachLookProvider);
    final screen = MediaQuery.sizeOf(context).height, high = widget.together ? screen * 0.52 : PageScene.heightOn(screen);
    return AnimatedContainer(
      duration: _still ? Duration.zero : AppMotion.medium,
      curve: AppMotion.emphasized,
      height: widget.small ? high * 0.62 : high,
      child: LayoutBuilder(builder: (context, box) {
        final size = box.biggest, zoom = _zoom(size);
        return Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light.skyTop, light.skyLow])),
            ),
          ),
          Positioned.fill(
            child: ExcludeSemantics(
              child: ClipRect(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pan, _walk]),
                  builder: (context, room) {
                    final from = _origin(size, zoom);
                    return OverflowBox(
                      alignment: Alignment.topLeft,
                      minWidth: 0,
                      minHeight: 0,
                      maxWidth: roomSize.width,
                      maxHeight: roomSize.height,
                      child: Transform(
                        transform: Matrix4.diagonal3Values(zoom, zoom, 1)..setTranslationRaw(-from.dx * zoom, -from.dy * zoom, 0),
                        child: SizedBox.fromSize(size: roomSize, child: room),
                      ),
                    );
                  },
                  child: GestureDetector(
                    key: _floor,
                    behavior: HitTestBehavior.opaque,
                    onTapUp: (d) => _tapped(d.localPosition),
                    child: Stack(clipBehavior: Clip.none, children: [
                      // the room of one of the heritage atlases, when it was picked,
                      // stands in for the drawn one; its own lamps and cat are painted in
                      if (around.picture case final room?)
                        Positioned.fill(child: HeritageRoomView(room: room, around: around, scale: _zoom(Size(size.width, high)) * MediaQuery.devicePixelRatioOf(context)))
                      else ...[
                        Positioned.fill(
                          child: RoomStill(
                            scale: math.min(5, _zoom(Size(size.width, high)) * MediaQuery.devicePixelRatioOf(context)),
                            painter: RoomPainter(
                              around: around,
                              hour: now.hour,
                              minute: now.minute,
                              water: data.waterIntake,
                              work: data.mainTaskCompleted ? 1 : (data.mainTask.trim().isEmpty ? 0 : 0.4),
                              reading: data.quranRead ? 1 : 0,
                              garden: ref.watch(gardenGlimpseProvider),
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: RepaintBoundary(
                            child: FlipPaint(
                              page: page,
                              painter: () {
                                final p = _petted == null ? null : (page.value - _petted!) / _purr;
                                return RoomLifePainter(sheep: false, petted: p == null || p > 1 ? null : p, around: around, lanterns: fards, frame: still ? 12 : page.value);
                              },
                            ),
                          ),
                        ),
                      ],
                      ValueListenableBuilder(
                        valueListenable: _stage?.out ?? _here,
                        builder: (context, out, coach) => out ? const SizedBox.shrink() : coach!,
                        child: AnimatedBuilder(
                          animation: _walk,
                          builder: (context, child) => Positioned(left: _at.dx - _coach / 2, top: _at.dy - _coach * _feet, child: child!),
                          child: IgnorePointer(child: CoachWhole(style: figure, look: look, mood: mood, size: _coach, sits: walking || mood == CoachMood.pray ? null : !stands, room: true)),
                        ),
                      ),
                      if (around.sheep)
                        ValueListenableBuilder(
                          valueListenable: _stage?.out ?? _here,
                          builder: (context, out, sheep) => out ? const SizedBox.shrink() : sheep!,
                          child: AnimatedBuilder(
                            animation: Listenable.merge([_walk, _pan]),
                            builder: (context, child) {
                              final at = _sheepAt(size, zoom);
                              return Positioned(left: at.dx - SheepPet.box.width * 0.45, top: at.dy - SheepPet.box.height * 0.88, child: child!);
                            },
                            child: SheepPet(around: around, hops: walking, flipped: _sheepLeft(size, zoom), scale: 0.88),
                          ),
                        ),
                    ]),
                  ),
                ),
              ),
            ),
          ),
          if (widget.corner != null) PositionedDirectional(start: 12, top: 10, child: widget.corner!),
          if (deed != null)
            PositionedDirectional(
              end: 12,
              top: 10,
              child: PaperButton(
                label: deedWords[deed]!.ask.of(ref.watch(localeProvider).languageCode, her: ref.watch(speaksToHerProvider)),
                color: const Color(0xFF3F6350),
                filled: true,
                onTap: () {
                  _stage?.dismiss();
                  TogetherScreen.open(context, ref, deed);
                },
              ),
            ),
          _speech(size, zoom),
        ]);
      }),
    );
  }

  static final _here = ValueNotifier(false);

  Widget _speech(Size size, double zoom) {
    final at = (_to - _origin(size, zoom)) * zoom, left = at.dx < size.width / 2, says = _says;
    return Positioned(
      left: left ? at.dx + 34 : 10,
      right: left ? 10 : size.width - at.dx + 34,
      top: (at.dy - _coach * zoom * 0.86).clamp(44.0, math.max(44.0, size.height - 70)),
      height: 62,
      child: AnimatedSwitcher(
        duration: AppMotion.medium,
        child: says == null ? const SizedBox.shrink() : SkySpeech(key: ValueKey(says), text: says, coachOnLeft: left, lines: 2, onTap: () => setState(() => _says = null)),
      ),
    );
  }
}

/// The whole coach, down to the shoes, with nothing behind it.
class CoachWhole extends StatelessWidget {
  final FigureStyle style;
  final CoachLook look;
  final CoachMood mood;
  final double size;
  final bool? sits;
  final Duration? period; // to do it quicker than usual
  final bool room; // it stands in the room, whose floor is seen from a corner
  const CoachWhole({super.key, required this.style, required this.look, required this.mood, required this.size, this.sits, this.period, this.room = false});

  @override
  Widget build(BuildContext context) => Illustration(
        key: ValueKey((mood, sits)),
        painter: coachPainter(style, mood: mood, sky: const Color(0x00000000), look: look, full: true, sits: sits, slope: room ? 0.5 : 0),
        color: coachColor,
        size: size,
        period: period ?? mood.loop,
        smooth: true,
        still: coachStill,
      );
}

/// The room's walls and furniture, drawn once into a picture and shown from it:
/// there's far too much pen work in them to draw again on every frame.
class RoomStill extends StatefulWidget {
  final CustomPainter painter;
  final Size size;
  final double scale; // pixels to a point
  const RoomStill({super.key, required this.painter, required this.scale, this.size = roomSize});

  @override
  State<RoomStill> createState() => _RoomStillState();
}

class _RoomStillState extends State<RoomStill> {
  late ui.Image _image = _draw();

  ui.Image _draw() {
    final recorder = ui.PictureRecorder(), size = widget.size * widget.scale, canvas = Canvas(recorder);
    if (widget.painter is! RoomPainter) canvas.scale(widget.scale); // the room fits itself to the size it's given
    widget.painter.paint(canvas, widget.painter is RoomPainter ? size : widget.size);
    final picture = recorder.endRecording();
    final image = picture.toImageSync(size.width.ceil(), size.height.ceil());
    picture.dispose();
    return image;
  }

  @override
  void didUpdateWidget(RoomStill old) {
    super.didUpdateWidget(old);
    if (old.scale == widget.scale && old.size == widget.size && !widget.painter.shouldRepaint(old.painter)) return;
    _image.dispose();
    _image = _draw();
  }

  @override
  void dispose() {
    _image.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RawImage(image: _image, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
}
