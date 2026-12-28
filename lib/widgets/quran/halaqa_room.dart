import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../illustrations/figures.dart';
import '../illustrations/room.dart';
import '../sky/page_scene.dart' show CoachWhole, RoomStill;

/// Someone sitting in the halaqa, drawn like the room's own coach: no face,
/// their own clothes, reading.
class HalaqaPerson {
  final FigureStyle style;
  final CoachLook look;
  final bool you, lit; // lit: reading a part right now
  final Widget? label; // name and part, on a paper label under them
  const HalaqaPerson({required this.style, required this.look, this.you = false, this.lit = false, this.label});
}

/// Who an avatar stands for, as far as it says: a woman, a child or an older
/// man; anyone else is drawn as a man. [seed] varies the clothes.
(FigureStyle, CoachLook) figureOfAvatar(String avatar, int seed) {
  final person = seed.abs() % CoachLook.people;
  const women = {'🧕', '👩', '👵', '👱‍♀️', '👩‍🦱', '👩‍🦰', '🙋‍♀️'};
  const kids = {'👦', '👧', '🧒', '👶'};
  if (kids.contains(avatar)) return (FigureStyle.kid, CoachLook(person: person, age: CoachAge.kid));
  if (women.contains(avatar)) return (FigureStyle.woman, CoachLook(person: person, age: avatar == '👵' ? CoachAge.elder : CoachAge.young));
  return (FigureStyle.man, CoachLook(person: person, age: avatar == '👴' ? CoachAge.elder : CoachAge.grown, beard: avatar == '🧔' || avatar == '👴' ? CoachBeard.full : CoachBeard.light));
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
  const HalaqaRoomScene({super.key, required this.people, required this.places, required this.width, this.onEmpty, this.emptyLabel});

  /// The part of the room shown: the floor round the rug, with the window and
  /// lanterns above it.
  static const view = Rect.fromLTWH(70, 132, 220, 176);
  static const figure = 60.0;

  /// The seat each person takes, front first, then both ways round.
  static List<int> order(int n) => [0, for (var k = 1; k < n; k++) k.isOdd ? (k + 1) ~/ 2 : n - k ~/ 2];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final around = ref.watch(ambienceProvider);
    final dots = MediaQuery.devicePixelRatioOf(context);
    final k = width / view.width;
    final n = places;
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
        borderRadius: BorderRadius.circular(14),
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
                  Positioned.fill(child: RoomStill(scale: (k * dots).clamp(1.0, 5.0), painter: RoomPainter(around: around, hour: 16, minute: 30, reading: 1, halaqa: true))),
                  Positioned.fill(child: CustomPaint(painter: RoomLifePainter(around: around, lanterns: List.filled(5, true), frame: 12, sheep: false))),
                  Positioned.fill(child: CustomPaint(painter: HalaqaRugPainter(look: around.look, taken: taken, lit: lit))),
                  for (final i in drawOrder)
                    if (at[i] case final who?)
                      () {
                        // a child is drawn smaller than the grown-ups round them
                        final size = who.style == FigureStyle.kid ? figure * 0.76 : figure;
                        return Positioned(
                          left: halaqaSeat(i, n).dx - size / 2,
                          top: halaqaSeat(i, n).dy - size * 0.86,
                          child: CoachWhole(style: who.style, look: who.look, mood: CoachMood.read, size: size, sits: true, room: true),
                        );
                      }(),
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
                top: halaqaSeat(i, n).dy < roomAt(halaqaMid.x, halaqaMid.y).dy ? screen(halaqaSeat(i, n)).dy - figure * 0.74 * k - 16 : screen(halaqaSeat(i, n)).dy + 9.5 * k,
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
