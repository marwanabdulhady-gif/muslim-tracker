import 'dart:math' as math;
import 'dart:typed_data' show Float64List;
import 'dart:ui' as ui show Gradient;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';

import '../../data/docs/season_jar.dart' show RoomSeason, Season;
import '../../data/docs/library.dart' show LibItem, LibType;
import '../../logic/ambience.dart';
import '../../logic/customs.dart';
import '../../logic/day_light.dart';
import '../../logic/doodle.dart';
import '../../logic/farm.dart';
import '../../logic/garden.dart';
import '../../logic/small_step.dart' show GardenTree;
import '../../logic/ink.dart';
import '../../logic/room_look.dart';
import '../../logic/room_own.dart';
import '../../logic/seasonal_resolver.dart';
import 'base.dart';
import 'crayon_canvas.dart';
import 'garden_plants.dart';
import 'habit_icons.dart' show heartMark;
import 'sheep.dart';

part 'room_things.dart';
part 'room_halaqa.dart';
part 'room_jar.dart';
part 'room_gamiya.dart';
part 'room_season.dart';
part 'room_reef.dart';
part 'room_library.dart';
part 'room_tile.dart';
part 'room_majlis.dart';
part 'room_mosque.dart';
part 'room_house.dart';
part 'room_outside.dart';
part 'room_farm.dart';
part 'room_hara.dart';
part 'room_family.dart';

/// The coach's room, seen from above one corner with the two near walls taken
/// away. Drawn in a box of [roomSize]; the floor is ten steps by ten.
const roomSize = Size(360, 352);

/// A place on the floor, [z] steps above it. The right wall runs along x, the
/// left one along y, and they meet at the back.
Offset roomAt(double x, double y, [double z = 0]) => Offset(180 + (x - y) * 17, 150 + (x + y) * 8.7 - z * 17);

const _wallHeight = 8.0;
const _wood = Color(0xFFB9824F), _dark = Color(0xFF8A5B38), _gold = Color(0xFFE2AC48), _green = Color(0xFF4F8472);
const _red = Color(0xFFB8564B), _cream = Color(0xFFFFF6E3), _leaf = Color(0xFF6E9A5E), _clay = Color(0xFFC9704F), _blue = Color(0xFF6F93B0);

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;
Color _shade(Color c, [double by = 0.22]) => _mix(c, const Color(0xFF3A2A3E), by);
Color _tint(Color c, [double by = 0.3]) => _mix(c, const Color(0xFFFFFBEF), by);

Path _poly(List<Offset> p) => Path()..addPolygon(p, true);

/// A flat piece lying at height [z].
Path _flat(double x0, double y0, double x1, double y1, [double z = 0]) => _poly([roomAt(x0, y0, z), roomAt(x1, y0, z), roomAt(x1, y1, z), roomAt(x0, y1, z)]);

/// A piece standing along x, at [y]; and one along y, at [x].
Path _alongX(double y, double x0, double z0, double x1, double z1) => _poly([roomAt(x0, y, z0), roomAt(x1, y, z0), roomAt(x1, y, z1), roomAt(x0, y, z1)]);
Path _alongY(double x, double y0, double z0, double y1, double z1) => _poly([roomAt(x, y0, z0), roomAt(x, y1, z0), roomAt(x, y1, z1), roomAt(x, y0, z1)]);

void _box(Canvas c, double x0, double y0, double z0, double x1, double y1, double z1, Color color, {Color? top}) => c
  ..drawPath(_alongX(y1, x0, z0, x1, z1), fillP(color))
  ..drawPath(_alongY(x1, y0, z0, y1, z1), fillP(_shade(color, 0.16)))
  ..drawPath(_flat(x0, y0, x1, y1, z1), fillP(top ?? _tint(color)));

/// A circle of radius [r] steps on the floor or a table.
Rect _disc(Offset at, double r) => Rect.fromCenter(center: at, width: r * 48, height: r * 24.6);

/// Five lanterns hang on the left wall, one for each prayer.
Offset roomLantern(int i) => roomAt(0, 1.0 + i * 1.95, 7.1 - math.sin((i + 0.5) / 5 * math.pi) * 0.3);

/// The colours a room is done in.
({Color left, Color right, Color boards, Color seat, Color cushion, Color curtain, Color frame, Color rug, Color rugLight}) roomColors(RoomLook look) => switch (look) {
      RoomLook.korrasti => (left: const Color(0xFFCBD9BD), right: const Color(0xFFF4DBB9), boards: const Color(0xFFE6BD8C), seat: _red, cushion: const Color(0xFFCF7768), curtain: const Color(0xFFD98A6A), frame: _dark, rug: _green, rugLight: const Color(0xFF7FAE94)),
      RoomLook.egypt => (left: const Color(0xFFF0D29A), right: const Color(0xFFF7E2BC), boards: const Color(0xFFDDA97A), seat: const Color(0xFF2F5E9E), cushion: const Color(0xFF4F7DB8), curtain: const Color(0xFFF1DDB4), frame: const Color(0xFF8A5634), rug: const Color(0xFFB8413A), rugLight: const Color(0xFFDD8A62)),
      RoomLook.hijaz || RoomLook.jeddah => (left: const Color(0xFFDCE8E1), right: const Color(0xFFFBF3E4), boards: const Color(0xFFE3C9A2), seat: const Color(0xFF9C2F45), cushion: const Color(0xFFB9506A), curtain: const Color(0xFFFFFAF0), frame: const Color(0xFF4E8F7C), rug: const Color(0xFF9C2F45), rugLight: const Color(0xFFC9707C)),
      RoomLook.reef => (left: const Color(0xFFE5B985), right: const Color(0xFFF1D09E), boards: _tile, seat: const Color(0xFFB23A38), cushion: const Color(0xFFCB6A5C), curtain: _teal, frame: _dark, rug: _green, rugLight: const Color(0xFF8CBBA2)),
    };

/// The still room: walls, floor and furniture.
class RoomPainter extends CustomPainter {
  /// The hour, the season and the rest of what the room is dressed up for.
  /// Quiet days make it softer without saying why: a screen can be seen by others.
  final Ambience around;
  final int hour, minute;
  final int water; // glasses today
  final double work, reading; // 0 to 1
  final GardenGlimpse? garden; // seen from the window

  /// The user's own things; without them it's anybody's room.
  final RoomOwn? own;

  /// The coach has the computer on its knees, so the desk is left without it.
  final bool laptopOut;

  /// The floor cleared for a halaqa: the small carpet, the reading cushion and
  /// the mushaf's stand make way for [HalaqaRugPainter]'s big rug.
  final bool halaqa;

  /// One of the tiles is loose: «تحت البلاطة» is there.
  final bool tile;

  /// Without them the clock's face is left for [RoomHands], so a minute going
  /// by doesn't draw the whole room again.
  final bool hands;
  /// The window's glass is left clear, for [RoomWindowView] to be seen through.
  final bool clear;
  /// The radio is on the bookcase, in the look that has one; otherwise
  /// [RadioPainter] has it, as a step brings it.
  final bool radio;
  const RoomPainter({this.radio = true, this.clear = false, required this.around, required this.hour, required this.minute, this.water = 0, this.work = 0, this.reading = 0, this.garden, this.own, this.laptopOut = false, this.halaqa = false, this.tile = false, this.hands = true});

