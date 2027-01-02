import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../providers/companion_provider.dart' show speaksToHerProvider;
import '../../providers/majlis_provider.dart';
import '../../theme/app_palette.dart';
import '../../providers/door_provider.dart';
import '../family/door_parts.dart' show DoorWords;
import '../illustrations/room.dart';
import '../sky/page_scene.dart' show RoomStill;
import '../ui/motion.dart';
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

/// The whole house, open in front: each room as it is now, and the mosque
/// behind it. The eye steps back to see it, and goes into what is touched.
class WholeHouse extends ConsumerStatefulWidget {
  final Size size;
  final double edge, top; // where the notebook starts, and the screen's own bar ends
  final Ambience around;
  final bool still, library;
  final Offset eye;
  final Map<HousePlace, (Offset look, double zoom)> views;
  final Map<HousePlace, List<Widget>> inside;
  final ValueChanged<HousePlace> onEnter;
  const WholeHouse({super.key, required this.size, required this.edge, required this.top, required this.around, required this.still, required this.eye, required this.views, required this.inside, required this.onEnter, this.library = true});

  @override
  ConsumerState<WholeHouse> createState() => WholeHouseState();
}

class WholeHouseState extends ConsumerState<WholeHouse> with SingleTickerProviderStateMixin {
  // 1 inside the place, 0 far enough to see all of it
  late final _near = AnimationController(vsync: this, duration: const Duration(milliseconds: 900), value: widget.still ? 0 : 1);
  HousePlace _to = HousePlace.room;
  bool _going = false;

  @override
  void initState() {
    super.initState();
    if (!widget.still) _near.reverse();
  }

  @override
  void dispose() {
    _near.dispose();
    super.dispose();
  }

  void enter(HousePlace to) {
    if (_going) return;
    HapticFeedback.selectionClick();
    setState(() {
      _going = true;
      _to = to;
    });
    if (widget.still) return widget.onEnter(to);
    _near.duration = const Duration(milliseconds: 620);
    _near.forward().then((_) => mounted ? widget.onEnter(to) : null);
  }

  /// How large a room's step is here, and where your own room starts.
  double get _scale => [widget.size.width / 680, (widget.edge - widget.top - 30) / 800, 1.25].reduce((a, b) => a < b ? a : b);
  Offset get _at {
    final s = _scale, low = (widget.edge - widget.top - 790 * s).clamp(0.0, double.infinity);
    return Offset(widget.size.width / 2 - 180 * s, widget.edge - (128 * s / 0.573) - 324 * s - low * 0.18);
  }

  static Offset _from(HousePlace p) => switch (p) { HousePlace.library => WholeHousePainter.library, HousePlace.majlis => WholeHousePainter.majlis, HousePlace.mosque => const Offset(0, -330), HousePlace.hara => const Offset(0, 420), _ => Offset.zero };

  void _tapped(Offset p) {
    final q = (p - _at) / _scale;
    for (final to in const [HousePlace.room, HousePlace.library, HousePlace.majlis]) {
      if (to == HousePlace.library && !widget.library) continue;
      if (const RoomShape().getClip(roomSize).contains(q - _from(to))) return enter(to);
    }
    if (const Rect.fromLTRB(70, -400, 300, -120).contains(q)) return enter(HousePlace.mosque);
    // down the path from the door
    if (ref.read(haraProvider).shown && const Rect.fromLTRB(60, 400, 290, 900).contains(q)) return enter(HousePlace.hara);
  }

