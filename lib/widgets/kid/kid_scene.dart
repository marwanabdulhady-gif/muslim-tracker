import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show SemanticsProperties;

import '../../data/docs/kid_room.dart';
import '../../data/docs/season_jar.dart' show RoomSeason;
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/doodle.dart';
import '../../logic/kid_age.dart';
import '../illustrations/base.dart';
import '../illustrations/coach.dart';
import '../illustrations/room.dart' show ideasJar, roomAt, seasonBit, seasonJar;
import 'kid_room_art.dart';

/// What can be touched in the room.
enum KidPlace { boy, girl, coach, kid, toy, teddy, lantern, bowl, mushaf, stories, bag, basket, basin, table, box, jar, seasonJar, timetable, wall, bed, tent, rug, tree }

typedef KidTouch = ({KidPlace place, int at}); // which lantern, toy or drawing

/// Where people stand for each thing they do.
final homeCoach = roomAt(5.6, 7.0), homeKid = roomAt(7.5, 6.3);
final prayCoach = roomAt(6.95, 10.15), prayKid = roomAt(6.95, 8.3);
final readCoach = roomAt(5.0, 7.4), readKid = roomAt(7.2, 5.9);
final bedCoach = roomAt(4.9, 4.4), bedKid = roomAt(6.9, 3.7);
final washCoach = roomAt(3.0, 8.3), washKid = roomAt(3.4, 10.6);
final planCoach = roomAt(7.6, 4.0), planKid = roomAt(9.6, 4.4);
final deskCoach = roomAt(12.4, 2.2), deskKid = roomAt(10.2, 2.6);
final gymCoach = roomAt(5.5, 7.4), gymKid = roomAt(7.9, 6.0);
final wallCoach = roomAt(2.6, 8.6), wallKid = roomAt(3.4, 11.2);
final _hides = [(roomAt(1.6, 5.0), roomAt(0.95, 5.6)), (roomAt(11.3, 6.3), roomAt(11.3, 6.6))];

/// One person: what they do, where, and since when.
class KidActor {
  CoachMood mood = CoachMood.calm;
  Offset at;
  Offset? _from;
  double since = 0, _walked = 0;
  bool? sits;
  double slope = 0;
  (CoachMood, bool?, double)? _then;
  KidActor(this.at);

  static const _pace = 58.0; // units in a second

  bool get walking => _from != null;

  /// Where they are at [t].
  Offset place(double t) => _from == null ? at : Offset.lerp(_from, at, ez(t, since, since + _walked))!;

  void act(CoachMood to, double t, {Offset? go, bool? sits, double slope = 0, bool still = false}) {
    final from = place(t), far = go == null ? 0.0 : (go - from).distance;
    at = go ?? from;
    if (still || far < 3) {
      _from = null;
      _then = null;
      _be(to, t, sits, slope);
      return;
    }
    _from = from;
    _then = (to, sits, slope);
    _walked = math.max(0.7, far / _pace);
    _be(CoachMood.walk, t);
  }

  void _be(CoachMood mood, double t, [bool? sits, double slope = 0]) {
    this.mood = mood;
    this.sits = sits;
    this.slope = slope;
    since = t;
  }

  void step(double t) {
    if (_from == null || t < since + _walked) return;
    _from = null;
    final (mood, sits, slope) = _then!;
    _be(mood, since + _walked, sits, slope);
  }
}

/// The room as it is right now: who is where, what is on the go, and where the
/// eye rests. Its clock runs with the flip book.
class KidStage extends ChangeNotifier {
  double t = 0;

  /// Nothing moves: what is asked for is simply so.
  bool still = false;

  final coach = KidActor(homeCoach), kid = KidActor(homeKid);
  final _due = <(double, VoidCallback)>[];
  final _since = <String, double>{};
  String? doing; // the deed's name while it's being done
  int hiding = -1; // where the coach hid
  bool asking = false; // whose room it is
  KidTouch? glows;
  Offset? _touch;
  Offset? _starFrom;