  DayLight get light => around.light;
  RoomLook get _look => around.look;
  bool get _reef => around.look == RoomLook.reef;
  Color get _desks => _reef ? _mudwood : _wood;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / roomSize.width);
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0);
    _walls(c, canvas);
    _reef ? _reefNiche(c, canvas) : _mihrab(c);
    _lampRope(c);
    _window(c, canvas);
    _floorThings(c);
    _bookcase(c);
    _drawings(c, canvas);
    _desk(c);
    if (!halaqa) _chair(c);
    if (own != null) _journal(c);
    _counter(c);
    _seat(c);
    _corner(c);
    _faces(c);
    _surah(c, canvas);
    _dressUp(c, canvas);
    if (own?.season case final j?) seasonJar(c, canvas, roomSeasonJar(around, own), _jarK, season: j.season, bits: j.bits, lit: 0.5);
    _dusk(canvas);
    canvas.restore();
  }

  // ------------------------------------------------------------ the shell

  void _walls(Canvas c, Canvas plain) {
    plain.drawPath(
      _poly([roomAt(0, 10.6), roomAt(10.6, 10.6), roomAt(10.6, 0)]).shift(const Offset(0, 11)),
      Paint()
        ..color = const Color(0x33352A40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7),
    );
    if (_reef) {
      plain.save();
      plain.clipPath(_poly(_reefEdge));
      countryShell(plain, c as CrayonCanvas);
      plain.restore();
      return;
    }
    final (left: sage, right: sand, :boards, seat: _, cushion: _, curtain: _, frame: _, rug: _, rugLight: _) = roomColors(_look);
    for (final (wall, colour) in [(_alongY(0, 0, 0, 10, _wallHeight), sage), (_alongX(0, 0, 0, 10, _wallHeight), sand), (_flat(0, 0, 10, 10), boards)]) {
      c.drawPath(wall, fillP(colour));
      plain.drawPath(wall, Paint()..color = colour.withValues(alpha: 0.6)); // so the big sheets stay calm
    }
    for (var i = 1; i < 10; i++) {
      c.drawLine(roomAt(0, i.toDouble()), roomAt(10, i.toDouble()), strokeP(const Color(0x66946038), 0.9));
      final x = (i * 3.7) % 9 + 0.5;
      c.drawLine(roomAt(x, i - 1), roomAt(x, i.toDouble()), strokeP(const Color(0x66946038), 0.9));
    }
    // skirting boards, and the cut edge of the walls and the floor
    c
      ..drawPath(_alongY(0, 0, 0, 10, 0.4), fillP(_cream))
      ..drawPath(_alongX(0, 0, 0, 10, 0.4), fillP(_cream))
      ..drawPath(_poly([roomAt(0, 0, _wallHeight), roomAt(0, 10, _wallHeight), roomAt(-0.4, 10, _wallHeight), roomAt(-0.4, -0.4, _wallHeight), roomAt(10, -0.4, _wallHeight), roomAt(10, 0, _wallHeight)]), fillP(_cream))
      ..drawPath(_poly([roomAt(0, 10), roomAt(10, 10), roomAt(10, 10, -0.6), roomAt(0, 10, -0.6)]), fillP(_wood))
      ..drawPath(_poly([roomAt(10, 0), roomAt(10, 10), roomAt(10, 10, -0.6), roomAt(10, 0, -0.6)]), fillP(_dark));
  }

  // ----------------------------------------------------------- left wall

  /// A niche in the wall, so the rug knows where to face.
  void _mihrab(Canvas c) {
    Path arch(double inset) {
      final a = 5.6 + inset, b = 8.8 - inset, low = 0.4, high = 4.9 - inset * 1.3;
      Offset p(double y, double z) => roomAt(0, y, z);
      final l = p(b, high - 1.9), r = p(a, high - 1.9), top = p((a + b) / 2, high), lb = p(b, low), rb = p(a, low);
      final lc = p(b, high - 0.7), rc = p(a, high - 0.7);
      return Path()
        ..moveTo(lb.dx, lb.dy)
        ..lineTo(l.dx, l.dy)
        ..quadraticBezierTo(lc.dx, lc.dy, top.dx, top.dy)
        ..quadraticBezierTo(rc.dx, rc.dy, r.dx, r.dy)
        ..lineTo(rb.dx, rb.dy)
        ..close();
    }

    c
      ..drawPath(arch(0), fillP(_gold))
      ..drawPath(arch(0.28), fillP(_cream))
      ..drawPath(arch(0.5), fillP(_shade(_green, 0.3)));
    // the back of the niche, seen past its near side
    c.save();
    c.clipPath(arch(0.5));
    c.drawPath(arch(0.5).shift(const Offset(6, -4)), fillP(const Color(0xFFA9CDB6)));
    for (final (y, z) in const [(6.3, 1.2), (7.0, 1.2), (7.7, 1.2), (6.3, 2.1), (7.7, 2.1), (6.3, 3.0), (7.7, 3.0)]) {
      sparkle(c, roomAt(0, y - 0.15, z), 4, const Color(0xFF5E9A82));
    }
    final lamp = roomAt(0, 7.0, 2.35);
    c
      ..drawLine(roomAt(0, 7.0, 4.4), lamp, strokeP(_dark, 1))
      ..drawPath(_poly([lamp + const Offset(-4, 0), lamp + const Offset(4, 0), lamp + const Offset(3, 5), lamp + const Offset(6, 10), lamp + const Offset(2.5, 16), lamp + const Offset(-2.5, 16), lamp + const Offset(-6, 10), lamp + const Offset(-3, 5)]), fillP(_gold));
    c.restore();
  }

  void _lampRope(Canvas c) {
    final from = roomAt(0, 0.1, 7.7), to = roomAt(0, 9.9, 7.7);
    final rope = Path()..moveTo(from.dx, from.dy);
    for (var i = 0; i < 5; i++) {
      final at = roomLantern(i);
      rope.quadraticBezierTo(at.dx + 9, at.dy - 2, at.dx, at.dy);
    }
    rope.lineTo(to.dx, to.dy);
    c.drawPath(rope, strokeP(_dark, 1.2));
  }

  void _bookcase(Canvas c) {
    const x = 1.25, y0 = 1.5, y1 = 4.5, high = 4.9;
    _box(c, 0, y0, 0, x, y1, high, _reef ? _mix(roomColors(_look).left, roomColors(_look).right, 0.4) : _wood);
    if (_reef) _flecks((c as CrayonCanvas).plain, _alongY(x, y0, 0, y1, high), 11, 30);
    final mine = own != null;
    const covers = [_red, _green, _gold, _blue, Color(0xFF8C6A9C), _clay, Color(0xFF9DB58A)];
    for (var row = 0; row < 3; row++) {
      final z = 0.3 + row * 1.52;
      c.drawPath(_alongY(x, y0 + 0.22, z, y1 - 0.22, z + 1.32), fillP(_reef ? const Color(0xFF8E5C3E) : const Color(0xFF6B4630)));
      if (_reef) c.drawPath(_alongY(x + 0.05, y0 + 0.14, z - 0.13, y1 - 0.14, z + 0.02), fillP(_mudwood));
      if (mine) continue;
      var y = y0 + 0.32;
      for (var i = 0; y < y1 - 0.6; i++) {
        final k = (i * 5 + row * 3) % 7, wide = 0.24 + (k % 3) * 0.06;
        if (row == 1 && i == 4) {
          // a gap with a little pot
          final at = roomAt(x, y + 0.35, z);
          c
            ..drawPath(_poly([at + const Offset(-5, -8), at + const Offset(5, -8), at + const Offset(4, 0), at + const Offset(-4, 0)]), fillP(_clay))
            ..drawCircle(at + const Offset(0, -12), 5.4, fillP(_leaf));
          y += 0.85;
          continue;
        }
        c.drawPath(_alongY(x, y, z, y + wide, z + 0.86 + (k % 4) * 0.12), fillP(covers[k]));
        y += wide + 0.03;
      }
    }
    if (_reef && radio) _wireless(c);
    if (mine) return _books(c, x, y0, y1);
    if (_reef) return;
    _box(c, 0.3, 3.3, high, 1.0, 4.1, high + 0.25, _red);
    _box(c, 0.35, 3.35, high + 0.25, 0.95, 4.05, high + 0.48, _blue);
  }

  // ---------------------------------------------------------- right wall

  void _window(Canvas c, Canvas plain) {
    const x0 = 1.1, x1 = 4.1, z0 = 3.7, z1 = 7.0;
    c.drawPath(_alongX(0, x0 - 0.25, z0 - 0.25, x1 + 0.25, z1 + 0.25), fillP(roomColors(_look).frame));
    final glass = _alongX(0, x0, z0, x1, z1);
    if (clear) {
      plain.drawPath(glass, Paint()..blendMode = BlendMode.clear);
    } else {
      plain
        ..save()
        ..clipPath(glass);
      _view(c, plain, glass);
      plain.restore();
    }
    if (_look != RoomLook.korrasti && !_reef) _carved(c, plain, x0, x1, z0, z1);
    final bar = strokeP(_look == RoomLook.korrasti ? _cream : roomColors(_look).frame, 2.6);
    c
      ..drawLine(roomAt((x0 + x1) / 2, 0, z0), roomAt((x0 + x1) / 2, 0, z1), bar)
      ..drawLine(roomAt(x0, 0, 5.4), roomAt(x1, 0, 5.4), bar)
      ..drawPath(glass, strokeP(_look == RoomLook.korrasti ? _cream : roomColors(_look).frame, 2.2));
    if (_look.roshan) return; // the lattice does for curtains
    if (_reef) return _reefShutters(c, x0, x1, z0, z1);
    // curtains, tied back; further when there's a garden to see
    final wide = garden == null ? 1.0 : 0.62;
    for (final (a, side) in const [(x0 - 0.45, 1.0), (x1 + 0.45, -1.0)]) {
      final top0 = roomAt(a, 0, z1 + 0.5), top1 = roomAt(a + side * 1.25 * wide, 0, z1 + 0.5), tie = roomAt(a + side * 0.35, 0, 5), low0 = roomAt(a, 0, z0 - 0.7), low1 = roomAt(a + side * 0.7, 0, z0 - 0.7);
      final mid = roomAt(a + side * 1.1 * wide, 0, 5.6);
      c.drawPath(
          Path()
            ..moveTo(top0.dx, top0.dy)
            ..lineTo(top1.dx, top1.dy)
            ..quadraticBezierTo(mid.dx, mid.dy, tie.dx, tie.dy)
            ..lineTo(low1.dx, low1.dy)
            ..lineTo(low0.dx, low0.dy)
            ..close(),
          fillP(roomColors(_look).curtain));
      c.drawLine(roomAt(a, 0, 5), tie, strokeP(_gold, 2.4));
    }
    c.drawLine(roomAt(x0 - 0.8, 0, z1 + 0.55), roomAt(x1 + 0.8, 0, z1 + 0.55), strokeP(_dark, 2.6));
  }

  /// What the window looks out on.
  void _view(Canvas c, Canvas plain, Path glass) {
    const x0 = 1.1, x1 = 4.1, z0 = 3.7;
    plain.drawRect(glass.getBounds(), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [light.skyTop, light.skyLow]).createShader(glass.getBounds()));
    if (light.stars > 0.1) {
      final many = around.season == SeasonalEvent.lastTenNights || around.season == SeasonalEvent.israMiraj;
      for (final (x, z) in [(1.5, 6.5), (2.3, 5.8), (3.7, 6.6), (3.4, 5.2), (1.7, 5.1), if (many) ...[(1.3, 5.8), (2.0, 6.7), (2.8, 6.5), (3.2, 5.9), (3.9, 5.9), (2.2, 5.0)]]) {
        sparkle(plain, roomAt(x, 0, z), 3, const Color(0xFFFFEFC2).withValues(alpha: light.stars));
      }
    }
    final u = light.sun ?? light.moon ?? 0.5;
    final orb = roomAt(x0 + 0.5 + u * 2, 0, 5.2 + math.sin(u * math.pi) * 1.1);
    plain.drawCircle(orb, 8, Paint()..color = light.sun == null ? const Color(0xFFFFF1CC) : const Color(0xFFFFD562));
    if (light.sun == null) moonShade(plain, orb, 8, around.feast.day, _mix(light.skyTop, light.skyLow, 0.4));
    // the city outside
    final far = _mix(light.skyLow, const Color(0xFF35507A), garden == null ? 0.5 : 0.32), up = garden == null ? 0.0 : 0.75;
    if (!_reef) for (final (x, z, w) in const [(1.3, 4.6, 0.5), (2.0, 4.3, 0.6), (3.2, 4.5, 0.7), (3.9, 4.9, 0.3)]) {
      plain.drawPath(_alongX(0, x - w / 2, z0, x + w / 2, z + up), Paint()..color = far);
    }
    if (_reef && garden == null) _reefFields(c, plain, x0, x1, z0);
    if (!_reef) plain
      ..drawCircle(roomAt(2.6, 0, 4.25 + up), 7, Paint()..color = far)
      ..drawPath(_alongX(0, 2.95, z0, 3.08, 5.4 + up), Paint()..color = far);
    if (_reef && garden != null) _reefFields(c, plain, x0, x1, z0);
    if (garden case final g?) _outside(c, plain, g, glass);
  }

  /// The garden under the window: a hedge with the trees that stay, the week's
  /// beds in front of it, and today's plant right by the sill.
  void _outside(Canvas c, Canvas plain, GardenGlimpse g, Path glass) {
    plain.drawPath(_alongX(0, 0.8, 3.4, 4.4, 5.0), Paint()..color = const Color(0xFFBFD39A));
    for (var i = 0; i < 9; i++) {
      final at = roomAt(1.0 + i * 0.42, 0, 5.0);
      c.drawOval(Rect.fromCenter(center: at, width: 10, height: 7), fillP(i.isEven ? const Color(0xFF6FA25A) : const Color(0xFF9CC46A)));
    }
    for (final (i, tree) in g.trees.indexed) {
      drawGardenTree(c, roomAt(const [3.55, 1.7, 2.62][i], 0, 4.85), 25, tree);
    }
    void day(double? grown, Offset at, double size) {
      drawBed(c, at, size * 0.62);
      if (grown != null) drawDayPlant(c, at, size, grown);
    }

    for (var i = 0; i < g.week.length - 1; i++) {
      day(g.week[i], roomAt(1.3 + i * 0.52, 0, 4.5), 13);
    }
    if (g.week.isNotEmpty) day(g.week.last ?? 0, roomAt(3.3, 0, 3.9), 31);
    if (light.stars > 0.02) {
      plain.drawPath(
          _alongX(0, 0.8, 3.4, 4.4, 5.9),
          Paint()
            ..blendMode = BlendMode.multiply
            ..color = _mix(Colors.white, gardenNight, light.stars));
    }
    if (around.ramadan) {
      for (var i = 0; i < 6; i++) {
        final at = roomAt(1.35 + i * 0.5, 0, 6.15 - math.sin(i / 5 * math.pi) * 0.35);
        glow(plain, at, 5, const Color(0xFFFFC65A), 1.4);
        plain.drawCircle(at, 1.5, Paint()..color = const Color(0xFFFFD978));
      }
    }
  }

  /// Lattice at the window's sides, and over it the coloured fan of Egypt or
  /// the Hijaz's carved crown.
  void _carved(Canvas c, Canvas plain, double x0, double x1, double z0, double z1) {
    final wood = roomColors(_look).frame, bead = Paint()..color = wood;
    for (final (a, b) in [(x0, x0 + 0.55), (x1 - 0.55, x1)]) {
      plain.drawPath(_alongX(0, a, z0, b, z1), Paint()..color = wood.withValues(alpha: 0.35));
      for (var z = z0 + 0.15; z < z1; z += 0.3) {
        for (var x = a + 0.1; x < b; x += 0.18) {
          plain.drawCircle(roomAt(x, 0, z), 1.1, bead);
        }
      }
      c.drawPath(_alongX(0, a, z0, b, z1), strokeP(wood, 1.4));
    }
    const glass = [Color(0xFFF2A81D), Color(0xFFE2486B), Color(0xFF2FA7A0), Color(0xFF3C6FD1)];
    if (_look == RoomLook.egypt) {
      final mid = (x0 + x1) / 2;
      Offset at(double a, double r) => roomAt(mid + math.cos(a) * r * 1.6, 0, z1 - 1.25 + math.sin(a) * r * 1.2);
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 6, b = a + math.pi / 6;
        c.drawPath(_poly([at(a, 0.35), at(a, 0.95), at((a + b) / 2, 1), at(b, 0.95), at(b, 0.35)]), fillP(glass[i % 4]));
      }
      c.drawPath(_poly([for (var i = 0; i <= 8; i++) at(i * math.pi / 8, 0.35)]), fillP(_gold));
    } else {
      c.drawPath(_alongX(0, x0 - 0.25, z1 - 0.75, x1 + 0.25, z1 + 0.35), fillP(wood));
      for (var i = 0; i < 5; i++) {
        final x = x0 + 0.3 + i * 0.6;
        c
          ..drawPath(_alongX(0, x - 0.18, z1 - 0.6, x + 0.18, z1 - 0.05), fillP(glass[i % 4]))
          ..drawPath(_poly([roomAt(x - 0.3, 0, z1 + 0.35), roomAt(x, 0, z1 + 0.8), roomAt(x + 0.3, 0, z1 + 0.35)]), fillP(wood));
      }
    }
  }

  void _desk(Canvas c) {
    // the far leg, the drawers and the top
    _box(c, 3.95, 0.2, 0, 4.15, 1.6, 2.3, _desks);
    _box(c, 0.75, 0.2, 0, 1.95, 1.6, 2.3, _desks);
    for (var i = 0; i < 3; i++) {
      c
        ..drawPath(_alongX(1.6, 0.87, 0.15 + i * 0.72, 1.83, 0.75 + i * 0.72), _reef ? fillP(_tint(_teal, 0.1)) : strokeP(_dark, 1))
        ..drawCircle(roomAt(1.35, 1.6, 0.45 + i * 0.72), 1.5, fillP(_gold));
    }
    _box(c, 0.65, 0.1, 2.3, 4.25, 1.75, 2.55, _desks);
    const z = 2.55;
    // the computer, with the day's work on its screen, unless the coach has it on its knees
    if (!laptopOut) {
      c
        ..drawPath(_flat(2.55, 0.75, 3.95, 1.45, z), fillP(const Color(0xFFB9C2C8)))
        ..drawPath(_alongX(0.7, 2.5, z, 4.0, z + 1.35), fillP(const Color(0xFF4A5866)))
        ..drawPath(_alongX(0.7, 2.62, z + 0.14, 3.88, z + 1.23), fillP(const Color(0xFFD8ECE4)));
      for (var i = 0; i < 3; i++) {
        final on = work * 3 > i + 0.01;
        c.drawLine(roomAt(2.78, 0.7, z + 1.0 - i * 0.32), roomAt(3.5 - (i % 2) * 0.2, 0.7, z + 1.0 - i * 0.32), strokeP(on ? _green : const Color(0xFFA9B9BC), 2));
        if (on) c.drawCircle(roomAt(3.7, 0.7, z + 1.0 - i * 0.32), 1.5, fillP(_gold));
      }
    }
    // pencils and a lamp
    for (final (i, col) in const [_red, _gold, _blue].indexed) {
      c.drawLine(roomAt(2.15, 0.6, z + 0.4), roomAt(2.15, 0.6, z + 0.4) + Offset(-4.0 + i * 4, -11), strokeP(col, 1.8));
    }
    _box(c, 2.0, 0.45, z, 2.3, 0.75, z + 0.5, _reef ? _clay : _green);
    if (_reef) {
      _kerosene(c, roomAt(1.15, 0.8, z));
      c.drawPath(_flat(1.5, 1.0, 2.3, 1.6, z), fillP(Colors.white));
      return;
    }
    final foot = roomAt(1.15, 0.8, z), knee = foot + const Offset(-6, -17), head = foot + const Offset(7, -29);
    c
      ..drawOval(_disc(foot, 0.24), fillP(_red))
      ..drawLine(foot, knee, strokeP(_dark, 2))
      ..drawLine(knee, head, strokeP(_dark, 2))
      ..drawPath(_poly([head + const Offset(-5, -4), head + const Offset(4, -5), head + const Offset(12, 5), head + const Offset(-4, 8)]), fillP(_red));
    c.drawPath(_flat(1.5, 1.0, 2.3, 1.6, z), fillP(Colors.white));
  }

  void _counter(Canvas c) {
    const x0 = 4.95, x1 = 7.35, y1 = 1.6;
    // a shelf of cups above
    if (around.feast.ramadan) {
      _calendar(c);
    } else if (around.season == SeasonalEvent.eidFitr) {
      _newClothes(c);
    } else if (!_picture(c) && !_wallTaken) {
      if (_reef) {
        _nile(c);
      } else {
      _box(c, 5.1, 0, 5.1, 7.2, 0.6, 5.3, _wood);
      for (final (i, col) in const [_clay, _cream, _green, _gold].indexed) {
        if (own?.season != null && i < 2) continue;
        _cup(c, roomAt(5.4 + i * (own == null ? 0.5 : 0.4), 0.3, 5.3), col, 0.8);
      }
      }
    }
    _box(c, x0, 0, 0, x1, y1, 2.5, _reef ? const Color(0xFFA9714A) : const Color(0xFF8FB0A0));
    for (var i = 0; i < 2; i++) {
      final a = x0 + 0.15 + i * 1.1;
      c
        ..drawPath(_alongX(y1, a, 0.3, a + 1.0, 2.25), _reef ? fillP(_tint(const Color(0xFFA9714A), 0.18)) : strokeP(const Color(0xFF4E7364), 1.1))
        ..drawCircle(roomAt(a + (i == 0 ? 0.85 : 0.15), y1, 1.4), 1.6, fillP(_gold));
    }
    _box(c, x0 - 0.1, 0, 2.5, x1 + 0.1, y1 + 0.12, 2.75, const Color(0xFFF2E6D0));
    if (_reef) _crochet(c, x0 - 0.1, x1 + 0.1, y1 + 0.13);
    const z = 2.75;
    // the kettle on its ring
    if (_reef) {
      _television(c);
      c
        ..drawOval(_disc(roomAt(6.62, 1.25, z) + const Offset(1, 2.5), 0.72), fillP(const Color(0xFF9FAEB2)))
        ..drawOval(_disc(roomAt(6.62, 1.25, z) + const Offset(1, 1), 0.72), fillP(const Color(0xFFD3DCDD)));
    }
    final k = _kettleAt(_look), pot = _reef ? const Color(0xFFB4C2C8) : _red;
    final j = _reef ? roomAt(6.95, 0.42, z) : roomAt(6.55, 0.7, z);
    if (_reef) _jug(c, j);
    c
      ..drawOval(_disc(k, 0.36), fillP(const Color(0xFF5B5560)))
      ..drawPath(
          Path()
            ..moveTo(k.dx - 9, k.dy)
            ..quadraticBezierTo(k.dx - 11, k.dy - 13, k.dx, k.dy - 15)
            ..quadraticBezierTo(k.dx + 11, k.dy - 13, k.dx + 9, k.dy)
            ..close(),
          fillP(pot))
      ..drawLine(k + const Offset(-8, -6), k + const Offset(-15, -12), strokeP(pot, 3.4))
      ..drawArc(Rect.fromCenter(center: k + const Offset(0, -14), width: 14, height: 14), math.pi, math.pi, false, strokeP(_dark, 2))
      ..drawCircle(k + const Offset(0, -16), 1.8, fillP(_gold));
    if (_reef) {
      _tea(c, roomAt(5.95, 1.42, z));
      if (own == null) _tea(c, roomAt(7.2, 1.45, z)); // the jar of ideas stands there
    } else {
      _jug(c, j);
      _cup(c, roomAt(5.9, 1.3, z), _gold, 1);
      _cup(c, roomAt(6.9, 1.35, z), _clay, 1);
    }
    if (own case final own?) ideasJar(c, roomJar(around, own), 0.82, papers: own.jar);
  }

  /// The jug empties into the person: it fills with the glasses drunk.
  void _jug(Canvas c, Offset j) {
    Path jug(double top) => Path()
      ..moveTo(j.dx - 7, j.dy)
      ..lineTo(j.dx - 7 - top * 1.6, j.dy - 21 * top)
      ..lineTo(j.dx + 7 + top * 1.6, j.dy - 21 * top)
      ..lineTo(j.dx + 7, j.dy)
      ..close();
    c.drawPath(jug(1), fillP(const Color(0xFFEAF5F5)));
    if (water > 0) c.drawPath(jug(0.9 * (water / 8).clamp(0.0, 1.0)), fillP(const Color(0xFF7FC1DA)));
    c
      ..drawPath(jug(1), strokeP(const Color(0xFF4F7F96), 1.5))
      ..drawArc(Rect.fromCenter(center: j + const Offset(9, -11), width: 11, height: 13), -math.pi / 2, math.pi, false, strokeP(const Color(0xFF4F7F96), 2));
  }

  void _cup(Canvas c, Offset at, Color color, double k) => c
    ..drawArc(Rect.fromCenter(center: at + Offset(4.6 * k, -4 * k), width: 6 * k, height: 6 * k), -math.pi / 2, math.pi, false, strokeP(_shade(color), 1.4))
    ..drawPath(_poly([at + Offset(-4.6 * k, -8.6 * k), at + Offset(4.6 * k, -8.6 * k), at + Offset(3.4 * k, 0), at + Offset(-3.4 * k, 0)]), fillP(color));

  /// The chair at the desk, pulled out for the coach to sit and work.
  void _chair(Canvas c) {
    const x0 = 2.45, x1 = 3.55, y0 = 2.4, y1 = 3.35, h = 1.05;
    // four legs, then the seat with its cushion, then the back against the desk side
    for (final (x, y) in const [(x0 + 0.08, y0 + 0.08), (x1 - 0.2, y0 + 0.08), (x0 + 0.08, y1 - 0.2), (x1 - 0.2, y1 - 0.2)]) {
      _box(c, x, y, 0, x + 0.12, y + 0.12, h - 0.15, _reef ? _straw : _wood);
    }
    _box(c, x0, y0, h - 0.15, x1, y1, h, _reef ? _straw : _wood, top: roomColors(_look).cushion);
    if (_reef) return _palmBack(c, x0, x1, y0, h);
    _box(c, x0, y0 - 0.06, h, x1, y0 + 0.1, h + 1.45, _wood);
    c.drawPath(_alongX(y0 + 0.1, x0 + 0.2, h + 0.35, x1 - 0.2, h + 1.2), fillP(roomColors(_look).cushion));
  }

  /// A low seat to have tea on.
  void _seat(Canvas c) {
    _clock(c);
    if (_reef) _setteeBack(c);
    for (var i = 0; !_reef && i < 2; i++) {
      _box(c, 7.75 + i * 1.08, 0.08, 0.9, 8.75 + i * 1.08, 0.6, 2.7, _reef ? (i == 0 ? _cream : _leaf) : i == 0 ? _gold : _green);
    }
    _box(c, 7.7, 0.1, 0, 9.95, 2.3, 0.9, roomColors(_look).seat, top: roomColors(_look).cushion);
    if (_reef) _flowers(c);
    for (var i = 0; !_reef && i < 6; i++) {
      final a = 7.85 + i * 0.35;
      c.drawPath(_poly([roomAt(a, 2.3, 0.45), roomAt(a + 0.14, 2.3, 0.68), roomAt(a + 0.28, 2.3, 0.45), roomAt(a + 0.14, 2.3, 0.22)]), fillP(i.isEven ? _gold : _cream));
    }
    if (!_reef) c.drawPath(_flat(7.9, 0.75, 9.75, 2.1, 0.9), strokeP(_cream, 1.4));
    if (!around.resting) return;
    // a soft blanket over it, down to the floor
    const wool = Color(0xFFE9B7BE);
    c
      ..drawPath(_flat(7.85, 0.62, 9.95, 2.32, 0.98), fillP(wool))
      ..drawPath(_alongX(2.34, 7.85, 0.18, 9.95, 0.98), fillP(_shade(wool, 0.08)))
      ..drawPath(_alongY(9.97, 0.62, 0.18, 2.34, 0.98), fillP(_shade(wool, 0.2)));
    for (var i = 0; i < 6; i++) {
      c.drawLine(roomAt(7.98 + i * 0.36, 2.34, 0.2), roomAt(7.98 + i * 0.36, 2.34, 0), strokeP(_cream, 1.6));
      flower(c, roomAt(8.15 + (i % 3) * 0.7, i < 3 ? 1.0 : 1.95, 0.98), 2.6, _cream);
    }
  }

  void _clock(Canvas c) {
    // a round clock leans with its wall
    Offset on(double a, double r) => RoomHands._on(a, r);
    Path ring(double r) => _poly([for (var i = 0; i < 28; i++) on(i * math.pi / 14, r)]);
    c
      ..drawPath(ring(17), fillP(_reef ? _teal : _dark))
      ..drawPath(ring(13.5), fillP(_cream));
    for (var i = 0; i < 12; i += 3) {
      c.drawLine(on(i * math.pi / 6, 10.5), on(i * math.pi / 6, 12), strokeP(_dark, 1.4));
    }
    // left out, they still count as two shapes, so the rest is drawn by the same hand
    RoomHands._draw(c, hour, minute, hands ? (v) => v : (_) => const Color(0x00000000));
  }

  // -------------------------------------------------------- days and seasons

  /// A framed picture over the counter for the days that have one.
  bool _picture(Canvas c) {
    const x0 = 5.15, x1 = 7.15, z0 = 4.1, z1 = 6.3;
    final sky = switch (around.season) {
      SeasonalEvent.dhulHijjah || SeasonalEvent.eidAdha => const Color(0xFFF6D79A),
      SeasonalEvent.israMiraj => const Color(0xFF2F3670),
      SeasonalEvent.muharram => const Color(0xFF2F6B5A),
      _ => null,
    };
    if (sky == null) return false;
    Offset p(double x, double z) => roomAt(x, 0, z);
    c
      ..drawPath(_alongX(0, x0, z0, x1, z1), fillP(_gold))
      ..drawPath(_alongX(0, x0 + 0.16, z0 + 0.16, x1 - 0.16, z1 - 0.16), fillP(sky));
    switch (around.season) {
      case SeasonalEvent.israMiraj:
        // the Dome of the Rock under the stars
        final l = p(5.7, 5.05), r = p(6.6, 5.05), top = p(6.15, 5.85);
        c
          ..drawPath(_alongX(0, 5.4, 4.3, 6.9, 4.75), fillP(_cream))
          ..drawPath(_alongX(0, 5.65, 4.75, 6.65, 5.05), fillP(_blue))
          ..drawPath(
              Path()
                ..moveTo(l.dx, l.dy)
                ..cubicTo(l.dx - 1, l.dy - 10, top.dx - 5, top.dy, top.dx, top.dy)
                ..cubicTo(top.dx + 5, top.dy + 2, r.dx + 1, r.dy - 10, r.dx, r.dy)
                ..close(),
              fillP(_gold));
        for (final (x, z) in const [(5.5, 5.85), (6.8, 5.8), (6.75, 5.3), (5.45, 5.3)]) {
          sparkle(c, p(x, z), 2.6, const Color(0xFFFFEFC2));
        }
      case SeasonalEvent.muharram:
        // a new crescent for the new year
        c.drawPath(
            Path.combine(PathOperation.difference, Path()..addOval(Rect.fromCircle(center: p(6.1, 5.2), radius: 11)), Path()..addOval(Rect.fromCircle(center: p(6.1, 5.2) + const Offset(5, -4), radius: 9.5))),
            fillP(const Color(0xFFFFE29A)));
        sparkle(c, p(6.55, 5.5), 4, _cream);
        sparkle(c, p(5.6, 5.8), 2.6, _cream);
      case _:
        // the Kaaba
        const cloth = Color(0xFF34303A);
        c
          ..drawPath(_alongX(0, 5.32, 4.27, 6.98, 4.55), fillP(_cream))
          ..drawPath(_alongX(0, 5.65, 4.5, 6.65, 5.65), fillP(cloth))
          ..drawPath(_alongX(0, 5.65, 5.2, 6.65, 5.38), fillP(_gold))
          ..drawPath(_alongX(0, 6.3, 4.55, 6.5, 5.0), fillP(_gold));
    }
    return true;
  }

  void _dressUp(Canvas c, Canvas plain) {
    final eid = around.eid;
    final ramadan = around.season == SeasonalEvent.ramadan || around.season == SeasonalEvent.lastTenNights;
    if (ramadan) _tentCloth(c);
    if (eid) _bunting(c, const [_red, _gold, _green, _blue, Color(0xFF8C6A9C)]);
    if (ramadan) {
      _fanous(c, plain, roomAt(9.6, 3.0), 1.15);
      if (around.season == SeasonalEvent.lastTenNights) {
        _fanous(c, plain, roomAt(4.75, 5.95), 0.62);
        _fanous(c, plain, roomAt(1.1, 8.65), 0.62);
      }
    }
    if (ramadan) _iftar(c, roomTable);
    if (around.season == SeasonalEvent.eidFitr) _sweets(c, roomTable);
    if (around.feast.sharing) _forNeighbours(c, roomTable);
    if (eid) _gift(c, roomAt(9.6, 3.1));
    if (around.friday) {
      _burner(c, roomBurner);
      // fresh flowers on the desk
      final at = roomAt(1.75, 1.35, 2.55);
      for (final (dx, dy, col) in const [(-6.0, -17.0, _red), (6.0, -18.0, Color(0xFFE58A9B)), (0.0, -22.0, _gold)]) {
        c.drawLine(at + const Offset(0, -6), at + Offset(dx, dy), strokeP(_leaf, 1.5));
        flower(c, at + Offset(dx, dy), 4, col);
      }
      c.drawPath(_poly([at + const Offset(-4, -10), at + const Offset(4, -10), at + const Offset(5, 0), at + const Offset(-5, 0)]), fillP(_blue));
    }
    if (roomTray(around)) _tray(c, plain, roomAt(9.6, 3.1));
    switch (around.weather) {
      case Weather.winter:
        _reef ? _reefHearth(c, plain, roomAt(4.6, 9.4)) : _heater(c, plain, roomAt(4.6, 9.4));
      case Weather.spring:
        final at = roomAt(4.6, 9.4);
        leaves(c, at + const Offset(0, -9), 0, 0.75);
        for (final (dx, dy, col) in const [(-9.0, -24.0, Color(0xFFE58A9B)), (9.0, -25.0, _gold), (0.0, -30.0, Color(0xFFE58A9B))]) {
          flower(c, at + Offset(dx, dy), 4.2, col);
        }
        c.drawPath(_poly([at + const Offset(-8, -11), at + const Offset(8, -11), at + const Offset(5.5, 2), at + const Offset(-5.5, 2)]), fillP(_blue));
      case Weather.summer: // the fan turns, so it's drawn with what moves
      case Weather.autumn:
        break;
    }
  }

  void _bunting(Canvas c, List<Color> flags) {
    Offset on(double u) => roomAt(0.1 + u * 9.8, 0, 7.75 - math.sin(u * math.pi) * 0.7);
    final rope = Path()..moveTo(on(0).dx, on(0).dy);
    for (var i = 1; i <= 24; i++) {
      rope.lineTo(on(i / 24).dx, on(i / 24).dy);
    }
    c.drawPath(rope, strokeP(_dark, 1.1));
    for (var i = 0; i < 12; i++) {
      final a = on((i + 0.12) / 12), b = on((i + 0.88) / 12);
      c.drawPath(_poly([a, b, Offset.lerp(a, b, 0.5)! + const Offset(0, 15)]), fillP(flags[i % flags.length]));
    }
  }

  /// A big Ramadan lantern standing on the floor.
  void _fanous(Canvas c, Canvas plain, Offset at, double k) {
    Offset p(double x, double y) => at + Offset(x, y) * k;
    glow(plain, p(0, -18), 34 * k, const Color(0xFFFFC24A), 1.3);
    c
      ..drawPath(_poly([p(-10, 0), p(10, 0), p(8, -5), p(-8, -5)]), fillP(_gold))
      ..drawPath(_poly([p(-8, -5), p(8, -5), p(11, -18), p(7, -27), p(-7, -27), p(-11, -18)]), fillP(_red))
      ..drawPath(_poly([p(-3.2, -6.5), p(3.2, -6.5), p(4.6, -17.5), p(3, -25.5), p(-3, -25.5), p(-4.6, -17.5)]), fillP(const Color(0xFFFFE27A)))
      ..drawPath(_poly([p(-8.5, -27), p(8.5, -27), p(0, -37)]), fillP(_gold))
      ..drawCircle(p(0, -40), 3.4 * k, strokeP(_gold, 1.8));
  }

  /// Appliqué cloth along the top of the wall, as Ramadan tents are made of.
  void _tentCloth(Canvas c) {
    const red = Color(0xFFB8413A), blue = Color(0xFF2F4E86);
    Offset p(double x, double z) => roomAt(x, 0.02, z);
    c.drawPath(_alongX(0.02, 0.05, 7.35, 9.95, 7.95), fillP(red));
    for (var i = 0; i < 11; i++) {
      final a = 0.05 + i * 0.9, m = a + 0.45, z = a + 0.9;
      final l = p(a, 7.35), r = p(z, 7.35), low = p(m, 6.55);
      final scallop = Path()
        ..moveTo(l.dx, l.dy)
        ..quadraticBezierTo(l.dx + 1, low.dy - 1, low.dx, low.dy)
        ..quadraticBezierTo(r.dx - 1, low.dy + 3, r.dx, r.dy)
        ..close();
      c
        ..drawPath(scallop, fillP(i.isEven ? blue : _gold))
        ..drawPath(scallop, strokeP(_cream, 1.1))
        ..drawPath(_poly([p(m, 7.85), p(m + 0.24, 7.65), p(m, 7.45), p(m - 0.24, 7.65)]), fillP(i.isEven ? _gold : _cream));
      sparkle(c, p(m, 7.08), 2.6, i.isEven ? _cream : red);
    }
    c.drawLine(p(0.05, 7.35), p(9.95, 7.35), strokeP(_cream, 1.4));
  }

  /// Thirty little lanterns on a board; [RoomLifePainter] lights one for every
  /// day gone by.
  void _calendar(Canvas c) {
    c
      ..drawPath(_alongX(0, 4.85, 3.55, 7.45, 6.35), fillP(_gold))
      ..drawPath(_alongX(0.02, 5.0, 3.7, 7.3, 6.2), fillP(const Color(0xFF27365F)));
    for (var i = 0; i < 30; i++) {
      c.drawOval(Rect.fromCenter(center: roomDay(i), width: 4.6, height: 5.6), fillP(const Color(0xFF55659A)));
    }
  }

  /// New clothes hung up for the morning of Eid.
  void _newClothes(Canvas c) {
    c.drawLine(roomAt(4.95, 0, 6.2), roomAt(7.45, 0, 6.2), strokeP(_dark, 2.6));
    for (final (x, cloth, trim) in const [(5.6, Color(0xFFF7F1E4), _gold), (6.75, Color(0xFF6FA596), _cream)]) {
      final top = roomAt(x, 0, 5.95);
      Offset p(double dx, double dy) => top + Offset(dx, dy + dx * 0.5);
      c
        ..drawArc(Rect.fromCenter(center: top + const Offset(0, -3), width: 5, height: 6), math.pi * 0.9, math.pi * 1.2, false, strokeP(_dark, 1.4))
        ..drawPath(_poly([p(-3, 0), p(3, 0), p(8, 3), p(13, 14), p(8.5, 16), p(6.5, 11), p(8, 32), p(-8, 32), p(-6.5, 11), p(-8.5, 16), p(-13, 14), p(-8, 3)]), fillP(cloth))
        ..drawLine(p(0, 1), p(0, 13), strokeP(trim, 1.6))
        ..drawLine(p(-7.6, 29), p(7.6, 29), strokeP(trim, 1.6));
    }
  }

  /// A low round table to sit round.
  void _low(Canvas c, Offset at) {
    for (final x in const [-15.0, 15.0, 0.0]) {
      c.drawLine(at + Offset(x, x == 0 ? 0 : -4), at + Offset(x, x == 0 ? 9 : 5), strokeP(_dark, 3));
    }
    c
      ..drawOval(Rect.fromCenter(center: at + const Offset(0, -3.5), width: 50, height: 25), fillP(_dark))
      ..drawOval(Rect.fromCenter(center: at + const Offset(0, -6), width: 50, height: 25), fillP(_wood))
      ..drawOval(Rect.fromCenter(center: at + const Offset(0, -6), width: 43, height: 20), strokeP(_gold, 1.2));
  }

  void _dish(Canvas c, Offset at, double w, [Color rim = _cream]) => c
    ..drawOval(Rect.fromCenter(center: at + const Offset(0, 1.2), width: w, height: w * 0.5), fillP(_shade(rim)))
    ..drawOval(Rect.fromCenter(center: at, width: w, height: w * 0.5), fillP(rim));

  /// Laid and covered while the fast is on, and served after it.
  void _iftar(Canvas c, Offset at) {
    _low(c, at);
    final top = at + const Offset(0, -6);
    // dates are ready first
    _dish(c, top + const Offset(-13, 1), 13);
    for (final (x, y) in const [(-16.0, 0.0), (-12.6, 1.4), (-9.8, -0.4), (-14.2, -2.6), (-11.2, -3.0)]) {
      c.drawOval(Rect.fromCenter(center: top + Offset(x, y), width: 4.6, height: 3), fillP(const Color(0xFF7A4427)));
    }
    final juice = around.fasting ? const Color(0xFFF1EBDD) : const Color(0xFFE58B3A);
    for (final x in const [10.0, 16.5]) {
      final g = top + Offset(x, x == 10 ? 4 : 0);
      c.drawPath(_poly([g + const Offset(-2.8, -9), g + const Offset(2.8, -9), g + const Offset(2.2, 0), g + const Offset(-2.2, 0)]), fillP(juice));
    }
    final pot = top + const Offset(0, -2);
    if (around.fasting) {
      c
        ..drawPath(
            Path()
              ..moveTo(pot.dx - 9, pot.dy)
              ..cubicTo(pot.dx - 9, pot.dy - 15, pot.dx + 9, pot.dy - 15, pot.dx + 9, pot.dy)
              ..close(),
            fillP(const Color(0xFFB9C2C8)))
        ..drawCircle(pot + const Offset(0, -12.5), 2, fillP(_gold));
    } else {
      c
        ..drawPath(_poly([pot + const Offset(-9.5, -6), pot + const Offset(9.5, -6), pot + const Offset(6, 2.5), pot + const Offset(-6, 2.5)]), fillP(_red))
        ..drawOval(Rect.fromCenter(center: pot + const Offset(0, -6), width: 19, height: 8), fillP(const Color(0xFFE0A04A)))
        ..drawOval(Rect.fromCenter(center: pot + const Offset(-2, -6), width: 4, height: 2), fillP(_leaf));
    }
  }

  /// What this coach's people bake for the Eid.
  void _sweets(Canvas c, Offset at) {
    _low(c, at);
    final top = at + const Offset(0, -7);
    _dish(c, top, 33);
    final sweet = around.feast.customs?.sweet ?? EidSweet.kahk;
    const dough = Color(0xFFDDAA63), brown = Color(0xFFB9772F), sugar = Color(0xFFFFFDF6);
    if (sweet == EidSweet.dabyaza) {
      c
        ..drawOval(Rect.fromCenter(center: top + const Offset(0, -2), width: 26, height: 12), fillP(const Color(0xFFCB6A2C)))
        ..drawOval(Rect.fromCenter(center: top + const Offset(0, -3), width: 20, height: 8), fillP(const Color(0xFFE28A3E)));
      for (final (x, y, col) in const [(-6.0, -4.0, sugar), (1.0, -1.6, Color(0xFF8DB171)), (6.0, -4.4, sugar), (-1.0, -5.4, brown), (-9.0, -1.6, brown), (9.0, -1.8, Color(0xFF8DB171))]) {
        c.drawOval(Rect.fromCenter(center: top + Offset(x, y), width: 3.8, height: 2.4), fillP(col));
      }
      return;
    }
    for (final (x, y) in const [(-9.0, -1.0), (0.0, 2.0), (9.0, -1.0), (-5.0, -6.0), (5.0, -6.0), (0.0, -10.5)]) {
      final p = top + Offset(x, y);
      switch (sweet) {
        case EidSweet.kahk:
          c
            ..drawOval(Rect.fromCenter(center: p, width: 11, height: 7.4), fillP(dough))
            ..drawOval(Rect.fromCenter(center: p + const Offset(0, -1.3), width: 8.6, height: 4.4), fillP(sugar));
        case EidSweet.maamoul:
          c
            ..drawPath(
                Path()
                  ..moveTo(p.dx - 5.4, p.dy + 2.4)
                  ..quadraticBezierTo(p.dx, p.dy - 10, p.dx + 5.4, p.dy + 2.4)
                  ..close(),
                fillP(dough))
            ..drawLine(p + const Offset(-2.4, 1), p + const Offset(-0.8, -3), strokeP(brown, 0.9))
            ..drawLine(p + const Offset(2.4, 1), p + const Offset(0.8, -3), strokeP(brown, 0.9));
        case EidSweet.makroud:
          c
            ..drawPath(_poly([p + const Offset(-6, 0), p + const Offset(-1.5, -4), p + const Offset(6, -2), p + const Offset(1.5, 2.6)]), fillP(const Color(0xFFD08A35)))
            ..drawLine(p + const Offset(-3, -1.4), p + const Offset(3, 0), strokeP(const Color(0xFF6B3A20), 1.7));
        case EidSweet.gazelleHorn:
          c.drawPath(
              Path()
                ..moveTo(p.dx - 6, p.dy + 2)
                ..quadraticBezierTo(p.dx, p.dy - 9, p.dx + 6, p.dy + 2)
                ..quadraticBezierTo(p.dx, p.dy - 2.4, p.dx - 6, p.dy + 2)
                ..close(),
              fillP(const Color(0xFFEBCB93)));
        case EidSweet.sfenz:
          c
            ..drawOval(Rect.fromCenter(center: p, width: 11, height: 7), fillP(brown))
            ..drawOval(Rect.fromCenter(center: p + const Offset(0, -0.8), width: 7, height: 3.6), fillP(dough));
        case EidSweet.dabyaza:
      }
    }
  }

  /// Covered plates, on their way to the neighbours.
  void _forNeighbours(Canvas c, Offset at) {
    _low(c, at);
    for (final (x, y, cloth) in const [(-12.0, -6.0, _red), (12.0, -6.0, _blue), (0.0, -2.0, _green)]) {
      final p = at + Offset(x, y);
      _dish(c, p, 21);
      c
        ..drawPath(
            Path()
              ..moveTo(p.dx - 8.5, p.dy)
              ..cubicTo(p.dx - 8, p.dy - 11, p.dx + 8, p.dy - 11, p.dx + 8.5, p.dy)
              ..close(),
            fillP(cloth))
        ..drawPath(_poly([p + const Offset(0, -8), p + const Offset(-5, -13), p + const Offset(-1, -14)]), fillP(cloth))
        ..drawPath(_poly([p + const Offset(0, -8), p + const Offset(5, -13), p + const Offset(1, -14)]), fillP(cloth))
        ..drawCircle(p + const Offset(-3.5, -3.5), 1.1, fillP(_cream))
        ..drawCircle(p + const Offset(3, -4.5), 1.1, fillP(_cream));
    }
  }

  void _gift(Canvas c, Offset at) {
    c
      ..drawPath(_poly([at + const Offset(-13, -11), at + const Offset(0, -5), at + const Offset(0, 9), at + const Offset(-13, 3)]), fillP(const Color(0xFF7E8FC4)))
      ..drawPath(_poly([at + const Offset(13, -11), at + const Offset(0, -5), at + const Offset(0, 9), at + const Offset(13, 3)]), fillP(const Color(0xFF6474AE)))
      ..drawPath(_poly([at + const Offset(-13, -11), at + const Offset(0, -17), at + const Offset(13, -11), at + const Offset(0, -5)]), fillP(const Color(0xFFA9B6E2)))
      ..drawLine(at + const Offset(-6.5, -8), at + const Offset(-6.5, 6), strokeP(_gold, 2.6))
      ..drawLine(at + const Offset(6.5, -8), at + const Offset(6.5, 6), strokeP(_gold, 2.6))
      ..drawOval(Rect.fromCenter(center: at + const Offset(-5, -15), width: 9, height: 6), strokeP(_gold, 2.2))
      ..drawOval(Rect.fromCenter(center: at + const Offset(5, -15), width: 9, height: 6), strokeP(_gold, 2.2));
  }

  /// Incense for Friday; its smoke is drawn with what moves.
  void _burner(Canvas c, Offset at) => c
    ..drawPath(_poly([at + const Offset(-7, 0), at + const Offset(7, 0), at + const Offset(3, -7), at + const Offset(-3, -7)]), fillP(_wood))
    ..drawPath(_poly([at + const Offset(-3, -7), at + const Offset(3, -7), at + const Offset(8, -16), at + const Offset(-8, -16)]), fillP(_gold))
    ..drawOval(Rect.fromCenter(center: at + const Offset(0, -16), width: 15, height: 5), fillP(const Color(0xFF4A3A3A)))
    ..drawCircle(at + const Offset(0, -16.5), 1.8, fillP(const Color(0xFFE8703A)));

  /// A little table with a candle, a warm cup and a flower.
  void _tray(Canvas c, Canvas plain, Offset at) {
    final top = at + const Offset(0, -14);
    glow(plain, top + const Offset(-7, -15), 26, const Color(0xFFFFC65A), 1.2);
    for (final x in const [-9.0, 0.0, 9.0]) {
      c.drawLine(top + Offset(x, 0), at + Offset(x * 1.1, x == 0 ? 5 : 2), strokeP(_dark, 2.2));
    }
    c
      ..drawOval(Rect.fromCenter(center: top, width: 31, height: 15), fillP(_wood))
      ..drawPath(_poly([top + const Offset(-10, -10), top + const Offset(-4, -10), top + const Offset(-4, 0), top + const Offset(-10, 0)]), fillP(_cream));
    _cup(c, top + const Offset(5, 3), const Color(0xFFD9858F), 0.95);
    flower(c, top + const Offset(8, -10), 3.6, const Color(0xFFE58A9B));
  }

  void _heater(Canvas c, Canvas plain, Offset at) {
    glow(plain, at + const Offset(0, -10), 30, const Color(0xFFFF9A4A), 1.1);
    c
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(at.dx - 15, at.dy - 24, at.dx + 15, at.dy + 1), const Radius.circular(5)), fillP(const Color(0xFF6B7686)))
      ..drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(at.dx - 11.5, at.dy - 20, at.dx + 11.5, at.dy - 4), const Radius.circular(3)), fillP(const Color(0xFF4A3038)));
    for (final y in const [-16.0, -12.0, -8.0]) {
      c.drawLine(at + Offset(-9, y), at + Offset(9, y), strokeP(const Color(0xFFFF8A3C), 2.2));
    }
    c
      ..drawLine(at + const Offset(-12, 1), at + const Offset(-14, 4), strokeP(_dark, 2.4))
      ..drawLine(at + const Offset(12, 1), at + const Offset(14, 4), strokeP(_dark, 2.4));
  }

  // -------------------------------------------------------------- floor

  void _floorThings(Canvas c) {
    // the round carpet in the middle
    final mid = roomAt(5.1, 4.7);
    if (tile && !halaqa) _tileInRoom(c, (c as CrayonCanvas).plain);
    if (_reef && !halaqa) {
      _reefRound(c, mid);
      _tabliya(c, mid);
    }
    if (!halaqa && !_reef) c
      ..drawOval(_disc(mid, 1.75), fillP(_look == RoomLook.korrasti ? _clay : roomColors(_look).seat))
      ..drawOval(_disc(mid, 1.4), fillP(_cream))
      ..drawOval(_disc(mid, 1.05), fillP(_tint(_gold)));
    for (var i = 0; !halaqa && !_reef && i < 8; i++) {
      final a = i * math.pi / 4;
      c.drawCircle(mid + Offset(math.cos(a) * 29.5, math.sin(a) * 15), 1.8, fillP(_green));
    }
    // the prayer rug, facing the niche
    c
      ..drawPath(_flat(0.7, 6.1, 4.3, 8.3), fillP(roomColors(_look).rug))
      ..drawPath(_flat(0.95, 6.35, 4.05, 8.05), strokeP(_gold, 1.6))
      ..drawPath(
          Path()
            ..moveTo(roomAt(3.8, 6.6).dx, roomAt(3.8, 6.6).dy)
            ..lineTo(roomAt(2.2, 6.6).dx, roomAt(2.2, 6.6).dy)
            ..quadraticBezierTo(roomAt(1.5, 6.7).dx, roomAt(1.5, 6.7).dy, roomAt(1.2, 7.2).dx, roomAt(1.2, 7.2).dy)
            ..quadraticBezierTo(roomAt(1.5, 7.7).dx, roomAt(1.5, 7.7).dy, roomAt(2.2, 7.8).dx, roomAt(2.2, 7.8).dy)
            ..lineTo(roomAt(3.8, 7.8).dx, roomAt(3.8, 7.8).dy)
            ..close(),
          fillP(roomColors(_look).rugLight));
    for (var y = 6.2; y < 8.3; y += 0.24) {
      c.drawLine(roomAt(4.3, y), roomAt(4.55, y), strokeP(_cream, 1.5));
      c.drawLine(roomAt(0.7, y), roomAt(0.45, y), strokeP(_cream, 1.5));
    }
    if (halaqa) return;
    _sport(c);
    // a cushion to read on, and the mushaf on its stand
    final seat = roomAt(2.45, 4.45);
    c
      ..drawOval(_disc(seat + const Offset(0, 3), 1.05), fillP(_shade(_reef ? _kilim : _blue)))
      ..drawOval(_disc(seat, 1.05), fillP(_reef ? _kilim : _blue))
      ..drawOval(_disc(seat, 0.75), strokeP(_reef ? _gold : _cream, 1.2));
    if (_reef) countryRose((c as CrayonCanvas).plain, seat, 5, _cream);
    final s = roomAt(1.55, 5.55);
    c
      ..drawLine(s + const Offset(-9, 1), s + const Offset(8, -11), strokeP(_dark, 3))
      ..drawLine(s + const Offset(9, 1), s + const Offset(-8, -11), strokeP(_dark, 3));
    for (final side in const [-1.0, 1.0]) {
      Path leaf(double by) => Path()
        ..moveTo(s.dx, s.dy - 9 - by)
        ..quadraticBezierTo(s.dx + side * 7, s.dy - 16 - by, s.dx + side * 14, s.dy - 14 - by)
        ..lineTo(s.dx + side * 13, s.dy - 5 - by)
        ..quadraticBezierTo(s.dx + side * 7, s.dy - 7 - by, s.dx, s.dy - 1 - by)
        ..close();
      c
        ..drawPath(leaf(-1.6), fillP(_green))
        ..drawPath(leaf(0), fillP(_cream))
        ..drawLine(s + Offset(side * 4, -9), s + Offset(side * 10.5, -11.4), strokeP(reading > 0 ? _gold : _dark, 0.9));
    }
  }

  /// The pot where the walls end, and the cat's cushion. The plant moves.
  void _corner(Canvas c) {
    final at = roomAt(0.75, 9.3);
    if (_reef) {
      // an old tin
      c
        ..drawPath(_poly([at + const Offset(-9.5, -16), at + const Offset(9.5, -16), at + const Offset(8.5, 2), at + const Offset(-8.5, 2)]), fillP(_kilim))
        ..drawPath(_poly([at + const Offset(-9.2, -12), at + const Offset(9.2, -12), at + const Offset(8.8, -4), at + const Offset(-8.8, -4)]), fillP(_gold));
    } else {
      c
        ..drawPath(_poly([at + const Offset(-10, -16), at + const Offset(10, -16), at + const Offset(7, 2), at + const Offset(-7, 2)]), fillP(_clay))
        ..drawLine(at + const Offset(-9, -11), at + const Offset(9, -11), strokeP(_cream, 1.4));
    }
    // the cat's cushion
    final cat = roomAt(9.0, 4.4);
    c
      ..drawOval(_disc(cat + const Offset(0, 3), 0.95), fillP(_shade(_reef ? _straw : _gold)))
      ..drawOval(_disc(cat, 0.95), fillP(_reef ? _straw : _tint(_gold, 0.15)));
    if (_reef) c.drawOval(_disc(cat, 0.74), strokeP(const Color(0xFFA57C3C), 1.1));
  }

  /// The light of the hour over everything: sun through the window by day,
  /// evening blue and warm lamps after it.
  void _dusk(Canvas plain) {
    final all = _reef ? _poly(_reefEdge) : _poly([roomAt(0, 10, -0.6), roomAt(0, 10, _wallHeight), roomAt(0, 0, _wallHeight), roomAt(10, 0, _wallHeight), roomAt(10, 0, -0.6), roomAt(10, 10, -0.6)]);
    if (light.sun case final double u) {
      final lean = (0.5 - u) * 3;
      for (var i = 0; i < 2; i++) {
        final x = 1.6 + i * 1.4;
        plain.drawPath(
            _poly([roomAt(x, 2.2), roomAt(x + 1.2, 2.2), roomAt(x + 1.2 + lean, 5.8), roomAt(x + lean, 5.8)]),
            Paint()
              ..color = const Color(0x4DFFF0A8)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 1.5));
      }
    }
    if (light.stars < 0.02) return;
    plain.drawPath(
        all,
        Paint()
          ..blendMode = clear ? BlendMode.modulate : BlendMode.multiply // the same, but nothing is laid on clear glass
          ..color = _mix(Colors.white, const Color(0xFFB4B2D6), light.stars));
    final lamp = roomAt(1.15, 0.8, 2.55) + const Offset(10, -22);
    plain
      ..save()
      ..clipPath(all);
    glow(plain, lamp, 84, const Color(0xFFFFC65A), 1.9 * light.stars);
    glow(plain, roomAt(8.8, 1.2, 1.5), 78, const Color(0xFFFFB45A), 1.0 * light.stars);
    plain.restore();
  }

  @override
  bool shouldRepaint(RoomPainter old) =>
      old.around != around || old.hour != hour || old.minute != minute || old.water != water || old.work != work || old.reading != reading || old.garden != garden || old.own != own || old.radio != radio || old.laptopOut != laptopOut || old.halaqa != halaqa || old.tile != tile || old.clear != clear || old.hands != hands;
}

