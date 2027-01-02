import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../illustrations/figures.dart';
import '../illustrations/room.dart';
import '../sky/page_scene.dart' show CoachWhole, RoomStill;
import '../sky/sky_strip.dart' show coachFigure;
import 'flags.dart';

/// Someone sitting in the halaqa, drawn like the room's own coach: no face,
/// their own clothes, reading.
class HalaqaPerson {
  final FigureStyle style;
  final CoachLook look;
  final bool you, lit; // lit: reading a part right now
  final Widget? label; // name and part, on a paper label under them
  final String? country; // the flag they chose to show, if any
  final double? walking; // 0 to 1 while still walking in to their place
  const HalaqaPerson({required this.style, required this.look, this.you = false, this.lit = false, this.label, this.country, this.walking});
}

/// Who an avatar stands for, as far as it says: a woman, a child or an older
/// man; anyone else is drawn as a man. [seed] varies the clothes.
(FigureStyle, CoachLook) figureOfAvatar(String avatar, int seed) {
  final person = seed.abs() % CoachLook.home;
  const women = {'🧕', '👩', '👵'};
  const kids = {'👦', '👧', '🧒', '👶'};
  if (kids.contains(avatar)) return (FigureStyle.kid, CoachLook(person: person, age: CoachAge.kid));
  if (women.contains(avatar)) return (FigureStyle.woman, CoachLook(person: person, age: avatar == '👵' ? CoachAge.elder : CoachAge.young));
  return (FigureStyle.man, CoachLook(person: person, age: avatar == '👴' ? CoachAge.elder : CoachAge.grown, beard: avatar == '🧔' || avatar == '👴' ? CoachBeard.full : CoachBeard.light));
}

/// A name on a small paper label by someone's cushion.
class SeatTag extends StatelessWidget {
  final List<(String, bool)> words; // and whether each is the name
  const SeatTag(this.words, {super.key});

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xF2FFFBF2), borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0x554A3A2A))),
        child: Text.rich(TextSpan(children: [for (final (w, name) in words) TextSpan(text: w, style: TextStyle(fontWeight: name ? FontWeight.w700 : FontWeight.w400))]), style: const TextStyle(fontFamily: 'Marhey', fontSize: 11.5, height: 1.2, color: Color(0xFF2A3350))),
      );
}

/// Where the circles under it sit, when that isn't the room: in a mosque, and
/// filling the whole of [size].
class HalaqaSetting extends InheritedWidget {
  final Mosque mosque;
  final Size size;
  final double? middle; // how far down the circle's middle is
  const HalaqaSetting({super.key, required this.mosque, required this.size, this.middle, required super.child});

  static HalaqaSetting? of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<HalaqaSetting>();

  /// The part of the hall in sight.
  Rect get view {
    const wide = 226.0;
    final k = size.width / wide, mid = roomAt(halaqaMid.x, halaqaMid.y);
    return Rect.fromLTWH(mid.dx - wide / 2, mid.dy - (middle ?? size.height * 0.5) / k, wide, size.height / k);
  }

  @override
  bool updateShouldNotify(HalaqaSetting old) => old.mosque != mosque || old.size != size || old.middle != middle;
}

/// The halaqa in the room itself: the room's walls, window and lanterns, a
/// big woven rug on the floor with the mushaf on its stand, and the people
/// sitting round it on cushions. Empty places are quiet cushions. Seats run
/// from the front round both ways; [people] fill them in that order.
class HalaqaRoomScene extends ConsumerWidget {
  final List<HalaqaPerson> people;
  final int places;
  final double width;
  final void Function(int place)? onEmpty;
  final String? emptyLabel; // read out for a free place
  final int hour; // the room's light: afternoon, or the small hours
  final int lights; // those reading elsewhere, as small lights round the rug
  final double breathe; // 0 to 1, for the lights and the flags
  const HalaqaRoomScene({super.key, required this.people, required this.places, required this.width, this.onEmpty, this.emptyLabel, this.hour = 16, this.lights = 0, this.breathe = 0});

  /// The part of the room shown: the floor round the rug, with the window and
  /// lanterns above it.
  static const inRoom = Rect.fromLTWH(70, 132, 220, 176);
  static const figure = 60.0;