  // the toys that are still on the floor
  static const toys = [(Toy.ball, 8.63, 11.57), (Toy.red, 8.78, 10.08), (Toy.car, 7.15, 12.15), (Toy.blue, 10.6, 10.1), (Toy.yellow, 6.6, 10.6)];
  final put = <int, double>{};

  // the eye
  Offset _eye = middle, _eyeFrom = middle;
  static const middle = Offset(182, 184);
  double _eyeAt = -9;
  double zoom = 2;
  Size view = Size.zero;

  /// How far down the page is covered, so that the eye keeps clear of it.
  double covered = 0;

  void tick() {
    t += 1 / 30;
    coach.step(t);
    kid.step(t);
    for (final d in [..._due]) {
      if (t >= d.$1 && _due.remove(d)) d.$2();
    }
    notifyListeners();
  }

  void touched() => notifyListeners();

  /// Runs [f] in [seconds], or now when nothing moves.
  void later(double seconds, VoidCallback f) => still ? f() : _due.add((t + seconds, f));

  void drop() => _due.clear();

  /// Something that happens once, such as the fish's jump: how far along it is
  /// after [from] seconds and for [long].
  void start(String what) => _since[what] = still ? t - 99 : t;
  void end(String what) => _since.remove(what);
  bool on(String what) => _since.containsKey(what);
  double at(String what, double from, double long, [Curve curve = Curves.easeInOut]) => _since[what] == null ? 0 : ez(t - _since[what]!, from, from + long, curve);

  void both(CoachMood c, CoachMood k, {Offset? coachTo, Offset? kidTo, bool? sits, bool? kidSits, double slope = 0}) {
    coach.act(c, t, go: coachTo, sits: sits, slope: slope, still: still);
    kid.act(k, t, go: kidTo, sits: kidSits ?? sits, slope: slope, still: still);
  }

  void home() => both(CoachMood.calm, CoachMood.calm, coachTo: homeCoach, kidTo: homeKid);

  void hide(int where) {
    hiding = where;
    final (a, b) = _hides[where];
    coach.act(CoachMood.hush, t, go: a, sits: true, still: true);
    later(0.1, () => coach.at = b);
  }

  void found() {
    hiding = -1;
    coach.act(CoachMood.laugh, t, still: true, go: homeCoach);
  }

  bool tidied(int toy) => put.containsKey(toy);

  // -------------------------------------------------------------- the eye

  void fit(Size size, double covered) {
    view = size;
    this.covered = covered;
    zoom = math.max(size.height / 442, size.width / (layerBox.width - 6));
  }

  Offset get _middle => Offset(view.width / 2, (view.height - covered) / 2 + view.height * 0.03);

  Offset _kept(Offset e) {
    final m = _middle;
    double hold(double v, double from, double to) => from > to ? (from + to) / 2 : v.clamp(from, to);
    return Offset(hold(e.dx, layerBox.left + m.dx / zoom, layerBox.right - (view.width - m.dx) / zoom), hold(e.dy, layerBox.top + m.dy / zoom, layerBox.bottom - (view.height - covered - m.dy) / zoom));
  }

  Offset get eye => _kept(Offset.lerp(_eyeFrom, _eye, ez(t, _eyeAt, _eyeAt + 1.3, Curves.easeInOutCubic))!);

  void look(Offset at) {
    _eyeFrom = eye;
    _eye = at;
    _eyeAt = still ? t - 9 : t;
    if (still) notifyListeners();
  }

  void drag(Offset by) {
    _eye = _eyeFrom = _kept(eye - by / zoom);
    _eyeAt = -9;
    notifyListeners();
  }

  Offset toRoom(Offset p) => (p - _middle) / zoom + eye;
  Offset toView(Offset p) => (p - eye) * zoom + _middle;

  /// A new star comes from [from].
  void newStar(Offset from) {
    _starFrom = from;
    start('star');
  }

  void ring(Offset at) {
    _touch = at;
    start('touch');
  }
}