/// The hands of the room's clock, over a [RoomPainter] drawn without them.
/// Nothing in the room, on any day, hangs in front of them.
class RoomHands extends CustomPainter {
  final int hour, minute;
  final double night; // the room's dusk falls on them too
  const RoomHands(this.hour, this.minute, {this.night = 0});

  static final _at = roomAt(8.85, 0, 5.2);
  static Offset _on(double a, double r) => _at + Offset(math.sin(a) * r * 0.9, -math.cos(a) * r + math.sin(a) * r * 0.46);

  static void _draw(Canvas c, int hour, int minute, Color Function(Color) seen) => c
    ..drawLine(_at, _on((hour % 12 + minute / 60) * math.pi / 6, 6.5), strokeP(seen(const Color(0xFF3B2A22)), 2.2))
    ..drawLine(_at, _on(minute * math.pi / 30, 10), strokeP(seen(_red), 1.6));

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / roomSize.width);
    final dusk = night < 0.02 ? Colors.white : _mix(Colors.white, const Color(0xFFB4B2D6), night);
    _draw(CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), hour, minute,
        (v) => Color.from(alpha: v.a, red: v.r * dusk.r, green: v.g * dusk.g, blue: v.b * dusk.b));
    canvas.restore();
  }

  @override
  bool shouldRepaint(RoomHands old) => old.hour != hour || old.minute != minute || old.night != night;
}

