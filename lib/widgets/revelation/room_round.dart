import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/ambience.dart';
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/prayer_schedule.dart' show currentTime;
import '../../logic/room_map.dart';
import '../../logic/room_own.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../illustrations/coach.dart';
import '../illustrations/room.dart';
import '../journal/sketch.dart';
import '../sky/page_scene.dart' show CoachWhole, RoomStill;
import '../sky/sky_strip.dart' show coachFigure;

/// A round window into the user's own room, on one corner of it, with the
/// guide there: the same room, at this hour and in this season.
class RoomRound extends ConsumerWidget {
  final RoomNook nook;
  final CoachMood mood;
  final double size;
  const RoomRound(this.nook, this.mood, {super.key, this.size = 220});

  static const _wall = 352.0; // where the room's right wall ends
  static const _coach = 112.0, _seated = 124.0, _standing = 150.0; // in the room's own points

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final around = ref.watch(ambienceProvider), data = ref.watch(dailyEntryProvider), now = currentTime(ref), own = ref.watch(roomOwnProvider);
    final feet = nook.feet, across = nook.stands ? _standing : _seated, zoom = size / across, dots = MediaQuery.devicePixelRatioOf(context);
    final centre = Offset(feet.dx.clamp(across / 2, _wall - across / 2), (feet.dy - (nook.stands ? 50 : 38)).clamp(across / 2, roomSize.height - across / 2));
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          foregroundPainter: _RimPainter(context.palette.ink.withValues(alpha: 0.6)),
          child: ClipPath(
            clipper: const _RoundClipper(),
            child: OverflowBox(
              alignment: Alignment.topLeft,
              minWidth: 0,
              minHeight: 0,
              maxWidth: double.infinity,
              maxHeight: double.infinity,
              child: Transform(
                transform: Matrix4.identity()
                  ..scaleByDouble(zoom, zoom, 1, 1)
                  ..translateByDouble(across / 2 - centre.dx, across / 2 - centre.dy, 0, 1),
                child: SizedBox.fromSize(
                  size: roomSize,
                  child: Stack(clipBehavior: Clip.none, children: [
                    Positioned.fill(child: RoomStill(scale: (zoom * dots).clamp(1.5, 5.0), painter: RoomPainter(around: around, hour: now.hour, minute: now.minute, water: data.waterIntake, own: own))),
                    Positioned.fill(child: CustomPaint(painter: RoomLifePainter(sheep: false, grown: own.grown, around: around, lanterns: [for (final k in fardPrayers) data.prayerStatus[k]?.fard == true], frame: 12))),
                    Positioned(left: feet.dx - _coach / 2, top: feet.dy - _coach * 0.95, child: CoachWhole(style: coachFigure(ref), look: ref.watch(coachLookProvider), mood: mood, size: _coach, sits: !nook.stands, room: true)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A ring drawn by hand, nearly round and closed without a seam.
Path _round(Size s) {
  final c = s.center(Offset.zero), r = s.width / 2 - 4, path = Path();
  for (var i = 0; i < 72; i++) {
    final a = math.pi * 2 * i / 72, rr = r * (1 + 0.012 * math.sin(a * 2 + 0.6) + 0.006 * math.sin(a * 3 + 2)), at = c + Offset(math.cos(a), math.sin(a)) * rr;
    i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
  }
  return path..close();
}

class _RoundClipper extends CustomClipper<Path> {
  const _RoundClipper();

  @override
  Path getClip(Size size) => _round(size);

  @override
  bool shouldReclip(_RoundClipper old) => false;
}

class _RimPainter extends CustomPainter {
  final Color color;
  const _RimPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawPath(_round(size), Sketch.pen(color, width: 2.4));

  @override
  bool shouldRepaint(_RimPainter old) => old.color != color;
}