  /// The seat each person takes, front first, then both ways round.
  static List<int> order(int n) => [0, for (var k = 1; k < n; k++) k.isOdd ? (k + 1) ~/ 2 : n - k ~/ 2];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final around = ref.watch(ambienceProvider);
    final dots = MediaQuery.devicePixelRatioOf(context);
    final hall = HalaqaSetting.of(context);
    final view = hall?.view ?? inRoom, width = hall?.size.width ?? this.width;
    final k = width / view.width;
    final n = places;
    final night = hour >= 20 || hour < 5;
    final seats = order(n);
    final taken = List.filled(n, false), lit = List.filled(n, false);
    final at = <int, HalaqaPerson>{};
    for (var p = 0; p < people.length && p < n; p++) {
      taken[seats[p]] = true;
      lit[seats[p]] = people[p].lit;
      at[seats[p]] = people[p];
    }
    Offset screen(Offset room) => (room - view.topLeft) * k;
    // back to front, so the near ones sit in front
    final drawOrder = [for (var i = 0; i < n; i++) i]..sort((a, b) => halaqaSeat(a, n).dy.compareTo(halaqaSeat(b, n).dy));
    return SizedBox(
      width: width,
      height: view.height * k,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(hall == null ? 14 : 0),
        child: Stack(clipBehavior: Clip.hardEdge, children: [
          Positioned(
            left: -view.left * k,
            top: -view.top * k,
            width: roomSize.width * k,
            height: roomSize.height * k,
            child: FittedBox(
              child: SizedBox.fromSize(
                size: roomSize,
                child: Stack(clipBehavior: Clip.none, children: [
                  if (hall != null)
                    Positioned.fromRect(rect: view, child: RoomStill(key: ValueKey((hall.mosque, night)), size: view.size, scale: (k * dots).clamp(1.0, 5.0), painter: MosquePainter(mosque: hall.mosque, night: night ? 1 : 0, view: view)))
                  else ...[
                  Positioned.fill(child: RoomStill(scale: (k * dots).clamp(1.0, 5.0), painter: RoomPainter(around: around, hour: hour, minute: 30, reading: 1, halaqa: true))),
                  Positioned.fill(child: CustomPaint(painter: RoomLifePainter(around: around, lanterns: List.filled(5, true), frame: 12, sheep: false))),
                  ],
                  Positioned.fill(child: CustomPaint(painter: HalaqaRugPainter(look: around.look, taken: taken, lit: lit, lights: lights, glow: breathe))),
                  // the small hours: the room goes blue round the circle
                  if (night && hall == null) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _NightPainter(breathe)))),
                  for (final i in drawOrder)
                    if (at[i] case final who?)
                      () {
                        // a child is drawn smaller than the grown-ups round them
                        final size = who.style == FigureStyle.kid ? figure * 0.76 : figure;
                        final seat = halaqaSeat(i, n);
                        final w = who.walking;
                        if (w != null && w < 1) {
                          // still walking in from the room's edge
                          final mid = roomAt(halaqaMid.x, halaqaMid.y);
                          final out = seat - mid;
                          final from = seat + out / out.distance * 70;
                          final at = Offset.lerp(from, seat, Curves.easeInOut.transform(w))!;
                          return Positioned(
                            left: at.dx - size / 2,
                            top: at.dy - size * 0.95,
                            child: CoachWhole(key: const ValueKey('walks'), style: who.style, look: who.look, mood: CoachMood.walk, size: size, room: true),
                          );
                        }
                        return Positioned(
                          left: seat.dx - size / 2,
                          top: seat.dy - size * 0.86,
                          child: CoachWhole(style: who.style, look: who.look, mood: CoachMood.read, size: size, sits: true, room: true),
                        );
                      }(),
                  // and the lantern over the rug keeps those sitting there warm
                  if (night) Positioned.fill(child: IgnorePointer(child: CustomPaint(painter: _LanternPainter(breathe)))),
                ]),
              ),
            ),
          ),
          // labels and taps, in the screen's own size so words stay sharp
          for (var i = 0; i < n; i++)
            if (at[i]?.label case final label?)
              // under the near ones; over the heads of those at the back, so no
              // label covers someone sitting in front
              Positioned(
                left: screen(halaqaSeat(i, n)).dx - 56,
                top: halaqaSeat(i, n).dy < roomAt(halaqaMid.x, halaqaMid.y).dy ? screen(halaqaSeat(i, n)).dy - figure * (hall == null ? 0.74 : 0.69) * k - 16 : screen(halaqaSeat(i, n)).dy + 9.5 * k,
                width: 112,
                child: Center(child: label),
              )
            else if (!taken[i] && onEmpty != null)
              Positioned(
                left: screen(halaqaSeat(i, n)).dx - 22,
                top: screen(halaqaSeat(i, n)).dy - 22,
                width: 44,
                height: 44,
                child: Semantics(
                  button: true,
                  label: emptyLabel,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onEmpty!(i),
                    child: const SizedBox.expand(), // the cushion itself is the place to tap
                  ),
                ),
              ),
          // the flag each one chose, planted by their cushion
          for (var i = 0; i < n; i++)
            if (at[i] case final who? when who.country != null && (who.walking ?? 1) >= 1)
              // on a pole by their shoulder, the cloth well above the floor
              Positioned(
                left: screen(halaqaSeat(i, n)).dx + 16 * k,
                top: screen(halaqaSeat(i, n)).dy - 40 * k,
                child: IgnorePointer(child: HandFlag(who.country!, size: 10 * k, wave: breathe + i / n, tall: 44 * k)),
              ),
          // a quiet word on each free cushion
          for (var i = 0; i < n; i++)
            if (!taken[i] && emptyLabel != null)
              Positioned(
                left: screen(halaqaSeat(i, n)).dx - 40,
                top: screen(halaqaSeat(i, n)).dy - 7,
                width: 80,
                child: IgnorePointer(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                      decoration: BoxDecoration(color: const Color(0x99FFFBF2), borderRadius: BorderRadius.circular(6)),
                      child: Text(emptyLabel!, maxLines: 1, style: const TextStyle(fontSize: 9.5, height: 1.1, color: Color(0xCC6F6353))),
                    ),
                  ),
                ),
              ),
        ]),
      ),
    );
  }
}