  @override
  Widget build(BuildContext context) {
    final s = _scale, at = _at, night = widget.around.light.stars, look = widget.around.look, size = widget.size, dots = MediaQuery.devicePixelRatioOf(context);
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
    Widget room(HousePlace p) => Positioned(
          left: at.dx + _from(p).dx * s,
          top: at.dy + _from(p).dy * s,
          width: roomSize.width * s,
          height: roomSize.height * s,
          child: FittedBox(child: SizedBox.fromSize(size: roomSize, child: ClipPath(clipper: const RoomShape(), child: Stack(clipBehavior: Clip.none, children: widget.inside[p]!)))),
        );
    Widget name(HousePlace p, Offset o, String says, {String? under}) {
      final wide = (size.width * 0.36).clamp(96.0, 190.0);
      return Positioned(
        left: (at.dx + o.dx * s - wide / 2).clamp(4.0, size.width - wide - 4),
        top: at.dy + o.dy * s - 24,
        width: wide,
        child: Semantics(
          button: true,
          label: under == null ? says : '$says. $under',
          excludeSemantics: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => enter(p),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SizedBox(height: 46, child: FittedBox(fit: BoxFit.scaleDown, child: InkName(says))),
              if (under != null)
                DecoratedBox(
                  decoration: BoxDecoration(color: const Color(0xFFFFF6E0), borderRadius: BorderRadius.circular(9), boxShadow: const [BoxShadow(color: Color(0x40352A20), blurRadius: 3, offset: Offset(0, 1.5))]),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(9, 2, 9, 3),
                    child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: Text(under, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelMedium?.copyWith(color: const Color(0xFF9A3B30), fontWeight: FontWeight.w700))),
                  ),
                ),
            ]),
          ),
        ),
      );
    }

    final paint = (dots * 1.2).clamp(1.5, 3.6);
    final all = SizedBox.fromSize(
      size: size,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: RoomStill(size: size, scale: paint, painter: WholeHousePainter(night: night, look: look, at: at, s: s))),
        for (final p in const [HousePlace.library, HousePlace.majlis, HousePlace.room]) room(p),
        Positioned.fill(child: IgnorePointer(child: RoomStill(size: size, scale: paint, painter: WholeHousePainter(night: night, look: look, at: at, s: s, front: true)))),
      ]),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _tapped(d.localPosition),
      child: AnimatedBuilder(
        animation: _near,
        builder: (context, child) {
          final t = Curves.easeInOutCubic.transform(_near.value), view = widget.views[_to];
          // into a room, the eye ends exactly where the room's own view begins
          final focus = at + (_from(_to) + (view?.$1 ?? const Offset(165, 112))) * s, k = 1 + t * ((view == null ? 2.2 : view.$2 * size.width / roomSize.width / s) - 1);
          final here = Offset.lerp(focus, view == null ? Offset(size.width / 2, widget.edge * 0.5) : widget.eye, t)!;
          return ClipRect(
            child: Stack(children: [
              Transform(
                transform: Matrix4.translationValues(here.dx - focus.dx * k, here.dy - focus.dy * k, 0)..scaleByDouble(k, k, 1, 1),
                child: child,
              ),
              if (t < 0.5)
                Opacity(
                  opacity: (1 - t * 2).clamp(0.0, 1.0),
                  child: SizedBox.fromSize(
                    size: size,
                    child: Stack(children: [
                      name(HousePlace.mosque, const Offset(66, -262), l10n.get('roomMosque')),
                      if (widget.library) name(HousePlace.library, const Offset(-72, 232), l10n.get('roomLibrary')),
                      name(HousePlace.majlis, const Offset(432, 232), l10n.get('roomMajlis'), under: waits),
                      name(HousePlace.room, const Offset(180, 366), roomDoorName(l10n, ref).replaceAll('\n', ' ')),
                      if (hara) name(HousePlace.hara, Offset(168, math.max(452, math.min(486, (widget.edge - 34 - at.dy) / s))), l10n.get('hara'), under: outside == null ? null : words.about('knocking', outside.who.avatar, {'name': outside.who.name})),
                    ]),
                  ),
                ),
            ]),
          );
        },
        child: all,
      ),
    );
  }
}

/// The edge of a room seen from outside: its floor, and its two walls.
class RoomShape extends CustomClipper<Path> {
  const RoomShape();
  @override
  Path getClip(Size size) => Path()..addPolygon([roomAt(0, 10, 8), roomAt(0, 0, 8), roomAt(10, 0, 8), roomAt(10, 0), roomAt(10, 10), roomAt(0, 10)], true);
  @override
  bool shouldReclip(RoomShape old) => false;
}