/// What's outside the room's window, by itself and a little larger than the
/// glass, so it can be seen to lie further off.
class RoomWindowView extends CustomPainter {
  final Ambience around;
  final GardenGlimpse? garden;
  const RoomWindowView({required this.around, this.garden});

  static final _glass = _alongX(0, 1.1, 3.7, 4.1, 7.0);

  /// Where it stands behind the room.
  static final place = _glass.getBounds().inflate(1);

  @override
  void paint(Canvas plain, Size size) {
    final c = CrayonCanvas(plain, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: 0), mid = _glass.getBounds().center;
    plain
      ..translate(-place.left, -place.top)
      ..translate(mid.dx, mid.dy)
      ..scale(1.16)
      ..translate(-mid.dx, -mid.dy);
    RoomPainter(around: around, hour: 0, minute: 0, garden: garden)._view(c, plain, _glass);
    if (around.light.stars < 0.02) return;
    plain.drawRect(_glass.getBounds().inflate(20), Paint()
      ..blendMode = BlendMode.modulate
      ..color = _mix(Colors.white, const Color(0xFFB4B2D6), around.light.stars));
  }

  @override
  bool shouldRepaint(RoomWindowView old) => old.around != around || old.garden != garden;
}

final roomCat = roomAt(9.0, 4.4);