/// What the room shows of the child's day and of their own things.
@immutable
class KidRoomShows {
  final Ambience around;
  final List<KidRow> rows;
  final int today; // which row is today, or -1
  final bool ar, girl, plaits;
  final KidAge? age; // null: as it was before anyone said
  final bool tree; // the family's picture hangs on the wall
  final CoachLook look;
  final CoachLook? mine; // how the child dressed themselves
  final List<bool> lit;
  final int due; // the lantern whose time it is, or -1
  final int glasses, stars;
  final bool bedMade, tidy, packed;
  final String surah;
  final List<String> stories;
  final int ideas; // the papers in the house's jar
  final RoomSeason? season; // the one they save up in
  final List<Drawing> hangs;
  final Map<String, ui.Image> photos;
  const KidRoomShows({
    required this.around,
    required this.rows,
    required this.today,
    required this.ar,
    required this.girl,
    this.plaits = false,
    this.age,
    this.tree = false,
    this.mine, required this.look,
    required this.lit,
    required this.due,
    required this.glasses,
    required this.stars,
    required this.bedMade,
    required this.tidy,
    required this.packed,
    required this.surah,
    required this.stories,
    required this.ideas,
    this.season,
    required this.hangs,
    required this.photos,
  });

  /// Too old for toys on the floor and a teddy on the pillow.
  bool get older => age == KidAge.big || age == KidAge.teen;

  String get _backKey => '${around.look.name} ${(around.light.stars * 8).round()} ${around.light.skyTop.toARGB32() >> 2} ${((around.light.sun ?? -1) * 12).round()} $ar ${[for (final (n, d) in rows) '$n${d.toJson()}']}';
}

/// What stands still, painted once and kept.
class KidStills {
  final _kept = <String, (String, ui.Image, Rect)>{};

  void put(Canvas canvas, String what, String key, Rect box, double dots, void Function(Canvas) draw) {
    final had = _kept[what], full = '$key ${dots.toStringAsFixed(2)}';
    if (had == null || had.$1 != full) {
      had?.$2.dispose();
      final r = ui.PictureRecorder(), c = Canvas(r)
        ..scale(dots)
        ..translate(-box.left, -box.top);
      draw(c);
      final picture = r.endRecording();
      _kept[what] = (full, picture.toImageSync((box.width * dots).ceil(), (box.height * dots).ceil()), box);
      picture.dispose();
    }
    final (_, i, at) = _kept[what]!;
    canvas.drawImageRect(i, Rect.fromLTWH(0, 0, at.width * dots, at.height * dots), at, Paint()..filterQuality = FilterQuality.medium);
  }

  void dispose() {
    for (final k in _kept.values) {
      k.$2.dispose();
    }
    _kept.clear();
  }
}

// the floor goes on a little below, for a page with nothing laid over its foot
final _backBox = Rect.fromLTRB(layerBox.left, layerBox.top, layerBox.right, layerBox.bottom + 110);
final _tentBox = Rect.fromLTRB(roomAt(0.5, 6).dx - 8, roomAt(2.2, 4.3, 7.4).dy - 32, roomAt(3.9, 2.6).dx + 14, roomAt(3.9, 6).dy + 8);
final _tableBox = Rect.fromCenter(center: tableAt + const Offset(0, -8), width: 74, height: 56);
final _boxBox = Rect.fromLTRB(roomAt(10.4, 8.9).dx - 6, roomAt(10.4, 7.1, 2.9).dy - 8, roomAt(12.5, 7.4).dx + 6, roomAt(12.5, 8.9).dy + 8);

class KidRoomPainter extends CustomPainter {
  final KidStage s;
  final KidRoomShows shows;
  final KidStills stills;
  final double dots; // of the screen
  final String Function(KidTouch) name;
  final void Function(KidTouch) onTouch;
  KidRoomPainter(this.s, this.shows, this.stills, this.dots, {required this.name, required this.onTouch}) : super(repaint: s);

