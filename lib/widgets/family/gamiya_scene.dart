import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/gamiya.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/companion_provider.dart';
import '../illustrations/figures.dart';
import '../illustrations/room.dart';
import '../room/room_beyond.dart';
import '../sky/page_scene.dart' show CoachWhole, RoomStill;
import 'gamiya_page.dart';

/// The sitting round the low table, above the gam'iya's pages: the room's own
/// floor with the rug, the book on the table, and family or friends round it.
/// The cushion in front is the reader's.
class GamiyaScene extends ConsumerWidget {
  final Size size;
  final double edge; // where the notebook begins
  final TableJar? jar; // the season's jar, on the night it's opened
  const GamiyaScene({super.key, required this.size, required this.edge, this.jar});

  static const _n = 5, _figure = 66.0;
  static const _family = [
    (FigureStyle.man, CoachLook(person: 3, beard: CoachBeard.full), CoachMood.calm),
    (FigureStyle.woman, CoachLook(person: 5), CoachMood.happy),
    (FigureStyle.man, CoachLook(person: 1, age: CoachAge.elder, beard: CoachBeard.full), CoachMood.care),
    (FigureStyle.woman, CoachLook(person: 2, age: CoachAge.elder), CoachMood.calm),
  ];
  /// Round the jar, with a child among them.
  static const _home = [
    (FigureStyle.man, CoachLook(person: 1, beard: CoachBeard.full), CoachMood.calm),
    (FigureStyle.woman, CoachLook(person: 5), CoachMood.calm),
    (FigureStyle.kid, CoachLook(person: 3, age: CoachAge.kid), CoachMood.happy),
    (FigureStyle.woman, CoachLook(person: 2, age: CoachAge.elder), CoachMood.calm),
  ];
  static const _men = [
    (FigureStyle.man, CoachLook(person: 3, beard: CoachBeard.full), CoachMood.calm),
    (FigureStyle.man, CoachLook(person: 5), CoachMood.happy),
    (FigureStyle.man, CoachLook(person: 1, beard: CoachBeard.full), CoachMood.care),
    (FigureStyle.man, CoachLook(person: 2), CoachMood.happy),
  ];
  static const _women = [
    (FigureStyle.woman, CoachLook(person: 3), CoachMood.calm),
    (FigureStyle.woman, CoachLook(person: 5), CoachMood.happy),
    (FigureStyle.woman, CoachLook(person: 1), CoachMood.care),
    (FigureStyle.woman, CoachLook(person: 2), CoachMood.happy),
  ];

  static double _tall(FigureStyle who) => who == FigureStyle.kid ? _figure * 0.8 : _figure;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final around = ref.watch(ambienceProvider), now = ref.watch(timeProvider), v = ref.watch(gamiyaViewProvider), doc = ref.watch(gamiyaProvider);
    final among = (v.draft ?? gamiyaOpen(v, doc))?.among ?? GamiyaWith.family;
    final people = jar != null ? _home : among == GamiyaWith.family ? _family : (ref.watch(speaksToHerProvider) ? _women : _men);
    final middle = roomAt(halaqaMid.x, halaqaMid.y), k = size.width / 208, left = middle.dx - 104, top = 304 - edge / k;
    // the front place looks at the page, so the table stays open to the reader
    const seats = [1, 4, 2, 3];
    final order = [0, 1, 2, 3]..sort((a, b) => halaqaSeat(seats[a], _n).dy.compareTo(halaqaSeat(seats[b], _n).dy));
    final dots = (k * MediaQuery.devicePixelRatioOf(context)).clamp(1.5, 5.0);
    return ExcludeSemantics(
      child: ClipRect(
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned(
            left: -left * k,
            top: -top * k,
            width: roomSize.width * k,
            height: roomSize.height * k,
            child: FittedBox(
              child: SizedBox.fromSize(
                size: roomSize,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(child: RoomStill(scale: dots, painter: RoomPainter(around: around, hour: now.hour, minute: now.minute, halaqa: true))),
                  Positioned(
                    left: -roomSize.width,
                    top: -roomSize.height,
                    width: roomSize.width * RoomBeyond.rooms,
                    height: roomSize.height * RoomBeyond.rooms,
                    child: RoomStill(size: roomSize * (RoomBeyond.rooms * 1.0), scale: 2, painter: RoomBeyond(around.light.stars, around.look)),
                  ),
                  Positioned.fill(child: CustomPaint(painter: RoomLifePainter(around: around, lanterns: List.filled(5, true), frame: 12, sheep: false))),
                  Positioned.fill(child: CustomPaint(painter: HalaqaRugPainter(look: around.look, taken: List.filled(_n, true), stand: false))),
                  for (final (i, p) in order.indexed) ...[
                    if (i == 2) Positioned.fill(child: CustomPaint(painter: TableRugPainter(around.look, gamiyaTable(v, doc), jar: jar))),
                    Positioned(
                      left: halaqaSeat(seats[p], _n).dx - _tall(people[p].$1) / 2,
                      top: halaqaSeat(seats[p], _n).dy - _tall(people[p].$1) * 0.86,
                      child: CoachWhole(style: people[p].$1, look: people[p].$2, mood: people[p].$3, size: _tall(people[p].$1), sits: true, room: true),
                    ),
                  ],
                ]),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