/// The window's glass, above the desk.
final roomWindow = Rect.fromPoints(roomAt(1.1, 0, 7.0), roomAt(4.1, 0, 4.1));

/// What shows of it between the curtains, from the top left round.
final roomGlass = [roomAt(1.5, 0, 6.9), roomAt(3.7, 0, 6.9), roomAt(3.7, 0, 3.9), roomAt(1.5, 0, 3.9)];

/// Quiet days have a little table by the seat, unless a feast already put
/// something there.
bool roomTray(Ambience d) => d.resting && !const [SeasonalEvent.ramadan, SeasonalEvent.lastTenNights, SeasonalEvent.eidFitr, SeasonalEvent.eidAdha].contains(d.season);

/// Where the season's low table stands, and the sheep.
final roomTable = roomAt(7.5, 4.7), roomSheep = roomAt(9.0, 6.7);

/// One of the thirty lanterns of Ramadan, from the right as Arabic reads.
Offset roomDay(int i) => roomAt(7.08 - (i % 6) * 0.37, 0.02, 5.9 - (i ~/ 6) * 0.48);

/// How the sheep is, at [frame] pages: mostly eating, and hopping about when
/// it has just been stroked.
SheepPainter roomSheepPainter(Ambience around, int frame, {double? loved}) => SheepPainter(
      at: roomSheep,
      growth: around.feast.sheep ?? 0,
      t: frame / 10 * around.pace,
      mood: loved != null && !around.resting ? SheepMood.hopping : SheepMood.chewing,
      ribbon: around.feast.dressed,
      henna: around.feast.dressed && (around.feast.customs?.henna ?? false),
      kohl: around.feast.dressed && (around.feast.customs?.kohl ?? false),
      loved: loved,
      width: roomSize.width,
    );

