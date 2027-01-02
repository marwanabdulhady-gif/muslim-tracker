import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/small_step.dart' show GardenTree;
import '../../theme/app_tokens.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../illustrations/garden_plants.dart';
import '../room/notebook.dart';

/// The corners of life a plan can belong to, each in the colour of its tab.
enum PlanSide {
  rug(Color(0xFFA9CDB6)),
  mat(Color(0xFFB9D08B)),
  seat(Color(0xFFF0B8C4)),
  counter(Color(0xFFA8CBE0)),
  desk(Color(0xFFCDB6DA)),
  shelves(Color(0xFFE7A79B));

  final Color color;
  const PlanSide(this.color);

  /// A plan nobody gave a corner is on the desk.
  static PlanSide of(String name) => values.asNameMap()[name] ?? desk;

  String label(AppLocalizations l10n) => l10n.get('deskNook_$name');

  /// The same colour as clay: deep enough for a pot.
  Color get clay => Color.lerp(color, HSLColor.fromColor(color).withSaturation(0.42).withLightness(0.5).toColor(), 0.62)!;
}

/// Bare clay, for a pot with nothing in it yet.
const emptyClay = Color(0xFFC98A5E);

/// The pen's own hand, for names and headings on the notebook's paper.
TextStyle penStyle(BuildContext context, double size, {Color? color, FontWeight weight = FontWeight.w700}) =>
    TextStyle(fontFamily: AppLocalizations.of(context).isRtl ? 'Aref Ruqaa' : 'Caveat', fontFamilyFallback: const ['Aref Ruqaa', 'Caveat', 'Marhey'], fontSize: size, height: 1.3, color: color ?? context.myInk, fontWeight: weight);

/// A small drawing made with the room's crayons; drawn again when [now] changes.
class CrayonDrawing extends CustomPainter {
  final void Function(CrayonCanvas c, Size s) draw;
  final Object? now;
  const CrayonDrawing(this.draw, [this.now]);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    draw(CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0), size);
    canvas.restore();
  }

  @override
  bool shouldRepaint(CrayonDrawing old) => old.now != now;
}

/// A plank of wood.
void drawBoard(CrayonCanvas c, Rect r) => c.drawPath(Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(3))), fillP(const Color(0xFFC98F55)));

/// What grows in a pot: a leaf or so for every step, and a flower in the pot's
/// colour when the end is near. Finished, it goes out to the garden as a tree.
void _potPlant(CrayonCanvas c, Offset at, double s, double growth, Color petal) {
  final g = growth.clamp(0.0, 1.0), high = s * (0.28 + g * 0.72), top = at + Offset(s * 0.03, -high);
  const deep = Color(0xFF4C8250), leaf = Color(0xFF6FA25A), young = Color(0xFF9CC46A);
  c.drawPath(Path()..moveTo(at.dx, at.dy)..quadraticBezierTo(at.dx - high * 0.07, at.dy - high * 0.5, top.dx, top.dy), strokeP(deep, s * 0.055));
  final leaves = math.max(2, (g * 10).round() + 1);
  for (var i = 0; i < leaves; i++) {
    final k = leaves == 2 ? 0.96 : 0.26 + 0.72 * i / (leaves - 1), from = Offset.lerp(at, top, k)! - Offset(high * 0.035 * math.sin(k * math.pi), 0), right = i.isEven;
    final long = s * (0.34 - 0.1 * k), a = right ? -(0.3 + k * 0.45) : math.pi + 0.3 + k * 0.45, d = Offset(math.cos(a), math.sin(a)), n = Offset(-d.dy, d.dx) * s * 0.1, tip = from + d * long, mid = from + d * long * 0.45;
    c.drawPath(
        Path()
          ..moveTo(from.dx, from.dy)
          ..quadraticBezierTo((mid + n).dx, (mid + n).dy, tip.dx, tip.dy)
          ..quadraticBezierTo((mid - n).dx, (mid - n).dy, from.dx, from.dy)
          ..close(),
        fillP(i % 3 == 1 ? young : leaf));
  }
  if (g >= 0.6) {
    final o = top - Offset(0, s * 0.07);
    for (var i = 0; i < 5; i++) {
      final a = -math.pi / 2 + i * math.pi * 2 / 5;
      c.drawCircle(o + Offset(math.cos(a), math.sin(a)) * s * 0.1, s * 0.085, fillP(Color.lerp(petal, const Color(0xFFFFF3D9), 0.35)!));
    }
    c.drawCircle(o, s * 0.065, fillP(const Color(0xFFE9B949)));
  }
}

