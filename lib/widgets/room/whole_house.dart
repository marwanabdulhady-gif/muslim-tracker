import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/farm.dart';
import '../../logic/ambience.dart';
import '../../providers/companion_provider.dart' show speaksToHerProvider;
import '../../providers/garden_provider.dart';
import '../../providers/majlis_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../../providers/door_provider.dart';
import '../family/door_parts.dart' show DoorWords;
import '../garden/farm_card.dart';
import '../illustrations/flipbook.dart';
import '../illustrations/room.dart';
import '../sky/page_scene.dart' show RoomStill;
import '../ui/motion.dart';
import 'calm_eye.dart';
import 'country_outside.dart';
import 'ink_name.dart';
import 'room_door.dart' show roomDoorName;

/// A place that can be walked into from outside the house.
enum HousePlace { room, library, majlis, mosque, hara }

/// The small clay house on the room's floor: a touch, and the whole house is
/// seen. Its windows are lit when the family has left something in it.
class SmallHouse extends ConsumerWidget {
  static const size = Size(124, 163);
  static const nameOverRoof = 25.0; // how far the name's box starts above the roof
  final double night;
  final bool first; // never touched yet: its name says what it does
  final VoidCallback onTap;

  /// On a short screen the room sits lower and the cat's basket comes down to
  /// where the house stands: the house is drawn smaller ([fit] below 1) so it
  /// and its name stand under the basket. What can be touched stays as big.
  final double fit;
  const SmallHouse({super.key, required this.first, required this.onTap, this.night = 0, this.fit = 1});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), m = ref.watch(majlisProvider), dots = MediaQuery.devicePixelRatioOf(context);
    final says = l10n.get(first ? 'roomHouseFirst' : 'roomHouse', her: ref.watch(speaksToHerProvider));
    return Semantics(
      button: true,
      label: says,
      excludeSemantics: true,
      child: TapScale(
        onTap: onTap,
        scale: 0.95,
        child: SizedBox.fromSize(
          size: size,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned(
              left: (size.width - SmallHousePainter.size.width * fit) / 2,
              bottom: 0,
              width: SmallHousePainter.size.width * fit,
              height: SmallHousePainter.size.height * fit,
              child: FittedBox(
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(Color.lerp(Colors.white, const Color(0xFFCFC8DC), night)!, BlendMode.modulate),
                  child: RoomStill(size: SmallHousePainter.size, scale: (1.5 * dots).clamp(2.0, 5.0), painter: SmallHousePainter(lit: m.tea != null || m.letter != null || m.fresh || ref.watch(knocksProvider).isNotEmpty)),
                ),
              ),
            ),
            // the name just over the roof, wherever the roof is
            // drawn smaller, it keeps to the house's own width, off what stands beside it
            Positioned(top: size.height - SmallHousePainter.size.height * fit - nameOverRoof, left: fit < 1 ? 18 : -12, right: fit < 1 ? -8 : -12, height: 40, child: FittedBox(fit: BoxFit.scaleDown, alignment: fit < 1 ? Alignment.centerRight : Alignment.center, child: InkName(says))),
          ]),
        ),
      ),
    );
  }
}

/// The house, as it stands by its canal, with the mosque behind it. One touch
/// opens it where it stands: its roofs and near walls go, and each room is in
/// its own place inside, as it is now. Another shuts it. The eye steps back to
/// see it, and goes into what is touched.
class WholeHouse extends ConsumerStatefulWidget {
  final Size size;
  final double edge, top; // where the notebook starts, and the screen's own bar ends
  final Ambience around;
  final bool still, library;
  final Offset eye;
  final Map<HousePlace, (Offset look, double zoom)> views;
  final Map<HousePlace, List<Widget>> inside;
  final ValueChanged<HousePlace> onEnter;
  final HousePlace from; // where the eye steps back from
  final bool open; // seen open from the start
  final bool field; // come out to through the window: the land is what's seen first
  final VoidCallback? onFarm; // the land, touched
  const WholeHouse({super.key, this.field = false, this.onFarm, required this.size, required this.edge, required this.top, required this.around, required this.still, required this.eye, required this.views, required this.inside, required this.onEnter, this.library = true, this.from = HousePlace.room, this.open = false});

  @override
  ConsumerState<WholeHouse> createState() => WholeHouseState();
}

