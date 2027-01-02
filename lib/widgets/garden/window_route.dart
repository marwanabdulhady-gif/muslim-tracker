import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../screens/garden_screen.dart';
import 'garden_scene.dart';

/// Goes out to the garden through [glass], the window's corners in [room]'s box
/// from the top left round: the window opens as the eye comes closer, until
/// there's only the garden behind it. Going back is the same way in.
///
/// From the room that is the app's [home], the way back says so.
Future<void> openGardenThrough(BuildContext room, List<Offset> glass, {bool home = false}) {
  final box = room.findRenderObject(), screen = MediaQuery.sizeOf(room);
  if (box is! RenderBox || (MediaQuery.maybeDisableAnimationsOf(room) ?? false)) {
    return GardenScreen.open(room, fromRoom: home);
  }
  // the page as it is now, so it can come closer without being drawn again
  RenderRepaintBoundary? page;
  for (RenderObject? o = box; o != null && page == null; o = o.parent) {
    if (o is RenderRepaintBoundary && o.size == screen) page = o;
  }
  if (page == null) {
    return GardenScreen.open(room, fromRoom: home);
  }
  // only as much of the glass as the screen shows
  final toPage = box.getTransformTo(page);
  final seen = [
    for (final p in glass)
      if (MatrixUtils.transformPoint(toPage, p) case final o) Offset(o.dx.clamp(0.0, screen.width), o.dy.clamp(0.0, screen.height))
  ];
  if (seen[2].dy - seen[0].dy < 20 || (seen[2].dx - seen[0].dx).abs() < 20) {
    return GardenScreen.open(room, fromRoom: home);
  }
  return Navigator.of(room).push(_ThroughWindow(page.toImageSync(pixelRatio: MediaQuery.devicePixelRatioOf(room)), seen, home));
}

class _ThroughWindow extends PageRouteBuilder<void> {
  final ui.Image page;
  final List<Offset> glass;
  _ThroughWindow(this.page, this.glass, bool home)
      : super(
          transitionDuration: const Duration(milliseconds: 1300),
          reverseTransitionDuration: const Duration(milliseconds: 1000),
          pageBuilder: (_, __, ___) => GardenScreen(fromRoom: home),
        );

  @override
  void dispose() {
    page.dispose();
    super.dispose();
  }

  Offset get _middle => (glass[0] + glass[2]) / 2;

  /// How much bigger the glass has to be for the whole screen to fit in it,
  /// once its middle is at [seen].
  double _most(Size screen, Offset seen) {
    final along = (glass[1] - glass[0]) / 2, up = (glass[0] - glass[3]).dy.abs() / 2, slope = along.dy / along.dx;
    var most = 1.0;
    for (final corner in [Offset.zero, Offset(screen.width, 0), Offset(0, screen.height), Offset(screen.width, screen.height)]) {
      final d = corner - seen;
      most = math.max(most, math.max(d.dx.abs() / along.dx.abs(), (d.dy - d.dx * slope).abs() / up));
    }
    return most * 1.05;
  }

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation, Animation<double> secondaryAnimation, Widget child) => AnimatedBuilder(
        animation: animation,
        child: child,
        builder: (context, child) {
          final size = MediaQuery.sizeOf(context), t = Curves.easeInOutSine.transform(animation.value);
          final seen = Offset(size.width / 2, math.min(size.height / 2, MediaQuery.paddingOf(context).top + kToolbarHeight + GardenScene.heightFor(size.width) / 2));
          final most = _most(size, seen), scale = math.pow(most, t).toDouble(), from = _middle;
          // never past the page's own edge
          final to = Offset.lerp(from, seen, (scale - 1) / (most - 1))!;
          final at = Offset((to.dx - from.dx * scale).clamp(size.width * (1 - scale), 0.0), (to.dy - from.dy * scale).clamp(size.height * (1 - scale), 0.0));
          final open = Path()..addPolygon([for (final p in glass) at + p * scale], true);
          // just near enough for the garden to fill the glass
          final far = math.min(1.0, (glass[2].dy - glass[0].dy).abs() * scale / GardenScene.heightFor(size.width)), middle = at + from * scale;
          return Stack(fit: StackFit.expand, children: [
            if (t < 1) IgnorePointer(child: CustomPaint(painter: _Closer(page, at, scale))),
            ClipPath(
              clipper: _Glass(t < 1 ? open : (Path()..addRect(Offset.zero & size))),
              child: Opacity(
                opacity: const Interval(0.18, 0.42).transform(t),
                child: Transform(
                  transform: Matrix4.diagonal3Values(far, far, 1)..setTranslationRaw(middle.dx - seen.dx * far, middle.dy - seen.dy * far, 0),
                  child: child,
                ),
              ),
            ),
          ]);
        },
      );
}

class _Glass extends CustomClipper<Path> {
  final Path open;
  const _Glass(this.open);

  @override
  Path getClip(Size size) => open;

  @override
  bool shouldReclip(_Glass old) => old.open != open;
}

class _Closer extends CustomPainter {
  final ui.Image page;
  final Offset at;
  final double scale;
  const _Closer(this.page, this.at, this.scale);

  @override
  void paint(Canvas canvas, Size size) => canvas.drawImageRect(
        page,
        Offset.zero & Size(page.width.toDouble(), page.height.toDouble()),
        at & size * scale,
        Paint()..filterQuality = FilterQuality.medium,
      );

  @override
  bool shouldRepaint(_Closer old) => old.at != at || old.scale != scale;
}