/// The world halaqa in the room: you at the front, those on your page round
/// you, each with the flag they chose, and each newcomer walking in to sit
/// down. Alone, there are no empty cushions: those reading elsewhere glow as
/// small lights round the rug.
class HalaqaWorldScene extends ConsumerStatefulWidget {
  final int here, elsewhere;
  final List<String> countries; // of those on your page, as they chose to show
  final String? mine;
  final double width;
  final int? hour; // left out, the room keeps its afternoon light
  const HalaqaWorldScene({super.key, required this.here, this.elsewhere = 0, this.countries = const [], this.mine, required this.width, this.hour});

  @override
  ConsumerState<HalaqaWorldScene> createState() => _HalaqaWorldSceneState();
}

class _HalaqaWorldSceneState extends ConsumerState<HalaqaWorldScene> with TickerProviderStateMixin {
  late final _breath = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();
  late final _arrive = AnimationController(vsync: this, duration: const Duration(milliseconds: 3200), value: 1);
  int _from = 0; // readers already seated when the newest began walking in

  @override
  void didUpdateWidget(HalaqaWorldScene old) {
    super.didUpdateWidget(old);
    if (widget.here > old.here) {
      _from = old.here;
      _arrive.forward(from: 0);
    } else if (widget.here < old.here) {
      _from = widget.here;
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    _arrive.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final others = widget.here;
    final alone = others == 0;
    var places = alone ? 1 : (others + 1).clamp(7, 11);
    if (places.isEven) places++; // so nobody sits right in front of another
    final me = coachFigure(ref), hall = HalaqaSetting.of(context) != null;
    return AnimatedBuilder(
      animation: Listenable.merge([_breath, _arrive]),
      builder: (context, _) => HalaqaRoomScene(
        width: widget.width,
        places: places,
        hour: widget.hour ?? 16,
        lights: alone ? widget.elsewhere : 0,
        breathe: _breath.value,
        people: [
          HalaqaPerson(style: me, look: CoachLook(age: me == FigureStyle.kid ? CoachAge.kid : CoachAge.grown), you: true, country: widget.mine),
          for (var k = 1; k <= others && k < places; k++)
            HalaqaPerson(
              // in a mosque men sit with men, and women with women
              style: hall ? me : k % 3 == 1 ? FigureStyle.woman : FigureStyle.man,
              look: CoachLook(person: (k * 3) % CoachLook.home, age: k % 4 == 3 ? CoachAge.elder : CoachAge.grown, beard: k.isEven ? CoachBeard.full : CoachBeard.light),
              country: k - 1 < widget.countries.length ? widget.countries[k - 1] : null,
              walking: k > _from ? _arrive.value : null,
            ),
        ],
      ),
    );
  }
}

class _NightPainter extends CustomPainter {
  final double breathe;
  const _NightPainter(this.breathe);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()
      ..blendMode = BlendMode.multiply
      ..color = const Color(0xFF7F84BC));
  }

  @override
  bool shouldRepaint(_NightPainter old) => false;
}

/// Warm lantern light over the circle, so those sitting there read in it.
class _LanternPainter extends CustomPainter {
  final double breathe;
  const _LanternPainter(this.breathe);

  @override
  void paint(Canvas canvas, Size size) {
    final mid = roomAt(halaqaMid.x, halaqaMid.y) - const Offset(0, 18);
    final g = 0.9 + 0.1 * math.sin(breathe * 2 * math.pi);
    final r = Rect.fromCenter(center: mid, width: 250, height: 170);
    canvas.drawOval(r, Paint()
      ..blendMode = BlendMode.softLight
      ..shader = RadialGradient(colors: [const Color(0xFFFFD27A).withValues(alpha: 0.9 * g), const Color(0x00FFD27A)]).createShader(r));
    canvas.drawOval(r, Paint()
      ..blendMode = BlendMode.screen
      ..shader = RadialGradient(colors: [const Color(0xFFFFB85A).withValues(alpha: 0.22 * g), const Color(0x00FFB85A)]).createShader(r));
  }

  @override
  bool shouldRepaint(_LanternPainter old) => old.breathe != breathe;
}