  List<(KidTouch, Offset, double)> get _places {
    KidTouch the(KidPlace p, [int at = 0]) => (place: p, at: at);
    if (s.asking) return [(the(KidPlace.boy), homeCoach + const Offset(0, -34), 34), (the(KidPlace.girl), homeKid + const Offset(0, -34), 34)];
    final coach = s.coach.place(s.t), kid = s.kid.place(s.t);
    return [
      (the(KidPlace.coach), coach + Offset(0, s.hiding >= 0 ? -34 : -44), s.hiding >= 0 ? 24 : 32),
      (the(KidPlace.kid), kid + const Offset(0, -32), 24),
      if (!shows.tidy && !shows.older)
        for (final (i, (_, x, y)) in KidStage.toys.indexed)
          if (!s.tidied(i)) (the(KidPlace.toy, i), roomAt(x, y) + const Offset(0, -6), 17),
      if (!shows.older) (the(KidPlace.teddy), roomAt(3.55, 1.15, 1.45) + const Offset(0, -14), 15),
      for (var i = 0; i < 5; i++) (the(KidPlace.lantern, i), lampAt(i) + const Offset(0, 14), 15),
      (the(KidPlace.bowl), bowlAt, 24),
      (the(KidPlace.mushaf), mushafAt + const Offset(0, -16), 24),
      if (shows.stories.isNotEmpty) (the(KidPlace.stories), storiesAt + Offset(0, -5.0 * math.min(pileShows, shows.stories.length)), 22),
      (the(KidPlace.bag), bagAt, 20),
      (the(KidPlace.basket), basketAt + const Offset(0, 8), 20),
      (the(KidPlace.basin), roomAt(0.6, 10, 3), 32),
      (the(KidPlace.table), tableAt + const Offset(0, -12), 27),
      (the(KidPlace.box), chestAt, 30),
      (the(KidPlace.jar), kidJarAt - const Offset(0, 14), 20),
      if (shows.season != null) (the(KidPlace.seasonJar), kidSeasonAt - const Offset(0, 20), 22),
      (the(KidPlace.bed), roomAt(4.7, 1.4, 1.2), 36),
      (the(KidPlace.tent), tentDoor + const Offset(-4, -24), 40),
      if (shows.tree) (the(KidPlace.tree), kidTreeAt, 20),
      (the(KidPlace.rug), roomAt(6.6, 6.6), 40),
    ];
  }

  KidTouch? touchAt(Offset view) {
    final p = s.toRoom(view);
    (KidTouch, double)? best;
    for (final (what, at, r) in _places) {
      final d = (p - at).distance / r;
      if (d <= 1 && (best == null || d < best.$2)) best = (what, d);
    }
    if (best != null || s.asking) return best?.$1;
    if (timetablePath.contains(p)) return (place: KidPlace.timetable, at: 0);
    for (var i = 0; i < shows.hangs.length; i++) {
      if (hungPath(i).contains(p)) return (place: KidPlace.wall, at: i);
    }
    return null;
  }

  Offset placeOf(KidTouch what) => what.place == KidPlace.timetable
      ? timetablePath.getBounds().center
      : what.place == KidPlace.wall
          ? hungPath(what.at).getBounds().center
          : _places.firstWhere((p) => p.$1 == what, orElse: () => (what, homeKid, 20)).$2;

  // ---------------------------------------------------------------- paint