/// A clay pot standing on [base], [s] wide at the rim; [growth] null is bare soil.
void drawPot(CrayonCanvas c, Offset base, double s, Color clay, {double? growth}) {
  final top = base.dy - s * 0.66, rim = Rect.fromCenter(center: Offset(base.dx, top + s * 0.07), width: s, height: s * 0.18);
  final soil = Offset(base.dx, top + s * 0.01);
  c.drawOval(Rect.fromCenter(center: soil, width: s * 0.86, height: s * 0.2), fillP(const Color(0xFF7A5134)));
  if (growth != null) {
    _potPlant(c, soil + Offset(0, s * 0.02), s, growth, clay);
  }
  final body = Path()
    ..moveTo(base.dx - s * 0.43, rim.bottom - s * 0.03)
    ..lineTo(base.dx + s * 0.43, rim.bottom - s * 0.03)
    ..quadraticBezierTo(base.dx + s * 0.37, base.dy - s * 0.16, base.dx + s * 0.29, base.dy)
    ..lineTo(base.dx - s * 0.29, base.dy)
    ..quadraticBezierTo(base.dx - s * 0.37, base.dy - s * 0.16, base.dx - s * 0.43, rim.bottom - s * 0.03)
    ..close();
  c.drawPath(body, fillP(clay));
  // a painted band, as on the pots of the room
  final y = base.dy - s * 0.25, w = s * 0.33;
  c.drawPath(
      Path()..addPolygon([for (var i = 0; i <= 8; i++) Offset(base.dx - w + w * 2 * i / 8, y + (i.isEven ? s * 0.045 : -s * 0.045))], false),
      strokeP(const Color(0xFFFFF3D9), s * 0.045));
  c.drawPath(Path()..addRRect(RRect.fromRectAndRadius(rim, Radius.circular(s * 0.05))), fillP(Color.lerp(clay, const Color(0xFFFFF3D9), 0.18)!));
}

/// The pot as the mark of «خططي».
void potPainter(Canvas c, Size s, double t, double done, IlloColors k) =>
    drawPot(CrayonCanvas(c, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0), Offset(s.width / 2, s.height * 0.96), s.width * 0.56, emptyClay, growth: 0.34);

/// A pot on its own, its plant growing to where it is now.
class Pot extends StatelessWidget {
  final double? growth;
  final Color clay;
  final Size size;
  final double wide; // at its rim
  const Pot({super.key, required this.clay, this.growth, this.size = const Size(44, 52), this.wide = 24});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: RepaintBoundary(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: growth ?? -1),
            duration: MediaQuery.maybeDisableAnimationsOf(context) ?? false ? Duration.zero : AppMotion.ring,
            curve: AppMotion.emphasized,
            builder: (context, g, _) => CustomPaint(size: size, painter: CrayonDrawing((c, s) => drawPot(c, Offset(s.width / 2, s.height - 2), wide, clay, growth: g < 0 ? null : g), (g, clay, wide))),
          ),
        ),
      );
}

/// A tree of the garden in its bed of soil.
class PlantedTree extends StatelessWidget {
  final GardenTree tree;
  final Size size;
  const PlantedTree(this.tree, {super.key, this.size = const Size(104, 112)});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: CustomPaint(
          size: size,
          painter: CrayonDrawing((c, s) {
            final at = Offset(s.width / 2, s.height - 12);
            drawBed(c, at, s.width * 0.6);
            drawGardenTree(c, at, s.height * 0.94, tree);
          }, tree),
        ),
      );
}

/// A seed packet: a plan that waits for its time. [fresh] is an empty one, to
/// write something new on.
class SeedPacket extends StatelessWidget {
  final String name;
  final Color color;
  final bool fresh;
  const SeedPacket(this.name, this.color, {super.key, this.fresh = false});

  static const size = Size(92, 108);

  @override
  Widget build(BuildContext context) => RepaintBoundary(
        child: SizedBox.fromSize(
          size: size,
          child: CustomPaint(
            painter: CrayonDrawing((c, s) {
              final r = Rect.fromLTWH(3, 4, s.width - 6, s.height - 7), body = Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(4)));
              if (fresh) {
                final dash = Path(), ink = Theme.of(context).brightness == Brightness.dark ? const Color(0xFF8FD0BA) : const Color(0xFF2C7360), o = Offset(s.width / 2, 40);
                for (final m in body.computeMetrics()) {
                  for (var d = 0.0; d < m.length; d += 11) {
                    dash.addPath(m.extractPath(d, d + 6), Offset.zero);
                  }
                }
                c.plain.drawPath(dash, strokeP(const Color(0xFF9A8E80), 1.6));
                c
                  ..drawLine(o - const Offset(9, 0), o + const Offset(9, 0), strokeP(ink, 2.6))
                  ..drawLine(o - const Offset(0, 9), o + const Offset(0, 9), strokeP(ink, 2.6));
                return;
              }
              c
                ..drawPath(body, fillP(Color.lerp(color, const Color(0xFFFFF3D9), 0.34)!))
                // folded and stitched along the top
                ..drawPath(Path()..addRect(Rect.fromLTWH(r.left, r.top, r.width, 15)), fillP(Color.lerp(color, const Color(0xFFFFF3D9), 0.05)!));
              for (var x = r.left + 7; x < r.right - 6; x += 9) {
                c.plain.drawLine(Offset(x, r.top + 8), Offset(x + 4.5, r.top + 8), strokeP(const Color(0xFFFFF8E6), 1.5));
              }
              drawDayPlant(c, Offset(s.width / 2, 56), 62, 0.26); // what will come of it
            }, (color, fresh, Theme.of(context).brightness)),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 9),
                child: SizedBox(
                  height: 42,
                  child: Center(
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.15,
                      child: Text(name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: penStyle(context, 15, color: fresh ? context.coachInk : const Color(0xFF2A3350)).copyWith(height: 1.18)),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

const _wood = Color(0xFFB97A48), _woodDark = Color(0xFF7D4F30), _woodPale = Color(0xFFD09A63);

void _front(CrayonCanvas c, Rect r) {
  c
    ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(r, const Radius.circular(4))), fillP(_wood))
    ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(r.deflate(8), const Radius.circular(3))), fillP(_woodPale));
  for (final x in [r.left + r.width * 0.14, r.right - r.width * 0.14]) {
    c
      ..drawCircle(Offset(x, r.center.dy), 8, fillP(const Color(0xFFE9C46A)))
      ..drawCircle(Offset(x, r.center.dy), 2.6, fillP(const Color(0xFF9A6A1E)));
  }
}