/// Covers the part of the moon that isn't lit on [day] of the Hijri month:
/// it fills from the right until the middle of the month, then empties.
void moonShade(Canvas c, Offset at, double r, int day, Color sky) {
  if (day == 0) {
    c.drawCircle(at + Offset(r * 0.5, -r * 0.31), r * 0.875, Paint()..color = sky);
    return;
  }
  // 0 at the new moon, 1 when full, 2 at the next new moon
  final phase = ((day / 14.75).clamp(0.12, 1.88)).toDouble(), lit = phase <= 1 ? phase : 2 - phase;
  if (lit > 0.96) return;
  final s = phase <= 1 ? -1.0 : 1.0, box = Rect.fromCircle(center: at, radius: r + 0.6), bulge = (1 - 2 * lit) * (r + 0.6);
  // the dark half, and as much of the bright one as is still to come
  final half = Path()
    ..moveTo(at.dx, box.top)
    ..arcTo(box, -math.pi / 2, s * math.pi, false)
    ..close();
  final edge = Path()..addOval(Rect.fromCenter(center: at, width: bulge.abs() * 2, height: box.height));
  c.drawPath(Path.combine(bulge >= 0 ? PathOperation.union : PathOperation.difference, half, edge), Paint()..color = sky);
}

/// Where Friday's incense stands.
final roomBurner = roomAt(4.75, 5.95);