  void _who(Canvas c, KidActor a, bool kid) {
    final u = s.still ? 0.3 : (s.t - a.since) / loopOf(a.mood) * switch (a.mood) { CoachMood.calm || CoachMood.pray || CoachMood.read || CoachMood.write => 1.0, _ => 1.25 };
    // the prayer stands at its beginning until they have both got there
    final tall = !kid ? 1.0 : switch (shows.age) { KidAge.little => 0.72, KidAge.big => 0.9, KidAge.teen => 0.96, _ => 0.8 };
    person(c, kid ? shows.mine ?? kidLook(shows.girl, plaits: shows.plaits, teen: shows.age == KidAge.teen) : shows.look, a.mood, math.max(0, u), a.place(s.t), tall, her: shows.girl, sits: a.sits, slope: a.slope);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final t = s.t, hand = s.still ? 0 : (t * 5).floor() % 3, night = shows.around.light.stars, sharp = math.min(3.6, s.zoom * dots);
    final eye = s.eye, mid = s.toView(eye);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(mid.dx, mid.dy)
      ..scale(s.zoom)
      ..translate(-eye.dx, -eye.dy);
    final plain = canvas;
    stills.put(plain, 'back', shows._backKey, _backBox, sharp, (c) => paintBack(c, shows.around, shows.rows, ar: shows.ar));
    if (!shows.bedMade || s.on('quilt')) messyQuilt(plain, shows.bedMade ? s.at('quilt', 0.2, 2.4) : 0, hand);
    if (!shows.older && shows.bedMade && s.at('quilt', 1.6, 0.4) >= (s.on('quilt') ? 1 : 0)) teddy(plain);
    if (shows.tree) familyFrame(plain, hand);
    ropes(plain);
    for (var i = 0; i < 5; i++) {
      final on = !shows.lit[i] ? 0.0 : (s.on('lamp$i') ? s.at('lamp$i', 0.1, 0.9) : 1.0);
      lantern(plain, lampAt(i), on, s.still ? 0 : t + i, hand);
      if (i == shows.due && !shows.lit[i]) glow(plain, lampAt(i) + const Offset(0, 14), 24 + 2 * math.sin(t * 2.2), const Color(0xFFFFE08A), 0.8);
    }
    final jump = s.on('fish') ? s.at('fish', 0.3, 1.5) : 0.0;
    bowl(plain, t, jump >= 1 ? 0 : jump, shows.glasses, hand);
    for (final (i, d) in shows.hangs.take(hungPlaces.length).indexed) {
      hung(plain, i, d.strokes, d.photo == null ? null : shows.photos[d.photo], hand);
    }
    _today(plain, t);
    bag(plain, shows.packed ? (s.on('pack') ? s.at('pack', 0.9, 0.3) : 1) : 0, s.on('pack') ? math.sin(s.at('pack', 0.9, 0.8) * math.pi) : 0, hand);
    stories(plain, shows.stories, s.on('story') ? s.at('story', 0.1, 1.0, Curves.bounceOut) : 1, hand, ar: shows.ar);
    if (s.hiding == 0) _who(plain, s.coach, false);
    stills.put(plain, 'tent', '', _tentBox, sharp, (c) => paintTent(c, 0.5));
    mushaf(plain, s.still ? 0 : t, shows.surah, s.doing == 'quran' ? 1 : 0, hand, ar: shows.ar);
    if (s.on('water')) running(plain, t);
    if (s.on('rugs')) {
      final u = s.at('rugs', 0, 1.1) * (s.on('roll') ? 1 - s.at('roll', 0, 1.0) : 1);
      prayerRug(plain, 7.65, u, const Color(0xFF6F93B0), hand, long: 2.9, wide: 1.25);
      prayerRug(plain, 9.45, u, const Color(0xFF4F8472), hand, long: 3.3, wide: 1.4);
    }
    if (s.hiding == 1) _who(plain, s.coach, false);
    stills.put(plain, 'box', '', _boxBox, sharp, paintFront);
    final desk = s.coach.place(t).dy < tableAt.dy && s.coach.place(t).dx > 300;
    if (!desk) stills.put(plain, 'table', '', _tableBox, sharp, paintTable);
    _toys(plain, t, hand);
    if (s.doing == 'training') {
      // the ball goes from one to the other
      final u = t * 0.8, k = u % 2, w = k < 1 ? k : 2 - k;
      toy(plain, Toy.ball, Offset.lerp(gymCoach + const Offset(8, 8), gymKid + const Offset(-6, 8), w)! + Offset(0, 14 - 12 * math.sin((u % 1) * math.pi)), u * 4, hand, 0.8);
    }
    if (s.asking) {
      person(plain, kidLook(false), CoachMood.wave, t / 7, homeCoach, 0.8);
      person(plain, kidLook(true, plaits: shows.plaits), CoachMood.wave, t / 7 + 0.35, homeKid, 0.8, her: true);
    } else {
      // whoever is further back first
      final back = s.coach.place(t).dy <= s.kid.place(t).dy;
      if (back && s.hiding < 0) _who(plain, s.coach, false);
      _who(plain, s.kid, true);
      if (!back && s.hiding < 0) _who(plain, s.coach, false);
    }
    if (desk) stills.put(plain, 'table', '', _tableBox, sharp, paintTable);
    _soap(plain, t);
    if (s.on('shirt') && s.at('shirt', 0, 1) < 1) {
      final u = s.at('shirt', 0, 1);
      shirt(plain, Offset.lerp(washKid + const Offset(6, -30), basketAt, u)! + Offset(0, -34 * math.sin(u * math.pi)), u * 5, 1 - 0.3 * u);
    }
    if (night > 0) {
      plain.drawRect(
          layerBox.inflate(80),
          Paint()
            ..blendMode = BlendMode.multiply
            ..color = Color.lerp(Colors.white, const Color(0xFF8490D2), night)!);
      glow(plain, tentDoor + const Offset(4, -8), 62, const Color(0xFFFFC765), 1.5 * night);
      glow(plain, s.kid.place(t) + const Offset(0, -24), 78, const Color(0xFFFFD78A), night);
      glow(plain, roomAt(1.5, 9.8, 3), 70, const Color(0xFFFFD78A), 0.8 * night);
      for (var i = 0; i < 5; i++) {
        if (shows.lit[i]) glow(plain, lampAt(i) + const Offset(0, 14), 20, const Color(0xFFFFD778), 1.3 * night);
      }
    }
    _stars(plain, t, night);
    if (s.glows case final what?) glow(plain, placeOf(what), 34 + 3 * math.sin(t * 3), const Color(0xFFFFF2A6), 1.2 + 0.3 * math.sin(t * 3));
    if (s._touch case final at? when s.at('touch', 0, 0.6) < 1) touchRing(plain, at, s.at('touch', 0, 0.6));
    plain.restore();
  }