/// A name on a paper label.
Widget _label(BuildContext context, String text) => CustomPaint(
      painter: CrayonDrawing((c, s) => c.drawPath(Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(3))), fillP(const Color(0xFFFFF3D9)))),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
        child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: Text(text, style: penStyle(context, 18, color: const Color(0xFF2A3350)))),
      ),
    );

/// The drawer, shut, with the corners of its papers showing.
class ShutDrawer extends StatelessWidget {
  final String name;
  const ShutDrawer(this.name, {super.key});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 88,
        child: CustomPaint(
          painter: CrayonDrawing((c, s) {
            for (final (x, w, h, color) in const [(0.2, 0.2, 18.0, Color(0xFFA8CBE0)), (0.44, 0.17, 13.0, Color(0xFFFFF3D9)), (0.64, 0.19, 20.0, Color(0xFFB9D08B))]) {
              c.drawPath(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(s.width * x, 24 - h, s.width * w, 30), const Radius.circular(4))), fillP(color));
            }
            c.drawPath(Path()..addRect(Rect.fromLTWH(0, 18, s.width, 9)), fillP(_woodDark));
            _front(c, Rect.fromLTWH(4, 25, s.width - 8, 60));
          }),
          child: Padding(padding: const EdgeInsets.only(top: 25), child: Center(child: _label(context, name))),
        ),
      );
}

/// The drawer pulled out, with a folder standing in it for each of its plans.
class OpenDrawer extends StatelessWidget {
  final String name;
  final List<({String title, String note, Color color, VoidCallback onTap})> folders;
  const OpenDrawer(this.name, this.folders, {super.key});

  @override
  Widget build(BuildContext context) {
    const step = 54.0, head = 10.0;
    final n = folders.length, inside = head + step * n + 14;
    return SizedBox(
      height: inside + 62,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: CustomPaint(
            painter: CrayonDrawing((c, s) {
              // the inside, a little narrower at the back
              c.drawPath(Path()..addPolygon([const Offset(20, 0), Offset(s.width - 20, 0), Offset(s.width - 5, inside + 6), Offset(5, inside + 6)], true), fillP(_woodDark));
            }, n),
          ),
        ),
        for (final (i, f) in folders.indexed)
          Positioned(
            left: 26.0 - 10 * (i + 1) / n,
            right: 26.0 - 10 * (i + 1) / n,
            top: head + step * i,
            height: inside + 20 - head - step * i,
            child: Semantics(
              button: true,
              label: '${f.title}، ${f.note}',
              excludeSemantics: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: f.onTap,
                child: CustomPaint(
                  painter: CrayonDrawing((c, s) {
                    final t = s.width * const [0.56, 0.32, 0.08][i % 3], w = s.width * 0.34;
                    c.drawPath(
                        Path()..addPolygon([const Offset(0, 13), Offset(t, 13), Offset(t + 8, 0), Offset(t + w - 8, 0), Offset(t + w, 13), Offset(s.width, 13), Offset(s.width, s.height), Offset(0, s.height)], true),
                        fillP(Color.lerp(f.color, const Color(0xFFFFF3D9), 0.25)!));
                  }, (i, f.color)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 15, 14, 0),
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: MediaQuery.withClampedTextScaling(
                        maxScaleFactor: 1.2,
                        child: Row(children: [
                          Expanded(child: Text(f.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: penStyle(context, 20, color: const Color(0xFF2A3350)))),
                          const SizedBox(width: 8),
                          Text(f.note, style: TextStyle(fontSize: 14, color: const Color(0xFF4F4638), fontFamily: Theme.of(context).textTheme.bodyMedium?.fontFamily)),
                        ]),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        Positioned(left: 0, right: 0, bottom: 0, height: 62, child: CustomPaint(painter: CrayonDrawing((c, s) => _front(c, Rect.fromLTWH(1, 2, s.width - 2, 58))), child: Center(child: _label(context, name)))),
      ]),
    );
  }
}