void flower(Canvas c, Offset at, double r, Color color) {
  for (var i = 0; i < 5; i++) {
    c.drawCircle(at + Offset.fromDirection(i * math.pi * 0.4 - math.pi / 2, r * 0.75), r * 0.62, fillP(color));
  }
  c.drawCircle(at, r * 0.45, fillP(color == _gold ? _red : _gold));
}

/// A bush of broad leaves from one point, [sway] radians to the side.
void leaves(Canvas c, Offset at, double sway, [double k = 1]) {
  for (final i in const [-3, 3, -2, 2, -1, 1, 0]) {
    final a = i * 0.4 + sway, long = (24 - i.abs() * 2.2) * k;
    final tip = at + Offset(math.sin(a) * long, -math.cos(a) * long), side = Offset(math.cos(a), math.sin(a)) * 5.2 * k, half = Offset.lerp(at, tip, 0.55)!;
    c
      ..drawPath(
          Path()
            ..moveTo(at.dx, at.dy)
            ..quadraticBezierTo((half + side).dx, (half + side).dy, tip.dx, tip.dy)
            ..quadraticBezierTo((half - side).dx, (half - side).dy, at.dx, at.dy)
            ..close(),
          fillP(i.isEven ? _leaf : const Color(0xFF8DB171)))
      ..drawLine(at, Offset.lerp(at, tip, 0.8)!, strokeP(const Color(0xFF45683F), 0.7));
  }
}

/// What moves in the room by itself: the lanterns, the kettle's steam and the
/// cat.
class RoomLifePainter extends CustomPainter {
  final List<bool> lanterns; // Fajr first
  final int frame;
  final double? petted; // 0 to 1 after the cat was stroked
  final Ambience around;

  /// Whether to draw the sheep here; a page that puts someone behind it draws
  /// it by itself, with [roomSheepPainter].
  final bool sheep;
  final int grown; // the plant by the door, 0 to 4
  final RoomOwn? own; // for the season's jar, and where it stands
  final bool radio; // it's there, and plays
  const RoomLifePainter({this.radio = false, this.own, this.grown = 2, required this.around, required this.lanterns, required this.frame, this.petted, this.sheep = true});