  void _today(Canvas plain, double t) {
    if (shows.today < 0) return;
    final on = s.on('today') ? s.at('today', 0.2, 0.8) : 0.0;
    plain.drawPath(
        dayRow(shows.today, shows.rows.length),
        Paint()
          ..blendMode = BlendMode.multiply
          ..color = Color.lerp(const Color(0xFFFFF3C9), const Color(0xFFFFDD6B), on)!);
  }

  void _toys(Canvas plain, double t, int hand) {
    final fresh = s.put.isNotEmpty;
    for (final (i, (what, x, y)) in KidStage.toys.indexed) {
      final due = s.put[i];
      if (due == null) {
        if (!shows.tidy && !shows.older) toy(plain, what, roomAt(x, y), 0, hand);
        continue;
      }
      final u = s.still ? 1.0 : ez(t, due, due + 0.75);
      if (u < 1) toy(plain, what, Offset.lerp(roomAt(x, y), chestAt, u)! + Offset(0, -46 * math.sin(u * math.pi)), u * 5, hand, 1 - 0.35 * u);
    }
    ideasJar(crayon(plain, hand), kidJarAt, 1.5, papers: shows.ideas);
    if (shows.season case final j?) {
      // what was just put in falls into it, and it gives a little hop
      final c = crayon(plain, hand), fell = s.on('season') ? s.at('season', 0, 0.9, Curves.easeInQuad) : 1.0, hop = s.on('season') ? math.sin(s.at('season', 0.9, 0.5) * math.pi) * 3 : 0.0;
      plain.drawOval(
          Rect.fromCenter(center: kidSeasonAt + const Offset(2, 0), width: 36, height: 8),
          Paint()
            ..color = const Color(0x33301E12)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3));
      seasonJar(c, plain, kidSeasonAt - Offset(0, hop), 1.55, season: j.season, bits: fell < 1 ? j.bits - 1 : j.bits, lit: 0.6);
      if (fell < 1) {
        final at = Offset.lerp(kidSeasonAt + const Offset(24, -78), kidSeasonAt + const Offset(0, -40), fell)!;
        seasonBit(c, plain, j.season, at, 1.8 - 0.7 * fell, 0.3 * (1 - fell), j.bits, lit: 0.9);
      }
    }
    // seen over the edge of the box
    for (final (n, i) in const [0, 1, 2].indexed) {
      final inBox = !shows.older && shows.tidy && !fresh || (s.put[i] != null && (s.still || t > s.put[i]! + 0.75));
      if (inBox) toy(plain, KidStage.toys[i].$1, chestAt + Offset(-11.0 + n * 11, -1), i * 0.5, hand, 0.62);
    }
    if (s.on('pack') && s.at('pack', 0, 1) < 1) {
      final u = s.at('pack', 0, 1), at = Offset.lerp(tableAt + const Offset(14, -16), bagAt + const Offset(0, -16), u)! + Offset(0, -40 * math.sin(u * math.pi));
      for (final (i, col) in const [Color(0xFFB8564B), Color(0xFFE2AC48), Color(0xFF6E9A5E)].indexed) {
        crayon(plain, hand).drawLine(at + Offset(i * 4 - 4, 5), at + Offset(i * 4 - 2, -6), strokeP(col, 2.8));
      }
    }
  }

  void _soap(Canvas plain, double t) {
    if (s.on('foam')) bubbles(plain, washKid + const Offset(2, -44), t, 0.9 * s.at('foam', 0, 0.8), wide: 15, many: 8);
    if (s.on('suds')) bubbles(plain, washKid + const Offset(0, -24), t, s.at('suds', 0, 0.6), wide: 26);
  }

  void _stars(Canvas plain, double t, double night) {
    final n = shows.stars, big = starSpots.length, old = math.max(0, n - big);
    for (var i = math.max(0, old - skyHolds); i < old; i++) {
      star(plain, skySpot(i % skyHolds), 0.42, starColours[i % 4], night * (0.5 + 0.3 * math.sin(t + i)), i * 0.7 % 0.6 - 0.3);
    }
    for (var i = old; i < n; i++) {
      final spot = starSpots[i % big], fresh = i == n - 1 && s.on('star'), u = fresh ? s.at('star', 0.1, 1.4, Curves.easeInOutCubic) : 1.0;
      final from = s._starFrom ?? spot, at = Offset.lerp(from, spot, u)! + Offset(math.sin(u * math.pi) * 26, 0);
      final size = fresh ? (1 + 1.5 * math.sin(u * math.pi)) * s.at('star', 0, 0.3) : 1.0;
      star(plain, at, size, starColours[i % 4], night * (0.8 + 0.2 * math.sin(t * 1.8 + i * 1.7)), (i * 0.7) % 0.6 - 0.3 + (fresh ? u * math.pi * 2 : 0));
    }
  }

  @override
  bool shouldRepaint(KidRoomPainter old) => old.shows != shows || old.s != s || old.dots != dots;

  @override
  SemanticsBuilderCallback get semanticsBuilder => (size) => [
        for (final (what, at, r) in [
          ..._places,
          if (!s.asking) ...[
            ((place: KidPlace.timetable, at: 0), timetablePath.getBounds().center, 40.0),
            for (var i = 0; i < math.min(hungPlaces.length, shows.hangs.length); i++) ((place: KidPlace.wall, at: i), hungPath(i).getBounds().center, 14.0),
          ],
        ])
          if (what.place != KidPlace.kid && what.place != KidPlace.rug)
            CustomPainterSemantics(
              rect: Rect.fromCircle(center: s.toView(at), radius: r * s.zoom),
              properties: SemanticsProperties(button: true, label: name(what), textDirection: shows.ar ? TextDirection.rtl : TextDirection.ltr, onTap: () => onTouch(what)),
            ),
      ];

  @override
  bool shouldRebuildSemantics(KidRoomPainter old) => true;
}