class WholeHouseState extends ConsumerState<WholeHouse> with TickerProviderStateMixin, FlipbookState {
  // 1 inside the place, 0 far enough to see all of it
  late final _near = AnimationController(vsync: this, duration: const Duration(milliseconds: 950), value: widget.still || widget.field ? 0 : 1);
  // the house: 0 shut, 1 open in front
  late final _front = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000), value: (widget.still || widget.field) && !widget.open ? 0 : 1);
  // something new on the land, as it comes
  late final _come = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000), value: 1);
  FarmThing? _new;
  String? _came; // what has just come, in words
  Timer? _quiet;
  late bool _field = widget.field;
  late final _eye = CalmEye(this)
    ..nearest = 2
    ..reach = (zoom) {
      final s = widget.size, out = zoom - 1;
      // down the land as far as it goes, past the edge of the notebook
      final down = (_at.dy + 850 * _scale - widget.edge / 2) * zoom - widget.edge / 2;
      return Rect.fromLTRB(-s.width / 2 * out - _slack, -math.max(down, widget.edge / 2 * out + _slack), s.width / 2 * out + _slack, widget.edge / 2 * out + _slack);
    };
  static const _slack = 20.0; // how far the whole picture itself gives; it is drawn that much past the screen
  late HousePlace _to = widget.from;
  bool _going = false;
  Timer? _shuts;
  CountryArt? _art;
  final Touched _touched = {};

  /// Its life goes on at every beat, and what only stirs at every page.
  @override
  bool get smooth => true;
  final _pages = ValueNotifier(0);
  double get _now => page.value / 3;
  (Offset, DateTime) _tap = (Offset.zero, DateTime(0));

  @override
  void initState() {
    super.initState();
    Flipbook.watch();
    page.addListener(() => _pages.value = page.value ~/ 3);
    if (_field) {
      _eye.rest = _land;
      _eye.reset();
      if (widget.still) return;
      // through the glass, and then back until the land is all in sight
      _eye
        ..zoom = _eye.zoom * 1.5
        ..homing = 3.4
        ..goHome();
      return;
    }
    if (widget.still) return;
    _near.reverse();
    if (!widget.open) _shuts = Timer(const Duration(milliseconds: 620), () => mounted && !_going ? _front.reverse() : null);
  }

  @override
  void didUpdateWidget(WholeHouse old) {
    super.didUpdateWidget(old);
    if (_field && (old.edge != widget.edge || old.size != widget.size)) _eye.keep();
  }

  @override
  void dispose() {
    Flipbook.unwatch();
    _pages.dispose();
    _shuts?.cancel();
    _quiet?.cancel();
    _come.dispose();
    _near.dispose();
    _front.dispose();
    _eye.dispose();
    _art?.dispose();
    super.dispose();
  }

  void enter(HousePlace to) {
    if (_going) return;
    HapticFeedback.selectionClick();
    _shuts?.cancel();
    setState(() {
      _going = true;
      _to = to;
    });
    if (widget.still) return widget.onEnter(to);
    _whole();
    _eye.goHome();
    final shut = widget.views[to] != null && _front.value < 1;
    if (shut) _front.animateTo(1, duration: const Duration(milliseconds: 520));
    _near.duration = Duration(milliseconds: shut ? 900 : 660);
    _near.forward().then((_) => mounted ? widget.onEnter(to) : null);
  }

  /// Opens the house where it stands, or shuts it.
  void turn(bool open) {
    if (_going) return;
    _shuts?.cancel();
    HapticFeedback.selectionClick();
    _whole();
    _eye.goHome(still: widget.still);
    if (widget.still) return setState(() => _front.value = open ? 1 : 0);
    open ? _front.forward() : _front.reverse();
  }

  /// The eye rests on all of it again, and not on the land.
  void _whole() {
    _field = false;
    _eye.rest = null;
  }

  /// Where the eye goes for the place [o] of the picture to be in the middle
  /// of what's free, at [zoom].
  (Offset, double) _over(Offset o, double zoom) {
    final w = Offset(widget.size.width / 2, (widget.top + widget.edge - 84) / 2), middle = Offset(widget.size.width / 2, widget.edge / 2);
    final r = _eye.reach(zoom), at = w - middle * (1 - zoom) - _on(o) * zoom;
    return (Offset(at.dx.clamp(r.left, r.right), at.dy.clamp(r.top, r.bottom)), zoom);
  }

  /// The land down to the first of its trees, and over it as much of the house
  /// as there is room for.
  (Offset, double) _land() => _over(Offset(146, 704 - (widget.edge - 84 - widget.top) / 2 / (_scale * 1.28)), 1.28);

  /// A narrow screen, or large writing: the slip stands over the board.
  bool _narrow(BuildContext context) => widget.size.width - 24 < 300 * MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 1.3);

  Widget _foot(BuildContext context, List<Widget> what) => what.length == 1
      ? Center(child: what.single)
      : _narrow(context)
          ? Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Align(alignment: Alignment.centerLeft, child: what.first),
              const SizedBox(height: 6),
              Align(alignment: Alignment.centerRight, child: what.last),
            ])
          : Row(crossAxisAlignment: CrossAxisAlignment.end, textDirection: TextDirection.ltr, children: [
              Expanded(child: Align(alignment: Alignment.bottomLeft, child: what.first)),
              const SizedBox(width: 10),
              ConstrainedBox(constraints: BoxConstraints(maxWidth: (widget.size.width - 24) * 0.46), child: FittedBox(fit: BoxFit.scaleDown, child: what.last)),
            ]);

  void _goTo((Offset, double) Function() to) {
    _eye
      ..rest = to
      ..homing = 3.2
      ..goHome(still: widget.still);
  }

  /// The step's tree is planted: it comes up in its bed, and what the step
  /// brought is coloured in, with the eye going along to see it.
  void plant() {
    final done = plantStep(ref);
    if (done == null) return;
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.check);
    final l10n = AppLocalizations.of(context), thing = done.thing, i = ref.read(farmProvider)!.trees.length - 1;
    setState(() {
      _new = thing;
      _came = l10n.get(thing == null ? 'farmCame' : 'farmCame_${thing.name}');
    });
    _quiet?.cancel();
    _quiet = Timer(const Duration(milliseconds: 9000), () => mounted ? setState(() => _came = null) : null);
    if (_front.value > 0) _front.reverse();
    final tree = FarmPlaces.tree(i).$1;
    _field = true;
    if (widget.still) return _goTo(_land);
    _come.forward(from: 0);
    _goTo(() => _over(Offset(tree.dx.clamp(100, 300), tree.dy - 130), 1.45));
    final at = switch (thing) { null || FarmThing.radio => null, FarmThing.pots => const Offset(150, 250), final t => FarmPlaces.thing(t) };
    _shuts = Timer(const Duration(milliseconds: 1250), () {
      if (!mounted || _going) return;
      if (at != null) _goTo(() => _over(at, 1.6));
      _shuts = Timer(Duration(milliseconds: at == null ? 1400 : 3200), () => mounted && !_going && _field ? _goTo(_land) : null);
    });
  }

  /// How large the house's picture is on the screen, and where it starts.
  double get _scale {
    final w = widget.size.width;
    return math.max(math.min(w / outSize.width, (widget.edge - widget.top - 20) / 520), (w + 2 * _slack + 24) / 530);
  }

  /// As high as the minaret lets it, so that the land is seen too.
  Offset get _at => Offset(widget.size.width / 2 - 195 * _scale, math.min(widget.top * 0.5 + (widget.edge - widget.top * 0.5) * 0.5 - 226 * _scale, widget.top + 58 - 6 * _scale));

  /// A place of the picture, on the screen before the eye moves.
  Offset _on(Offset o) => _at + o * _scale;

  /// Where a room's own box starts there, and how large a step of it is.
  (Offset, double) _cell(HousePlace p) {
    final (x, y, z) = switch (p) { HousePlace.library => libraryCell, HousePlace.majlis => majlisCell, _ => roomCell };
    final s = _scale * 13.5 * cellStep / 17;
    return (_on(outAt(x, y, z)) - const Offset(180, 150) * s, s);
  }

  /// How the eye sees the whole of it: as it is while it's shut, and from
  /// nearer as it opens, so that the rooms fill the screen. (Where the
  /// picture's own start goes to, and how much nearer.)
  (Offset, double) get _view {
    final e = Curves.easeInOutCubic.transform(_front.value), s = _scale, w = widget.size.width, high = widget.edge - widget.top;
    final full = math.max(1.0, math.min(w / (246 * s), (high - 150) / (236 * s)));
    final z = math.exp(math.log(full) * e), from = _on(const Offset(201, 184)), to = Offset.lerp(from, Offset(w / 2, widget.top + math.max(high * 0.45, 180 * s * z + 28)), e)!; // the mosque's name stays on the screen
    final zoom = z * _eye.zoom, at = to - from * z, middle = Offset(w / 2, widget.edge / 2);
    return (at * _eye.zoom + middle * (1 - _eye.zoom) + _eye.at, zoom);
  }

  /// Where the place [o] of the picture is on the screen now.
  @visibleForTesting
  Offset seen(Offset o) => _view.$1 + _on(o) * _view.$2;

  void _tapped(Offset screen) {
    final (at, k) = _view;
    final (was, last) = _tap;
    final now = DateTime.now();
    _tap = (screen, now);
    final on = (screen - at) / k, q = (on - _at) / _scale;
    if (_front.value > 0.5 ? _room(on) : _house(q)) return;
    if (_by(q)) return;
    // two touches where there's nothing: the eye goes back
    if (!_eye.isHome && now.difference(last).inMilliseconds < 340 && (screen - was).distance < 40) _eye.goHome(still: widget.still);
  }

  bool _room(Offset on) {
    for (final to in const [HousePlace.room, HousePlace.library, HousePlace.majlis]) {
      if (to == HousePlace.library && !widget.library) continue;
      final (at, s) = _cell(to);
      if (!const RoomShape().getClip(roomSize).contains((on - at) / s)) continue;
      enter(to);
      return true;
    }
    return false;
  }

  /// The shut house: a touch on any wall or roof of it opens it.
  bool _house(Offset q) {
    if (Rect.fromCenter(center: CountryOutside.cat - const Offset(0, 6), width: 36, height: 28).contains(q)) return _play('cat');
    if (!(Path()..addPolygon(const [Offset(192, 44), Offset(262, 84), Offset(344, 176), Offset(346, 250), Offset(292, 292), Offset(196, 262), Offset(146, 300), Offset(76, 262), Offset(80, 176), Offset(124, 150), Offset(124, 84)], true)).contains(q)) return false;
    turn(true);
    return true;
  }

  /// Something by the house moves when it's touched; again only once it's done.
  bool _play(String name) {
    HapticFeedback.lightImpact();
    final last = _touched[name];
    if (last == null || _now - last >= CountryOutside.lasts[name]!) setState(() => _touched[name] = _now);
    return true;
  }

  bool _by(Offset q) {
    for (final (name, where) in CountryOutside.things(ref.read(farmProvider), widget.still ? 0 : _now)) {
      if (where.contains(q)) return _play(name);
    }
    if (const Rect.fromLTRB(222, -30, 262, 92).contains(q)) {
      enter(HousePlace.mosque);
      return true;
    }
    // down the lane from the gate
    if (ref.read(haraProvider).shown && const Rect.fromLTRB(254, 470, 366, 860).contains(q)) {
      enter(HousePlace.hara);
      return true;
    }
    if (widget.onFarm case final open? when ref.read(farmProvider) != null && (FarmPlaces.land.contains(q) || const Rect.fromLTRB(366, 470, 460, 860).contains(q))) {
      HapticFeedback.selectionClick();
      open();
      return true;
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final s = _scale, night = widget.around.light.stars, size = widget.size, dots = MediaQuery.devicePixelRatioOf(context);
    final l10n = AppLocalizations.of(context), m = ref.watch(majlisProvider);
    final hara = ref.watch(haraProvider).shown, her = ref.watch(speaksToHerProvider), words = DoorWords(l10n, her);
    final outside = ref.watch(knocksProvider).where((k) => k.circle.kind == 'club').firstOrNull;
    final waits = m.knock != null
        ? words.about('knocking', m.knock!.who.avatar, {'name': m.knock!.who.name})
        : m.tea != null
        ? l10n.fmt('majTea', {'name': m.teaFrom})
        : m.letter != null
            ? l10n.fmt('majLetter', {'name': m.letterFrom})
            : m.fresh
                ? l10n.get('majFresh')
                : null;
    final farm = ref.watch(farmProvider), rtl = Directionality.of(context) == TextDirection.rtl;
    final sharp = (dots * s * 1.5).clamp(1.5, 5.0);
    if (_art?.scale != sharp) {
      _art?.dispose();
      _art = CountryArt(sharp);
    }
    Widget room(HousePlace p) {
      final (at, s) = _cell(p);
      return Positioned(
        left: at.dx,
        top: at.dy,
        width: roomSize.width * s,
        height: roomSize.height * s,
        child: FittedBox(child: SizedBox.fromSize(size: roomSize, child: ClipPath(clipper: const RoomShape(), child: Stack(clipBehavior: Clip.none, children: widget.inside[p]!)))),
      );
    }

    Widget slip(String says) => DecoratedBox(
          decoration: BoxDecoration(color: const Color(0xFFFFF6E0), borderRadius: BorderRadius.circular(9), boxShadow: const [BoxShadow(color: Color(0x40352A20), blurRadius: 3, offset: Offset(0, 1.5))]),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(9, 2, 9, 3),
            child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: Text(says, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: const Color(0xFF9A3B30), fontWeight: FontWeight.w700))),
          ),
        );
    // the name of a place at [o] of the picture, and what waits there
    Widget name(HousePlace p, Offset o, String? says, {String? under}) {
      final (at, k) = _view;
      final here = at + _on(o) * k, wide = (size.width * 0.36).clamp(96.0, 190.0);
      return Positioned(
        left: (here.dx - wide / 2).clamp(4.0, size.width - wide - 4),
        top: here.dy - 24,
        width: wide,
        child: Semantics(
          button: true,
          label: [if (says != null) says, if (under != null) under].join('. '),
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => enter(p),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (says != null) SizedBox(height: 46, child: FittedBox(fit: BoxFit.scaleDown, child: InkName(says))),
              if (under != null) slip(under),
            ]),
          ),
        ),
      );
    }

    Widget country(CountryLayer layer) => Positioned(
          left: _at.dx,
          top: _at.dy,
          width: outSize.width * s,
          height: outSize.height * s,
          // each by itself: what swims by doesn't have the walls drawn again
          child: IgnorePointer(
            child: RepaintBoundary(
              child: FlipPaint(
              page: CountryOutside.goes(layer) ? page : CountryOutside.lives(layer) ? _pages : const AlwaysStoppedAnimation(0),
              painter: () => CountryOutside(art: _art!, layer: layer, night: night, page: _now, open: _front.value, calm: widget.still, touched: _touched, farm: farm, rtl: rtl, arrival: _come.value < 1 ? FarmArrival(_come.value, _new) : null),
              ),
            ),
          ),
        );
    final library = room(HousePlace.library), majlis = room(HousePlace.majlis), own = room(HousePlace.room);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _tapped(d.localPosition),
      onScaleStart: (_) => _eye.hold(),
      onScaleUpdate: (d) => _going ? null : _eye.move(d.focalPointDelta, d.scale),
      onScaleEnd: (d) {
        if (_going) return;
        if (_eye.away && _front.value > 0.5) return turn(false);
        _eye.free(d.velocity.pixelsPerSecond, still: widget.still);
      },
      child: AnimatedBuilder(
        animation: Listenable.merge([_near, _front, _eye, _come]),
        builder: (context, _) {
          final t = Curves.easeInOutCubic.transform(_near.value), front = _front.value;
          // from where it's all seen to the place itself: into a room, the eye
          // ends exactly where the room's own view begins
          var (at, k) = _view;
          if (t > 0) {
            final view = widget.views[_to];
            final (cell, step) = _cell(_to);
            final focus = view == null ? _on(_to == HousePlace.hara ? const Offset(306, 540) : const Offset(241, 40)) : cell + view.$1 * step;
            final to = view == null ? k * 2.2 : view.$2 * size.width / roomSize.width / step, here = Offset.lerp(at + focus * k, view == null ? Offset(size.width / 2, widget.edge * 0.5) : widget.eye, t)!;
            k = math.exp(math.log(k) + (math.log(to) - math.log(k)) * t);
            at = here - focus * k;
          }
          // what's far goes less of the way than what's near
          Widget deep(double depth, List<Widget> what) => Positioned.fill(
                child: Transform(
                  transform: Matrix4.translationValues(at.dx * depth, at.dy * depth, 0)..scaleByDouble(1 + (k - 1) * depth, 1 + (k - 1) * depth, 1, 1),
                  child: EyeDrift(depth: depth, child: Stack(clipBehavior: Clip.none, fit: StackFit.expand, children: what)),
                ),
              );
          final named = (1 - t * 2).clamp(0.0, 1.0), opened = named * ((front - 0.7) / 0.3).clamp(0.0, 1.0), closed = named * (1 - front / 0.3).clamp(0.0, 1.0);
          Widget names(double opacity, List<Widget> what) => Opacity(opacity: opacity, child: SizedBox.fromSize(size: size, child: Stack(children: what)));
          return ClipRect(
            child: Stack(fit: StackFit.expand, children: [
              for (final l in const [CountryLayer.sky, CountryLayer.far, CountryLayer.behind]) deep(l.depth, [country(l)]),
              deep(1, [
                country(CountryLayer.yard),
                if (front > 0) ...[library, majlis, country(CountryLayer.upper), own],
                country(CountryLayer.house),
                if (farm != null) country(CountryLayer.farm),
                country(CountryLayer.lane),
              ]),
              deep(CountryLayer.near.depth, [country(CountryLayer.near)]),
              if (named > 0) names(named, [name(HousePlace.mosque, const Offset(184, 4), l10n.get('roomMosque'))]),
              if (opened > 0)
                names(opened, [
                  if (widget.library) name(HousePlace.library, const Offset(94, 169), l10n.get('roomLibrary')),
                  name(HousePlace.majlis, const Offset(312, 169), l10n.get('roomMajlis'), under: waits),
                  name(HousePlace.room, const Offset(192, 62), roomDoorName(l10n, ref).replaceAll('\n', ' ')),
                ]),
              if (closed > 0)
                names(closed, [
                  if (waits != null) name(HousePlace.majlis, const Offset(304, 366), null, under: waits),
                  // come out through the window, the way back in is on the door
                  if (_field) name(HousePlace.room, const Offset(232, 236), roomDoorName(l10n, ref).replaceAll('\n', ' ')),
                  if (hara) name(HousePlace.hara, Offset(306, math.min(470, (widget.edge - 112 - _at.dy) / s)), l10n.get('hara'), under: outside == null ? null : words.about('knocking', outside.who.avatar, {'name': outside.who.name})),
                ]),
              // the one thing that opens it, and shuts it; and while it's shut,
              // what comes next on the land
              if (named > 0)
                Positioned(
                  left: 12,
                  right: 12,
                  bottom: size.height - widget.edge + 30,
                  child: Opacity(
                    opacity: named,
                    child: _foot(context, [
                      if (farm != null && front <= 0.5)
                        Directionality(textDirection: rtl ? TextDirection.rtl : TextDirection.ltr, child: FarmCard(farm: farm, came: _came, onPlant: plant, onOpen: widget.onFarm, onRoom: _came != null && _new == FarmThing.radio ? () => enter(HousePlace.room) : null)),
                      HouseLatch(open: front > 0.5, says: l10n.get(front > 0.5 ? 'houseShut' : 'houseOpen', her: her), onTap: () => turn(front <= 0.5)),
                    ]),
                  ),
                ),
            ]),
          );
        },
      ),
    );
  }
}

/// «افتح البيت», painted on a board in the colour of the house's door.
class HouseLatch extends StatelessWidget {
  final bool open;
  final String says;
  final VoidCallback onTap;
  const HouseLatch({super.key, required this.open, required this.says, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: says,
        excludeSemantics: true,
        child: TapScale(
          onTap: onTap,
          child: CustomPaint(
            painter: const HouseBoard(),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 132),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 9),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.3,
                  child: Text(says, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: const Color(0xFFFFFBEF), fontSize: 18, fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The edge of a room seen from outside: its floor, and its two walls.
class RoomShape extends CustomClipper<Path> {
  const RoomShape();
  @override
  Path getClip(Size size) => Path()..addPolygon([roomAt(0, 10, 8), roomAt(0, 0, 8), roomAt(10, 0, 8), roomAt(10, 0), roomAt(10, 10), roomAt(0, 10)], true);
  @override
  bool shouldReclip(RoomShape old) => false;
}