  double get night => around.light.stars;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / roomSize.width);
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFFBF2), ink: const Color(0xFF3B2A22), hand: (frame ~/ 2) % 3);
    final t = frame / 10 * around.pace;
    leaves(c, roomAt(0.6, 2.3, 4.9), math.sin(t * 0.8) * 0.05);
    final pot = roomAt(0.75, 9.3) + const Offset(0, -13);
    leaves(c, pot, math.sin(t * 0.7 + 1) * 0.06, const [0.7, 1.1, 1.5, 1.9, 2.2][grown]);
    if (grown > 3) {
      for (final (dx, dy) in const [(-11.0, -25.0), (12.0, -28.0), (1.0, -38.0)]) {
        flower(c, pot + Offset(dx + math.sin(t * 0.7 + 1) * 1.5, dy), 4, const Color(0xFFE58A9B));
      }
    }
    if (radio) {
      // heard for a while, and then quiet
      final on = t % 13 - 8, from = roomAt(0.35, 4.4, 5.35) - const Offset(-2, 7);
      for (var i = 0; on > 0 && i < 2; i++) {
        final a = math.sin(((on - i * 0.5) / 4).clamp(0.0, 1.0) * math.pi) * (0.55 + math.sin(t * 4 - i * 1.6) * 0.25);
        if (a > 0.02) canvas.drawArc(Rect.fromCircle(center: from, radius: 11 + i * 4.5), math.pi * 0.7, 0.95, false, strokeP(const Color(0xFFB4463A).withValues(alpha: a), 1.6)..strokeCap = StrokeCap.round);
      }
    }
    if (around.season == SeasonalEvent.eidFitr) _balloons(c, t);
    if (around.weather == Weather.summer) _fan(c, roomAt(4.6, 9.4), t);
    if (roomTray(around)) {
      final flame = roomAt(9.6, 3.1) + const Offset(-7, -28);
      canvas.drawPath(
          Path()
            ..moveTo(flame.dx - 2.2, flame.dy + 3)
            ..quadraticBezierTo(flame.dx - 3, flame.dy - 1, flame.dx + math.sin(t * 6) * 1.2, flame.dy - 6 - math.sin(t * 9).abs())
            ..quadraticBezierTo(flame.dx + 3, flame.dy - 1, flame.dx + 2.2, flame.dy + 3)
            ..close(),
          fillP(const Color(0xFFFFB53A)));
    }
    if (own?.season case final s?) seasonGlow(canvas, roomSeasonJar(around, own), _jarK, s, night, t);
    for (var i = 0; i < lanterns.length; i++) {
      // Fajr hangs nearest the reader's right, where Arabic starts
      _lantern(canvas, c, roomLantern(i), lanterns[i] || around.resting, t + i, around.resting && !lanterns[i] ? 0.45 : 1);
    }
    void smoke(Offset from, double high, Color color) {
      for (var i = 0; i < 2; i++) {
        final p = (t / 2.4 + i / 2) % 1;
        final at = from + Offset(math.sin(p * 6 + i) * 2, -p * high);
        canvas.drawPath(
            Path()
              ..moveTo(at.dx, at.dy)
              ..quadraticBezierTo(at.dx + 3.5, at.dy - 3, at.dx, at.dy - 6),
            strokeP(color.withValues(alpha: 0.85 * math.sin(p * math.pi)), 1.8));
      }
    }

    if (!around.fasting) smoke(_kettleAt(around.look) + (around.look == RoomLook.reef ? const Offset(3, -19) : const Offset(-15, -14)), 17, Colors.white);
    if (around.friday) smoke(roomBurner + const Offset(0, -19), 26, const Color(0xFF9A93A6));
    if (around.feast.ramadan) {
      _days(canvas, t);
      if (!around.fasting) smoke(roomTable + const Offset(-2, -15), 14, Colors.white);
    }
    _cat(c, roomCat, t);
    canvas.restore();
    if (sheep && around.feast.sheep != null) roomSheepPainter(around, frame).paint(canvas, size);
  }

  /// A light for every day gone by, and today's coming on.
  void _days(Canvas plain, double t) {
    final lit = around.feast.lamps;
    for (var i = 0; i <= lit && i < 30; i++) {
      final at = roomDay(i), today = i == lit, on = today ? 0.45 + math.sin(t * 2.4) * 0.35 : 0.9 + math.sin(t * 1.7 + i * 2.1) * 0.1;
      glow(plain, at, today ? 9 : 6, const Color(0xFFFFC24A), on);
      plain.drawOval(Rect.fromCenter(center: at, width: 4.8, height: 5.8), Paint()..color = const Color(0xFFFFDD7A).withValues(alpha: on.clamp(0.0, 1.0)));
    }
  }

  void _balloons(Canvas c, double t) {
    final knot = roomAt(7.55, 0.1, 2.8);
    for (final (i, (dx, dy, col)) in const [(-6.0, -46.0, _red), (9.0, -52.0, _gold), (1.0, -64.0, _green)].indexed) {
      final at = knot + Offset(dx + math.sin(t * 0.8 + i) * 2.4, dy + math.sin(t * 1.1 + i * 2) * 1.8);
      c
        ..drawPath(
            Path()
              ..moveTo(at.dx, at.dy + 11)
              ..quadraticBezierTo(at.dx - 2, (at.dy + knot.dy) / 2 + 8, knot.dx, knot.dy),
            strokeP(_dark, 0.9))
        ..drawOval(Rect.fromCenter(center: at, width: 18, height: 22), fillP(col))
        ..drawArc(Rect.fromCenter(center: at + const Offset(-1.5, -1), width: 10, height: 14), math.pi, 1.1, false, strokeP(_cream, 1.5));
    }
  }

  void _fan(Canvas c, Offset at, double t) {
    final hub = at + const Offset(0, -23);
    c
      ..drawOval(Rect.fromCenter(center: at, width: 19, height: 8), fillP(_blue))
      ..drawLine(at + const Offset(0, -2), hub, strokeP(const Color(0xFF6B7686), 3))
      ..drawCircle(hub, 13.5, fillP(const Color(0xFFE3EEF2)));
    for (var i = 0; i < 3; i++) {
      final a = i * math.pi * 2 / 3 + t * 7;
      c.drawOval(Rect.fromCenter(center: hub + Offset.fromDirection(a, 6.4), width: 9.5, height: 8), fillP(_blue));
    }
    c
      ..drawCircle(hub, 13.5, strokeP(const Color(0xFF6B7686), 1.5))
      ..drawCircle(hub, 2.4, fillP(_red));
  }

  void _lantern(Canvas plain, Canvas c, Offset at, bool on, double t, double strength) {
    plain
      ..save()
      ..translate(at.dx, at.dy)
      ..rotate(math.sin(t * 1.2) * 0.06);
    const heart = Offset(0, 14);
    if (on) glow(plain, heart, 22, const Color(0xFFFFC24A), (1.2 + night * 0.9 + math.sin(t * 5) * 0.1) * strength);
    c
      ..drawLine(Offset.zero, const Offset(0, 5), strokeP(_dark, 1.3))
      ..drawPath(_poly(const [Offset(-2.5, 5), Offset(2.5, 5), Offset(7, 10), Offset(5, 22), Offset(-5, 22), Offset(-7, 10)]), fillP(_gold))
      ..drawPath(_poly(const [Offset(-1.6, 8), Offset(1.6, 8), Offset(4, 11), Offset(3, 19), Offset(-3, 19), Offset(-4, 11)]), fillP(on ? const Color(0xFFFFEE9E) : const Color(0xFF8D8A96)))
      ..drawLine(const Offset(-6, 23), const Offset(6, 23), strokeP(_dark, 2));
    plain.restore();
  }

  /// Curled up asleep, breathing.
  void _cat(Canvas c, Offset at, double t) {
    const fur = Color(0xFFE0934F), stripe = Color(0xFFA85F2E);
    final awake = petted != null;
    final up = math.sin(t * (awake ? 6 : 1.5)) * 0.9, tail = math.sin(t * (awake ? 5 : 0.9)) * (awake ? 5 : 2);
    c
      ..drawPath(
          Path()
            ..moveTo(at.dx - 17, at.dy)
            ..cubicTo(at.dx - 18, at.dy - 14 - up, at.dx + 2, at.dy - 18 - up, at.dx + 13, at.dy - 9 - up * 0.5)
            ..cubicTo(at.dx + 21, at.dy - 2, at.dx + 13, at.dy + 5, at.dx, at.dy + 5)
            ..cubicTo(at.dx - 10, at.dy + 5, at.dx - 17, at.dy + 4, at.dx - 17, at.dy)
            ..close(),
          fillP(fur));
    for (var i = 0; i < 3; i++) {
      c.drawLine(at + Offset(-1.0 + i * 5, -14 + i * 1.4 - up), at + Offset(1.0 + i * 5, -8.5 + i * 1.4 - up), strokeP(stripe, 1.8));
    }
    c.drawPath(
        Path()
          ..moveTo(at.dx + 15, at.dy + 1)
          ..quadraticBezierTo(at.dx + 10, at.dy + 9, at.dx - 3, at.dy + 5 + tail * 0.5),
        strokeP(stripe, 4.4));
    final h = at + Offset(-12, (awake ? -10 : -5) - up * 0.4);
    c
      ..drawPath(_poly([h + const Offset(-8, -3), h + const Offset(-7, -11), h + const Offset(-1.5, -7)]), fillP(fur))
      ..drawPath(_poly([h + const Offset(8, -3), h + const Offset(6.5, -11), h + const Offset(1.5, -7)]), fillP(fur))
      ..drawOval(Rect.fromCenter(center: h, width: 18, height: 15), fillP(_tint(fur, 0.12)));
    if (petted case final double p) {
      for (var i = 0; i < 3; i++) {
        final u = ((p - i * 0.18) * 1.6).clamp(0.0, 1.0);
        if (u > 0 && u < 1) heartMark(c, h + Offset(-6.0 + i * 7 + math.sin(u * 6 + i) * 2, -12 - u * 22), 3 + u, const Color(0xFFE8787C).withValues(alpha: math.sin(u * math.pi)));
      }
    }
    for (final side in const [-1.0, 1.0]) {
      c.drawArc(Rect.fromCenter(center: h + Offset(side * 3.8, -0.5), width: 4.4, height: 3.6), 0.2, math.pi - 0.4, false, strokeP(const Color(0xFF4A2E1E), 1.1));
    }
    c.drawCircle(h + const Offset(0, 2.4), 1.1, fillP(const Color(0xFFC05B5B)));
  }

  @override
  bool shouldRepaint(RoomLifePainter old) => old.frame != frame || old.petted != petted || old.around != around || old.lanterns != lanterns || old.sheep != sheep || old.own != own;
}

/// Where the kettle stands on the counter.
Offset _kettleAt(RoomLook look) => look == RoomLook.reef ? roomAt(6.55, 1.2, 2.75) : roomAt(5.55, 0.65, 2.75);
