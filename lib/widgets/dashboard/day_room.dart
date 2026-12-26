import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../../factories/section_factory.dart';
import '../../screens/section_screen.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ui/motion.dart';
import 'overview.dart' show ZoomRoute;
import 'quran_answer.dart';

/// «غرفة اليوم» — the day as one isometric room instead of a grid of cards.
///
/// Original code-drawn scene (no copied image, no external assets) on a true
/// isometric grid: parallel lines stay parallel, one warm light source
/// (prayer lamp + string lights) against a cooler window whose sky follows
/// the hour, soft shadows pooling under furniture, and a small inhabitant
/// who stands by whichever corner of the day is most alive. Every zone is a
/// real tap target into its real section; day state shows on the room
/// itself — lamp glow with fard progress, footprints with fitness minutes,
/// string lights with overall progress, steam over the coffee.
///
/// Radical simplicity: the room IS the screen in this view mode. The cards
/// and full-page modes keep every section exactly as before.
class DayRoom extends StatefulWidget {
  final List<SectionDef> sections;

  /// Injectable for tests/screenshots; defaults to the real hour so the
  /// window sky (dawn/day/sunset/night) matches the user's day.
  final int? hour;
  const DayRoom({super.key, required this.sections, this.hour});

  @override
  State<DayRoom> createState() => _DayRoomState();
}

class _Zone {
  final String labelAr;
  final String labelEn;
  final IconData icon;
  final List<String> ids; // first present section wins
  final Alignment align;

  /// Where the inhabitant stands when this corner is the day's liveliest.
  final Offset anchor;
  const _Zone(this.labelAr, this.labelEn, this.icon, this.ids, this.align, this.anchor);
}

const _zones = <_Zone>[
  _Zone('صلاة', 'Prayer', Icons.mosque_outlined, ['prayer'],
      Alignment(-0.97, -0.52), Offset(0.43, 0.60)),
  _Zone('قراءة', 'Reading', Icons.menu_book_outlined, ['knowledge', 'quran'],
      Alignment(0.97, -0.82), Offset(0.66, 0.27)),
  _Zone('شغل', 'Work', Icons.laptop_mac_outlined, ['tasks', 'money'],
      Alignment(-0.97, 0.08), Offset(0.46, 0.67)),
  _Zone('قهوة ومية', 'Coffee & water', Icons.coffee_outlined, ['water', 'selfCare'],
      Alignment(0.97, -0.10), Offset(0.73, 0.71)),
  _Zone('مشي ورياضة', 'Walk & fitness', Icons.directions_walk_outlined, ['fitness'],
      Alignment(-0.97, 0.94), Offset(0.54, 0.90)),
  _Zone('سناك وعناية', 'Snack & care', Icons.restaurant_outlined,
      ['household', 'care', 'selfCare', 'mood'], Alignment(0.97, 0.94), Offset(0.69, 0.85)),
];

class _DayRoomState extends State<DayRoom> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 4200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Ambient life only; reduced motion collapses it and keeps the meaning.
    if (AppMotion.reduced(context)) {
      _breath.stop();
      _breath.value = 0.5;
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  SectionDef? _defFor(_Zone z) {
    for (final id in z.ids) {
      for (final s in widget.sections) {
        if (s.id == id) return s;
      }
    }
    return null;
  }

  double _progressOf(String id) {
    for (final s in widget.sections) {
      if (s.id == id) return (s.progress ?? 0).clamp(0.0, 1.0);
    }
    return 0;
  }

  void _open(BuildContext context, SectionDef def) {
    HapticFeedback.lightImpact();
    final box = context.findRenderObject() as RenderBox?;
    final origin = box == null ? Rect.zero : box.localToGlobal(Offset.zero) & box.size;
    Navigator.of(context).push(ZoomRoute(
      origin: origin,
      builder: (_) => SectionScreen(initialId: def.id),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final withProgress = widget.sections.where((s) => s.progress != null).toList();
    final overall = withProgress.isEmpty
        ? 0.0
        : withProgress.fold<double>(0, (a, s) => a + (s.progress ?? 0).clamp(0.0, 1.0)) /
            withProgress.length;

    // The inhabitant stands by the corner with the most progress; before
    // anything is done he waits on the rug in the middle of his day.
    var anchor = const Offset(0.50, 0.70);
    var best = 0.0;
    for (final z in _zones) {
      final def = _defFor(z);
      final prog = (def?.progress ?? 0).clamp(0.0, 1.0);
      if (prog > best) {
        best = prog;
        anchor = z.anchor;
      }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: constraints.maxWidth * 1.02,
              child: AnimatedBuilder(
                animation: _breath,
                builder: (context, _) => CustomPaint(
                  size: Size.infinite,
                  painter: _RoomPainter(
                    ink: p.ink,
                    prayer: _progressOf('prayer'),
                    fitness: _progressOf('fitness'),
                    overall: overall,
                    breath: _breath.value,
                    dark: context.isDark,
                    hour: widget.hour ?? DateTime.now().hour,
                    anchor: anchor,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 6),
            // Action dock under the room (like the reference's bottom bar):
            // the scene stays uncovered, every zone one clear tap.
            for (var row = 0; row < 2; row++) ...[
              Row(
                children: [
                  for (var col = 0; col < 3; col++) ...[
                    if (col > 0) const SizedBox(width: 6),
                    Expanded(
                      child: _defFor(_zones[row * 3 + col]) == null
                          ? const SizedBox(height: 52)
                          : _ZoneChip(
                              zone: _zones[row * 3 + col],
                              def: _defFor(_zones[row * 3 + col])!,
                              ar: ar,
                              sortIndex: row * 3 + col,
                              onTap: () => _open(context, _defFor(_zones[row * 3 + col])!),
                            ),
                    ),
                  ],
                ],
              ),
              if (row == 0) const SizedBox(height: 6),
            ],
            const SizedBox(height: 6),
            // «الإجابة القرآنية» — one calm entry tied to the prayer
            // corner: pick your state, read a verse for reflection.
            const QuranAnswerEntry(),
          ],
        ),
      ),
    );
  }
}

class _ZoneChip extends StatelessWidget {
  final _Zone zone;
  final SectionDef def;
  final bool ar;
  final int sortIndex;
  final VoidCallback onTap;
  const _ZoneChip(
      {required this.zone, required this.def, required this.ar, required this.sortIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final progress = (def.progress ?? 0).clamp(0.0, 1.0);
    final done = progress >= 1;
    final lit = progress > 0;
    final label = ar ? zone.labelAr : zone.labelEn;
    // Summary may carry emoji; the chip already has an icon, and state must
    // never be colour/emoji alone (accessibility skill).
    final summary = def.summary.replaceAll(RegExp(r'[^\p{L}\p{N}\s·/✓+.-]', unicode: true), '').trim();
    return Semantics(
      container: true,
      button: true,
      sortKey: OrdinalSortKey(sortIndex.toDouble()),
      label: '$label، ${def.title}. $summary',
      // No minTarget: its Center would expand to the whole Stack and pile
      // every chip in the middle. The chip itself is already >=48dp tall.
      child: TapScale(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
          decoration: BoxDecoration(
            color: p.card.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: lit ? def.color : p.border, width: lit ? 1.2 : 1),
            boxShadow: [
              BoxShadow(color: p.shadow.withValues(alpha: 0.16), blurRadius: 8, offset: const Offset(0, 3)),
            ],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 24,
                height: 24,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    CircularProgressIndicator(
                      value: progress == 0 ? null : progress,
                      strokeWidth: 2.6,
                      color: def.color,
                      backgroundColor: p.border.withValues(alpha: 0.5),
                    ),
                    Icon(done ? Icons.check_rounded : zone.icon, size: 14, color: def.color),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label,
                        style: context.text.labelMedium
                            ?.copyWith(color: p.ink, fontWeight: FontWeight.w700, height: 1.25, fontSize: 13)),
                    if (summary.isNotEmpty)
                      Text(summary,
                          style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.25, fontSize: 11)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Original isometric room on a true iso grid.
///
/// Room coordinates: x runs down-right along the right wall, y runs
/// down-left along the left wall, z is up. Floor is the unit square,
/// walls rise to z = 1. Light discipline (cozy-room references): one warm
/// source (lamp/string lights), a cooler window, corners darker than the
/// middle, floor darker than walls, one shared soft shadow under furniture.
class _RoomPainter extends CustomPainter {
  final Color ink;
  final double prayer;
  final double fitness;
  final double overall;
  final double breath;
  final bool dark;
  final int hour;
  final Offset anchor;
  const _RoomPainter({
    required this.ink,
    required this.prayer,
    required this.fitness,
    required this.overall,
    required this.breath,
    required this.dark,
    required this.hour,
    required this.anchor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    // Iso basis: 2:1 tile slope, parallel lines stay parallel.
    final back = Offset(w * 0.50, h * 0.395); // floor back corner
    final ex = Offset(w * 0.485, w * 0.2425);
    final ey = Offset(-w * 0.485, w * 0.2425);
    final ez = Offset(0, -h * 0.385);
    Offset p(double x, double y, [double z = 0]) =>
        back + ex * x + ey * y + ez * z;

    Paint fill(Color c) => Paint()..color = c;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = const Color(0xFF6B4A2F).withValues(alpha: dark ? 0.35 : 0.22);

    void poly(List<Offset> pts, Color c, {bool stroke = true}) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final pt in pts.skip(1)) {
        path.lineTo(pt.dx, pt.dy);
      }
      path.close();
      canvas.drawPath(path, fill(c));
      if (stroke) canvas.drawPath(path, edge);
    }

    void gradPoly(List<Offset> pts, Color top, Color bottom) {
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final pt in pts.skip(1)) {
        path.lineTo(pt.dx, pt.dy);
      }
      path.close();
      final rect = path.getBounds();
      canvas.drawPath(
        path,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [top, bottom],
          ).createShader(rect),
      );
      canvas.drawPath(path, edge);
    }

    Color shade(Color c, double f) {
      final hsl = HSLColor.fromColor(c);
      return hsl.withLightness((hsl.lightness * f).clamp(0.0, 1.0)).toColor();
    }

    /// Soft pooled shadow on the floor under a footprint.
    void shadow(double x, double y, double bw, double bd, {double alpha = 0.16}) {
      final pts = [
        p(x + 0.02, y + 0.03),
        p(x + bw + 0.03, y + 0.03),
        p(x + bw + 0.03, y + bd + 0.04),
        p(x + 0.02, y + bd + 0.04),
      ];
      final path = Path()..moveTo(pts.first.dx, pts.first.dy);
      for (final pt in pts.skip(1)) {
        path.lineTo(pt.dx, pt.dy);
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = const Color(0xFF4A2E18).withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }

    /// Iso box: footprint (x,y,bw,bd), from z0 to z0+bh. Three-tone shading:
    /// top lightest, left (front) face mid, right face darkest.
    void box(double x, double y, double bw, double bd, double bh, Color c,
        {double z0 = 0, bool castShadow = true}) {
      if (castShadow && z0 == 0) shadow(x, y, bw, bd);
      final z1 = z0 + bh;
      // right face (x+bw plane)
      poly([p(x + bw, y, z0), p(x + bw, y + bd, z0), p(x + bw, y + bd, z1), p(x + bw, y, z1)],
          shade(c, dark ? 0.72 : 0.78));
      // front face (y+bd plane)
      poly([p(x, y + bd, z0), p(x + bw, y + bd, z0), p(x + bw, y + bd, z1), p(x, y + bd, z1)],
          shade(c, dark ? 0.86 : 0.90));
      // top
      poly([p(x, y, z1), p(x + bw, y, z1), p(x + bw, y + bd, z1), p(x, y + bd, z1)],
          shade(c, dark ? 1.04 : 1.10));
    }

    void line(Offset a, Offset b, Color c, double width) {
      canvas.drawLine(
          a,
          b,
          Paint()
            ..color = c
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round);
    }

    void glow(Offset c, double r, Color color, double alpha) {
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = color.withValues(alpha: alpha)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 16),
      );
    }

    // ---- Palette: warm amber/green habit-tracker family (ui_ux_pro_max),
    // one wall darker than the other, floor darker than walls.
    final wallLTop = dark ? const Color(0xFF46584C) : const Color(0xFFDEEAD2);
    final wallLBot = dark ? const Color(0xFF37463C) : const Color(0xFFC6DAB6);
    final wallRTop = dark ? const Color(0xFF5C4450) : const Color(0xFFF8E4D1);
    final wallRBot = dark ? const Color(0xFF4A3742) : const Color(0xFFF1CFB0);
    final floorC = dark ? const Color(0xFF7A5436) : const Color(0xFFE4B982);
    final slabL = dark ? const Color(0xFF54381F) : const Color(0xFFC28C5A);
    final slabR = dark ? const Color(0xFF46301B) : const Color(0xFFB37F50);
    final wood = dark ? const Color(0xFF9A683F) : const Color(0xFFC79C6A);
    final woodDark = dark ? const Color(0xFF7A5128) : const Color(0xFFA87C4C);
    final cream = dark ? const Color(0xFFE8DCC4) : const Color(0xFFFFF6E3);

    // ---- Walls (left = x0 plane, right = y0 plane) with wainscot + baseboard.
    gradPoly([p(0, 0, 1), p(0, 1, 1), p(0, 1), p(0, 0)], wallLTop, wallLBot);
    gradPoly([p(0, 0, 1), p(1, 0, 1), p(1, 0), p(0, 0)], wallRTop, wallRBot);
    // Wainscot band + chair rail.
    poly([p(0, 0, 0.30), p(0, 1, 0.30), p(0, 1), p(0, 0)], shade(wallLBot, 0.92), stroke: false);
    poly([p(0, 0, 0.30), p(1, 0, 0.30), p(1, 0), p(0, 0)], shade(wallRBot, 0.92), stroke: false);
    line(p(0, 0, 0.30), p(0, 1, 0.30), shade(wallLBot, 0.78), 2.4);
    line(p(0, 0, 0.30), p(1, 0, 0.30), shade(wallRBot, 0.78), 2.4);
    line(p(0, 0, 0.045), p(0, 1, 0.045), shade(wallLBot, 0.72), 3.2);
    line(p(0, 0, 0.045), p(1, 0, 0.045), shade(wallRBot, 0.72), 3.2);
    // Corner shading: corners darker than the middle.
    gradPoly([p(0, 0, 1), p(0, 0.16, 1), p(0, 0.16), p(0, 0)],
        Colors.black.withValues(alpha: 0.10), Colors.black.withValues(alpha: 0.16));
    gradPoly([p(0, 0, 1), p(0.16, 0, 1), p(0.16, 0), p(0, 0)],
        Colors.black.withValues(alpha: 0.10), Colors.black.withValues(alpha: 0.16));

    // Ambient occlusion where walls meet floor: grounds the furniture.
    poly([p(0, 0, 0.07), p(0, 1, 0.07), p(0, 1), p(0, 0)],
        Colors.black.withValues(alpha: dark ? 0.18 : 0.07), stroke: false);
    poly([p(0, 0, 0.07), p(1, 0, 0.07), p(1, 0), p(0, 0)],
        Colors.black.withValues(alpha: dark ? 0.18 : 0.07), stroke: false);

    // ---- Left wall decor: mihrab arch over the prayer corner, frames, clock.
    {
      // Arch outline in the x=0 plane (y across, z up).
      final arch = Path();
      const y0 = 0.60, y1 = 0.94, zBase = 0.34, zSpring = 0.72, zTop = 0.94;
      arch.moveTo(p(0, y0, zBase).dx, p(0, y0, zBase).dy);
      arch.lineTo(p(0, y0, zSpring).dx, p(0, y0, zSpring).dy);
      for (var i = 1; i <= 10; i++) {
        final t = i / 10;
        final y = y0 + (y1 - y0) * t;
        final z = zSpring + (zTop - zSpring) * math.sin(t * math.pi);
        arch.lineTo(p(0, y, z).dx, p(0, y, z).dy);
      }
      arch.lineTo(p(0, y1, zBase).dx, p(0, y1, zBase).dy);
      canvas.drawPath(
          arch,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6
            ..color = const Color(0xFF2E7D6B).withValues(alpha: 0.75));
      // Hanging lantern inside the arch; glows with fard progress.
      final lampTop = p(0, 0.77, 0.88);
      final lampC = p(0.03, 0.77, 0.66);
      line(lampTop, Offset(lampC.dx, lampC.dy - h * 0.028), woodDark, 1.6);
      if (prayer > 0) {
        glow(lampC, w * 0.13, const Color(0xFFF5B841),
            0.14 + 0.30 * prayer * (0.75 + 0.25 * breath));
      }
      final lantern = Path()
        ..moveTo(lampC.dx, lampC.dy - h * 0.030)
        ..lineTo(lampC.dx + w * 0.026, lampC.dy - h * 0.012)
        ..lineTo(lampC.dx + w * 0.020, lampC.dy + h * 0.026)
        ..lineTo(lampC.dx - w * 0.020, lampC.dy + h * 0.026)
        ..lineTo(lampC.dx - w * 0.026, lampC.dy - h * 0.012)
        ..close();
      canvas.drawPath(
          lantern,
          fill(prayer > 0
              ? const Color(0xFFFFD98A)
              : (dark ? const Color(0xFF8A7B5C) : const Color(0xFFE3D5B8))));
      canvas.drawPath(lantern, edge);
      line(Offset(lampC.dx - w * 0.020, lampC.dy + h * 0.026),
          Offset(lampC.dx, lampC.dy + h * 0.040), woodDark, 1.6);
      line(Offset(lampC.dx + w * 0.020, lampC.dy + h * 0.026),
          Offset(lampC.dx, lampC.dy + h * 0.040), woodDark, 1.6);
    }
    // Framed geometric print + small frame on the left wall.
    void frameL(double y, double z, double fw, double fh, Color art) {
      poly([p(0, y, z), p(0, y + fw, z), p(0, y + fw, z + fh), p(0, y, z + fh)], woodDark);
      poly([p(0, y + 0.018, z + 0.018), p(0, y + fw - 0.018, z + 0.018),
          p(0, y + fw - 0.018, z + fh - 0.018), p(0, y + 0.018, z + fh - 0.018)], cream,
          stroke: false);
      final c = p(0, y + fw / 2, z + fh / 2);
      final r = w * fw * 0.20;
      final diamond = Path()
        ..moveTo(c.dx, c.dy - r)
        ..lineTo(c.dx + r * 0.62, c.dy)
        ..lineTo(c.dx, c.dy + r)
        ..lineTo(c.dx - r * 0.62, c.dy)
        ..close();
      canvas.drawPath(diamond, fill(art));
      canvas.drawCircle(c, r * 0.28, fill(cream));
    }

    frameL(0.12, 0.60, 0.20, 0.29, const Color(0xFF2E7D6B));
    // Wall clock on the left wall.
    {
      final c = p(0, 0.45, 0.62);
      canvas.drawOval(
          Rect.fromCenter(center: c, width: w * 0.075, height: h * 0.062), fill(cream));
      canvas.drawOval(
          Rect.fromCenter(center: c, width: w * 0.075, height: h * 0.062),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4
            ..color = woodDark);
      final hourAng = (hour % 12) / 12 * 2 * math.pi - math.pi / 2;
      line(c, Offset(c.dx + math.cos(hourAng) * w * 0.020, c.dy + math.sin(hourAng) * h * 0.017),
          ink, 2.4);
      line(c, Offset(c.dx + w * 0.012, c.dy - h * 0.020), ink, 1.8);
      canvas.drawCircle(c, 2, fill(ink));
    }

    // Hanging plant trailing down the left wall's front edge.
    {
      final pot = p(0.035, 0.915, 0.90);
      box(0.0, 0.88, 0.07, 0.07, 0.07, const Color(0xFFB56545), z0: 0.86, castShadow: false);
      for (var v = 0; v < 3; v++) {
        final sway = (breath - 0.5) * 0.012 * (v - 1);
        final top = Offset(pot.dx + (v - 1) * w * 0.020, pot.dy + h * 0.01);
        final end = Offset(top.dx - w * 0.012 + sway * w, top.dy + h * (0.16 + v * 0.045));
        final vine = Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(top.dx - w * 0.030, top.dy + h * 0.09, end.dx, end.dy);
        canvas.drawPath(vine, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..color = const Color(0xFF3E7C4F).withValues(alpha: 0.85));
        for (var i = 1; i <= 4; i++) {
          final t = i / 5;
          final leaf = Offset.lerp(top, end, t)!;
          canvas.drawOval(
              Rect.fromCenter(center: Offset(leaf.dx - w * 0.014 * t, leaf.dy),
                  width: w * 0.026, height: h * 0.016),
              fill(i.isOdd ? const Color(0xFF4E9A5F) : const Color(0xFF35704A)));
        }
      }
    }

    // ---- Window on the right wall: sky follows the hour, curtains sway.
    {
      const wx0 = 0.10, wx1 = 0.42, wz0 = 0.34, wz1 = 0.92;
      final night = hour < 5 || hour >= 19;
      final dawn = hour >= 5 && hour < 7;
      final sunset = hour >= 16 && hour < 19;
      final skyTop = night
          ? const Color(0xFF1E2A4A)
          : dawn
              ? const Color(0xFFF2B880)
              : sunset
                  ? const Color(0xFFF08A4B)
                  : const Color(0xFF9FD3E8);
      final skyBot = night
          ? const Color(0xFF33477A)
          : dawn
              ? const Color(0xFFFBE3C2)
              : sunset
                  ? const Color(0xFFFBD9A8)
                  : const Color(0xFFDFF3FA);
      // Frame + sill.
      poly([p(wx0 - 0.025, 0, wz0 - 0.03), p(wx1 + 0.025, 0, wz0 - 0.03),
          p(wx1 + 0.025, 0, wz1 + 0.03), p(wx0 - 0.025, 0, wz1 + 0.03)], woodDark);
      gradPoly([p(wx0, 0, wz0), p(wx1, 0, wz0), p(wx1, 0, wz1), p(wx0, 0, wz1)], skyTop, skyBot);
      canvas.save();
      canvas.clipPath(Path()
        ..moveTo(p(wx0, 0, wz0).dx, p(wx0, 0, wz0).dy)
        ..lineTo(p(wx1, 0, wz0).dx, p(wx1, 0, wz0).dy)
        ..lineTo(p(wx1, 0, wz1).dx, p(wx1, 0, wz1).dy)
        ..lineTo(p(wx0, 0, wz1).dx, p(wx0, 0, wz1).dy)
        ..close());
      if (night) {
        final moon = p(0.34, 0, 0.80);
        canvas.drawCircle(moon, w * 0.030, fill(const Color(0xFFF6EBC8)));
        canvas.drawCircle(Offset(moon.dx + w * 0.016, moon.dy - h * 0.008), w * 0.026,
            fill(skyTop));
        for (final (sx, sz) in [(0.16, 0.84), (0.24, 0.74), (0.30, 0.88), (0.14, 0.66), (0.38, 0.66)]) {
          canvas.drawCircle(p(sx, 0, sz), 1.6, fill(Colors.white.withValues(alpha: 0.85)));
        }
      } else {
        final sunZ = dawn || sunset ? 0.52 : 0.78;
        final sun = p(0.33, 0, sunZ);
        glow(sun, w * 0.09, const Color(0xFFF5B841), 0.35);
        canvas.drawCircle(sun, w * 0.030, fill(const Color(0xFFFFC94D)));
        // Clouds drifting with breath.
        for (final (cx, cz, s) in [(0.18, 0.80, 1.0), (0.30, 0.66, 0.7)]) {
          final c = p(cx + 0.012 * breath, 0, cz);
          final cloud = fill(Colors.white.withValues(alpha: 0.85));
          canvas.drawOval(
              Rect.fromCenter(center: c, width: w * 0.085 * s, height: h * 0.028 * s), cloud);
          canvas.drawOval(
              Rect.fromCenter(
                  center: Offset(c.dx + w * 0.02 * s, c.dy - h * 0.010 * s),
                  width: w * 0.055 * s,
                  height: h * 0.026 * s),
              cloud);
        }
      }
      // Distant rooftops + a minaret silhouette.
      final sil = night ? const Color(0xFF16203C) : const Color(0xFF7FA8B8).withValues(alpha: 0.8);
      poly([p(wx0, 0, wz0), p(0.20, 0, wz0), p(0.20, 0, 0.46), p(wx0, 0, 0.42)], sil, stroke: false);
      poly([p(0.20, 0, wz0), p(0.30, 0, wz0), p(0.30, 0, 0.50), p(0.20, 0, 0.46)], sil, stroke: false);
      poly([p(0.30, 0, wz0), p(wx1, 0, wz0), p(wx1, 0, 0.44), p(0.30, 0, 0.50)], sil, stroke: false);
      poly([p(0.145, 0, wz0), p(0.165, 0, wz0), p(0.165, 0, 0.66), p(0.145, 0, 0.66)], sil,
          stroke: false);
      poly([p(0.140, 0, 0.66), p(0.170, 0, 0.66), p(0.155, 0, 0.74)], sil, stroke: false);
      canvas.restore();
      // Mullions.
      line(p((wx0 + wx1) / 2, 0, wz0), p((wx0 + wx1) / 2, 0, wz1), woodDark, 3);
      line(p(wx0, 0, (wz0 + wz1) / 2), p(wx1, 0, (wz0 + wz1) / 2), woodDark, 3);
      // Curtains: wavy inner edge, sway with breath.
      for (final side in [0, 1]) {
        final cx = side == 0 ? wx0 - 0.01 : wx1 + 0.01;
        final dir = side == 0 ? 1.0 : -1.0;
        final sway = 0.008 * breath * dir;
        final curtain = Path()
          ..moveTo(p(cx, 0, wz1 + 0.05).dx, p(cx, 0, wz1 + 0.05).dy)
          ..lineTo(p(cx + dir * 0.075, 0, wz1 + 0.05).dx, p(cx + dir * 0.075, 0, wz1 + 0.05).dy);
        for (var i = 1; i <= 6; i++) {
          final t = i / 6;
          final z = wz1 + 0.05 - t * (wz1 - wz0 + 0.02);
          final wave = math.sin(t * math.pi * 3) * 0.012 + sway * t;
          final pt = p(cx + dir * (0.075 - 0.02 * t) + wave, 0, z);
          curtain.lineTo(pt.dx, pt.dy);
        }
        curtain
          ..lineTo(p(cx, 0, wz0 - 0.01).dx, p(cx, 0, wz0 - 0.01).dy)
          ..close();
        canvas.drawPath(
            curtain, fill(dark ? const Color(0xFF8A5A4A) : const Color(0xFFF3C6A5)));
        canvas.drawPath(curtain, edge);
      }
      // Curtain rod + sill plant.
      line(p(wx0 - 0.05, 0, wz1 + 0.055), p(wx1 + 0.05, 0, wz1 + 0.055), woodDark, 3.4);
      canvas.drawCircle(p(wx0 - 0.055, 0, wz1 + 0.055), 4, fill(woodDark));
      canvas.drawCircle(p(wx1 + 0.055, 0, wz1 + 0.055), 4, fill(woodDark));
      box(0.40, 0.0, 0.09, 0.07, 0.07, const Color(0xFFB56545),
          z0: wz0 - 0.10, castShadow: false);
      _plant(canvas, p(0.445, 0.035, wz0 - 0.03), w, h, breath, scale: 0.75);
      // Cool light shaft pooling on the floor by day.
      if (!night) {
        poly([p(0.14, 0.02), p(0.40, 0.02), p(0.58, 0.42), p(0.30, 0.42)],
            const Color(0xFFFFE9B8).withValues(alpha: sunset || dawn ? 0.20 : 0.13),
            stroke: false);
        for (var i = 0; i < 7; i++) {
          final mx = 0.20 + (i * 37 % 30) / 100;
          final my = 0.08 + (i * 53 % 28) / 100;
          final tw = 0.35 + 0.65 * ((breath + i * 0.17) % 1.0);
          canvas.drawCircle(p(mx, my, 0.18 + (i % 3) * 0.10), 1.5,
              fill(const Color(0xFFFFE9B8).withValues(alpha: 0.35 * tw)));
        }
      }
    }

    // ---- Floor slab + planks with grain.
    poly([p(0, 1), p(1, 1), p(1, 1, -0.13), p(0, 1, -0.13)], slabL);
    poly([p(1, 0), p(1, 1), p(1, 1, -0.13), p(1, 0, -0.13)], slabR);
    poly([p(0, 0), p(1, 0), p(1, 1), p(0, 1)], floorC);
    for (var i = 0; i < 7; i++) {
      final t0 = i / 7, t1 = (i + 1) / 7;
      if (i.isOdd) {
        poly([p(t0, 0), p(t1, 0), p(t1, 1), p(t0, 1)], shade(floorC, 0.95), stroke: false);
      }
      line(p(t0, 0), p(t0, 1), shade(floorC, 0.80).withValues(alpha: 0.55), 1.3);
      // Plank joints, staggered.
      final jy = ((i * 37) % 10) / 10;
      line(p(t0, jy), p(t1, jy), shade(floorC, 0.80).withValues(alpha: 0.45), 1.2);
    }
    // Warm pool of lamplight in the middle.
    glow(p(0.5, 0.55), w * 0.34, const Color(0xFFF5B841), dark ? 0.09 : 0.05);

    // ---- Rug: iso diamond, border pattern, fringe.
    {
      List<Offset> diamond(double inset) => [
            p(0.30 + inset, 0.52 + inset),
            p(0.74 - inset, 0.52 + inset),
            p(0.74 - inset, 0.94 - inset),
            p(0.30 + inset, 0.94 - inset),
          ];
      poly(diamond(0), dark ? const Color(0xFF8A5F4A) : const Color(0xFFF0DDBE));
      poly(diamond(0.035), dark ? const Color(0xFF7A5240) : const Color(0xFFE8C9A0), stroke: false);
      poly(diamond(0.07), dark ? const Color(0xFF8A5F4A) : const Color(0xFFF0DDBE), stroke: false);
      final rugLine = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..color = const Color(0xFFB56545).withValues(alpha: 0.65);
      final inner = Path()..addPolygon(diamond(0.07), true);
      canvas.drawPath(inner, rugLine);
      // Centre medallion.
      final c = p(0.52, 0.73);
      for (final r in [0.055, 0.038]) {
        final med = Path()
          ..moveTo(c.dx, c.dy - h * r)
          ..lineTo(c.dx + w * r * 0.9, c.dy)
          ..lineTo(c.dx, c.dy + h * r)
          ..lineTo(c.dx - w * r * 0.9, c.dy)
          ..close();
        canvas.drawPath(med, rugLine);
      }
      // Fringe on the front edge.
      for (var i = 0; i <= 12; i++) {
        final t = i / 12;
        final a = Offset.lerp(p(0.30, 0.94), p(0.74, 0.94), t)!;
        line(a, Offset(a.dx - w * 0.008, a.dy + h * 0.012),
            const Color(0xFFD9B98A).withValues(alpha: 0.9), 1.6);
      }
    }

    // ---- Bookshelf against the right wall, books on its front face.
    {
      const bx = 0.50, bw = 0.32, bd = 0.17, bh = 0.84;
      box(bx, 0.015, bw, bd, bh, wood);
      // Muted earthy spines: the shelf reads as texture, not a rainbow.
      const spines = [
        0xFFB56545, 0xFF5B7C99, 0xFF6C8C5F, 0xFFD9A441, 0xFF8A6FA8,
        0xFFC08552, 0xFF4E8577, 0xFFA85D68, 0xFF64748B, 0xFF7A8C4F,
      ];
      for (var shelf = 0; shelf < 4; shelf++) {
        final zBase = 0.06 + shelf * 0.20;
        // Shelf cavity + board.
        poly([p(bx + 0.025, bd + 0.016, zBase), p(bx + bw - 0.025, bd + 0.016, zBase),
            p(bx + bw - 0.025, bd + 0.016, zBase + 0.175), p(bx + 0.025, bd + 0.016, zBase + 0.175)],
            shade(wood, 0.62), stroke: false);
        var cx = bx + 0.04;
        var i = 0;
        while (cx < bx + bw - 0.07) {
          final bookW = 0.026 + ((i * 13 + shelf * 7) % 3) * 0.008;
          final bookH = 0.125 + ((i * 7 + shelf * 3) % 3) * 0.016;
          final lean = (shelf == 1 && i == 5) ? 0.018 : 0.0;
          poly([
            p(cx, bd + 0.018, zBase + 0.012),
            p(cx + bookW, bd + 0.018, zBase + 0.012),
            p(cx + bookW + lean, bd + 0.018, zBase + 0.012 + bookH),
            p(cx + lean, bd + 0.018, zBase + 0.012 + bookH),
          ], Color(spines[(i + shelf * 3) % spines.length]));
          // Spine band.
          line(p(cx + lean * 0.8, bd + 0.019, zBase + bookH * 0.78),
              p(cx + bookW + lean * 0.8, bd + 0.019, zBase + bookH * 0.78),
              Colors.white.withValues(alpha: 0.55), 1.4);
          cx += bookW + 0.006;
          i++;
        }
        // A horizontal stack + tiny plant break the rows.
        if (shelf == 2) {
          for (var s = 0; s < 3; s++) {
            poly([
              p(bx + bw - 0.13, bd + 0.018, zBase + 0.012 + s * 0.028),
              p(bx + bw - 0.045, bd + 0.018, zBase + 0.012 + s * 0.028),
              p(bx + bw - 0.045, bd + 0.018, zBase + 0.038 + s * 0.028),
              p(bx + bw - 0.13, bd + 0.018, zBase + 0.038 + s * 0.028),
            ], Color(spines[(s * 4 + 1) % spines.length]));
          }
        }
      }
      // Plant + framed photo on top.
      box(bx + 0.02, 0.05, 0.08, 0.08, 0.07, const Color(0xFFB56545), z0: bh, castShadow: false);
      _plant(canvas, p(bx + 0.06, 0.09, bh + 0.07), w, h, breath, scale: 0.8);
      for (var v = 0; v < 2; v++) {
        final top = p(bx + 0.10 + v * 0.03, 0.13, bh + 0.05);
        final end = Offset(top.dx + w * 0.010, top.dy + h * (0.13 + v * 0.05));
        canvas.drawPath(
            Path()
              ..moveTo(top.dx, top.dy)
              ..quadraticBezierTo(top.dx + w * 0.028, top.dy + h * 0.07, end.dx, end.dy),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.8
              ..color = const Color(0xFF3E7C4F).withValues(alpha: 0.8));
        for (var i = 1; i <= 3; i++) {
          final leaf = Offset.lerp(top, end, i / 4)!;
          canvas.drawOval(
              Rect.fromCenter(center: leaf, width: w * 0.024, height: h * 0.015),
              fill(const Color(0xFF4E9A5F)));
        }
      }
      poly([p(bx + 0.26, 0.06, bh), p(bx + 0.36, 0.06, bh), p(bx + 0.36, 0.06, bh + 0.13),
          p(bx + 0.26, 0.06, bh + 0.13)], woodDark);
      poly([p(bx + 0.275, 0.061, bh + 0.015), p(bx + 0.345, 0.061, bh + 0.015),
          p(bx + 0.345, 0.061, bh + 0.115), p(bx + 0.275, 0.061, bh + 0.115)],
          const Color(0xFF9FD3E8), stroke: false);
      canvas.drawCircle(p(bx + 0.325, 0.062, bh + 0.085), w * 0.012, fill(const Color(0xFFFFC94D)));
    }

    // ---- Prayer corner: patterned mat, mushaf on rehal, tasbih, cushion.
    {
      List<Offset> matQuad(double inset) => [
            p(0.05 + inset, 0.60 + inset),
            p(0.34 - inset, 0.60 + inset),
            p(0.34 - inset, 0.97 - inset),
            p(0.05 + inset, 0.97 - inset),
          ];
      shadow(0.05, 0.60, 0.29, 0.37, alpha: 0.10);
      poly(matQuad(0), const Color(0xFF256B5C));
      poly(matQuad(0.025), const Color(0xFF2E7D6B), stroke: false);
      poly(matQuad(0.05), const Color(0xFF35917B), stroke: false);
      // Mihrab arch woven into the mat head.
      final arch = Path();
      for (var i = 0; i <= 12; i++) {
        final t = i / 12;
        final pt = p(0.10 + 0.19 * t, 0.66 + 0.10 * math.sin(t * math.pi));
        if (i == 0) {
          arch.moveTo(pt.dx, pt.dy);
        } else {
          arch.lineTo(pt.dx, pt.dy);
        }
      }
      canvas.drawPath(
          arch,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..color = const Color(0xFFF3D9A4).withValues(alpha: 0.9));
      for (var i = 0; i <= 8; i++) {
        final t = i / 8;
        final a = Offset.lerp(p(0.05, 0.97), p(0.34, 0.97), t)!;
        line(a, Offset(a.dx - w * 0.007, a.dy + h * 0.010),
            const Color(0xFFF3D9A4).withValues(alpha: 0.85), 1.5);
      }
      // Rehal (X stand) + open mushaf.
      final standBase = p(0.195, 0.80);
      line(Offset(standBase.dx - w * 0.045, standBase.dy),
          Offset(standBase.dx + w * 0.030, standBase.dy - h * 0.055), woodDark, 3.4);
      line(Offset(standBase.dx + w * 0.045, standBase.dy),
          Offset(standBase.dx - w * 0.030, standBase.dy - h * 0.055), woodDark, 3.4);
      final bookC = Offset(standBase.dx, standBase.dy - h * 0.062);
      poly([
        Offset(bookC.dx - w * 0.062, bookC.dy - h * 0.010),
        bookC,
        Offset(bookC.dx, bookC.dy + h * 0.030),
        Offset(bookC.dx - w * 0.062, bookC.dy + h * 0.018),
      ], cream);
      poly([
        bookC,
        Offset(bookC.dx + w * 0.062, bookC.dy - h * 0.010),
        Offset(bookC.dx + w * 0.062, bookC.dy + h * 0.018),
        Offset(bookC.dx, bookC.dy + h * 0.030),
      ], shade(cream, 0.94));
      for (var i = 0; i < 3; i++) {
        final ly = bookC.dy + h * (0.002 + i * 0.009);
        line(Offset(bookC.dx - w * 0.052, ly - h * 0.006), Offset(bookC.dx - w * 0.010, ly + h * 0.004),
            ink.withValues(alpha: 0.45), 1.3);
        line(Offset(bookC.dx + w * 0.010, ly + h * 0.004), Offset(bookC.dx + w * 0.052, ly - h * 0.006),
            ink.withValues(alpha: 0.45), 1.3);
      }
      // Tasbih beads looped on the mat.
      final tasbihC = p(0.11, 0.90);
      for (var i = 0; i < 14; i++) {
        final ang = i / 14 * 2 * math.pi;
        canvas.drawCircle(
            Offset(tasbihC.dx + math.cos(ang) * w * 0.030,
                tasbihC.dy + math.sin(ang) * h * 0.014),
            2.4,
            fill(const Color(0xFF8A5A2B)));
      }
      // Brass incense burner beside the mat, one thin smoke curl.
      final inc = p(0.30, 0.90);
      canvas.drawOval(Rect.fromCenter(center: inc, width: w * 0.045, height: h * 0.016),
          fill(const Color(0xFFB98A3E)));
      canvas.drawOval(
          Rect.fromCenter(center: Offset(inc.dx, inc.dy - h * 0.010),
              width: w * 0.034, height: h * 0.013),
          fill(const Color(0xFFD9A441)));
      final smoke = Path()
        ..moveTo(inc.dx, inc.dy - h * 0.018)
        ..quadraticBezierTo(inc.dx - w * 0.010, inc.dy - h * 0.055,
            inc.dx + w * 0.004, inc.dy - h * (0.085 + 0.012 * breath));
      canvas.drawPath(smoke, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..color = ink.withValues(alpha: 0.20));
    }

    // ---- Work desk: legs, top, monitor with code, keyboard, lamp, chair.
    {
      const dx = 0.24, dw = 0.32, dy = 0.23, dd = 0.23, dh = 0.29;
      shadow(dx, dy, dw, dd);
      // Legs + drawer unit.
      box(dx + 0.02, dy + 0.02, 0.035, 0.035, dh - 0.04, woodDark, castShadow: false);
      box(dx + 0.02, dy + dd - 0.055, 0.035, 0.035, dh - 0.04, woodDark, castShadow: false);
      box(dx + dw - 0.16, dy + 0.02, 0.14, dd - 0.04, dh - 0.04, wood, castShadow: false);
      for (var i = 0; i < 2; i++) {
        final z0 = 0.05 + i * 0.11;
        poly([p(dx + dw - 0.145, dy + dd - 0.018, z0), p(dx + dw - 0.035, dy + dd - 0.018, z0),
            p(dx + dw - 0.035, dy + dd - 0.018, z0 + 0.09), p(dx + dw - 0.145, dy + dd - 0.018, z0 + 0.09)],
            shade(wood, 0.94), stroke: false);
        line(p(dx + dw - 0.11, dy + dd - 0.017, z0 + 0.045),
            p(dx + dw - 0.07, dy + dd - 0.017, z0 + 0.045), woodDark, 2.6);
      }
      // Desktop slab.
      box(dx, dy, dw, dd, 0.04, wood, z0: dh - 0.04, castShadow: false);
      // Monitor: screen plane facing the chair, code lines, stand.
      final monY = dy + 0.10;
      poly([p(dx + 0.09, monY, dh), p(dx + 0.30, monY, dh), p(dx + 0.30, monY, dh + 0.32),
          p(dx + 0.09, monY, dh + 0.32)], const Color(0xFF22303E));
      poly([p(dx + 0.104, monY + 0.004, dh + 0.024), p(dx + 0.286, monY + 0.004, dh + 0.024),
          p(dx + 0.286, monY + 0.004, dh + 0.296), p(dx + 0.104, monY + 0.004, dh + 0.296)],
          dark ? const Color(0xFF2C4A5E) : const Color(0xFFBFE0EE), stroke: false);
      const codeColors = [0xFF2E7D6B, 0xFFD97706, 0xFF5B7C99];
      for (var i = 0; i < 5; i++) {
        final z = dh + 0.25 - i * 0.042;
        final indent = (i % 3) * 0.025;
        final len = 0.10 + ((i * 29) % 4) * 0.028;
        line(p(dx + 0.135 + indent, monY + 0.006, z),
            p(dx + 0.135 + indent + len, monY + 0.006, z),
            Color(codeColors[i % codeColors.length]).withValues(alpha: 0.65), 3);
      }
      box(dx + 0.20, monY - 0.01, 0.04, 0.05, 0.05, const Color(0xFF22303E),
          z0: dh, castShadow: false);
      // Keyboard + mouse + mug + notebook.
      box(dx + 0.13, dy + 0.17, 0.20, 0.06, 0.018, cream, z0: dh, castShadow: false);
      for (var r = 0; r < 2; r++) {
        for (var i = 0; i < 7; i++) {
          final kx = dx + 0.145 + i * 0.026;
          final ky = dy + 0.182 + r * 0.024;
          poly([p(kx, ky, dh + 0.019), p(kx + 0.018, ky, dh + 0.019),
              p(kx + 0.018, ky + 0.016, dh + 0.019), p(kx, ky + 0.016, dh + 0.019)],
              shade(cream, 0.92), stroke: false);
        }
      }
      _mug(canvas, p(dx + 0.055, dy + 0.19, dh), w, h, const Color(0xFFB03A5B));
      poly([p(dx + 0.03, dy + 0.05, dh + 0.002), p(dx + 0.09, dy + 0.05, dh + 0.002),
          p(dx + 0.09, dy + 0.11, dh + 0.002), p(dx + 0.03, dy + 0.11, dh + 0.002)], cream,
          stroke: false);
      line(p(dx + 0.04, dy + 0.07, dh + 0.004), p(dx + 0.08, dy + 0.07, dh + 0.004),
          ink.withValues(alpha: 0.4), 1.4);
      line(p(dx + 0.04, dy + 0.09, dh + 0.004), p(dx + 0.075, dy + 0.09, dh + 0.004),
          ink.withValues(alpha: 0.4), 1.4);
      // Wood grain on the desktop + the lamp's warm pool on it.
      for (var i = 0; i < 3; i++) {
        final gy = dy + 0.045 + i * 0.07;
        line(p(dx + 0.02, gy, dh + 0.001), p(dx + dw - 0.02, gy + 0.012, dh + 0.001),
            shade(wood, 0.82).withValues(alpha: 0.35), 1.2);
      }
      canvas.drawOval(
          Rect.fromCenter(center: p(dx + 0.13, dy + 0.13, dh + 0.002),
              width: w * 0.20, height: h * 0.055),
          fill(const Color(0xFFF5B841).withValues(alpha: 0.13 + 0.04 * breath)));
      // Desk lamp with warm glow (the room's main light).
      final lampBase = p(dx + 0.045, dy + 0.045, dh);
      canvas.drawOval(
          Rect.fromCenter(center: lampBase, width: w * 0.045, height: h * 0.016),
          fill(const Color(0xFF37474F)));
      final lampHead = Offset(lampBase.dx + w * 0.055, lampBase.dy - h * 0.105);
      line(lampBase, Offset(lampBase.dx + w * 0.012, lampBase.dy - h * 0.075),
          const Color(0xFF37474F), 3.2);
      line(Offset(lampBase.dx + w * 0.012, lampBase.dy - h * 0.075), lampHead,
          const Color(0xFF37474F), 3.2);
      glow(lampHead, w * 0.11, const Color(0xFFF5B841), 0.16 + 0.05 * breath);
      final shadePath = Path()
        ..moveTo(lampHead.dx - w * 0.012, lampHead.dy - h * 0.022)
        ..lineTo(lampHead.dx + w * 0.030, lampHead.dy - h * 0.006)
        ..lineTo(lampHead.dx + w * 0.018, lampHead.dy + h * 0.020)
        ..lineTo(lampHead.dx - w * 0.026, lampHead.dy + h * 0.006)
        ..close();
      canvas.drawPath(shadePath, fill(const Color(0xFFD97706)));
      canvas.drawPath(shadePath, edge);
      canvas.drawCircle(Offset(lampHead.dx + w * 0.004, lampHead.dy + h * 0.010), w * 0.011,
          fill(const Color(0xFFFFD98A)));
      // Chair: seat, back, stem, five-star base.
      const cx = 0.32, cy = 0.49;
      shadow(cx, cy, 0.17, 0.17, alpha: 0.13);
      final stemBase = p(cx + 0.085, cy + 0.085);
      for (var i = 0; i < 5; i++) {
        final ang = i / 5 * 2 * math.pi + 0.4;
        final foot = Offset(stemBase.dx + math.cos(ang) * w * 0.045,
            stemBase.dy + math.sin(ang) * h * 0.020);
        line(Offset(stemBase.dx, stemBase.dy - h * 0.012), foot, const Color(0xFF37474F), 3);
        canvas.drawCircle(foot, 3.2, fill(const Color(0xFF263238)));
      }
      line(stemBase, Offset(stemBase.dx, stemBase.dy - h * 0.075), const Color(0xFF546E7A), 4.5);
      box(cx + 0.015, cy + 0.015, 0.13, 0.13, 0.045, const Color(0xFF546E7A),
          z0: 0.20, castShadow: false);
      // Backrest plane behind the seat.
      poly([p(cx + 0.02, cy + 0.01, 0.25), p(cx + 0.14, cy + 0.01, 0.25),
          p(cx + 0.14, cy + 0.01, 0.49), p(cx + 0.02, cy + 0.01, 0.49)],
          const Color(0xFF46545F));
      poly([p(cx + 0.035, cy + 0.012, 0.28), p(cx + 0.125, cy + 0.012, 0.28),
          p(cx + 0.125, cy + 0.012, 0.46), p(cx + 0.035, cy + 0.012, 0.46)],
          const Color(0xFF5D6D7E), stroke: false);
    }

    // ---- Coffee counter: cabinets, kettle, cezve, cups, water bottle.
    {
      const kx = 0.72, kw = 0.26, ky = 0.36, kd = 0.22, kh = 0.40;
      box(kx, ky, kw, kd, kh, wood);
      // Cabinet doors on the front face.
      for (var i = 0; i < 2; i++) {
        final x0 = kx + 0.025 + i * 0.125;
        poly([p(x0, ky + kd + 0.002, 0.05), p(x0 + 0.105, ky + kd + 0.002, 0.05),
            p(x0 + 0.105, ky + kd + 0.002, kh - 0.07), p(x0, ky + kd + 0.002, kh - 0.07)],
            shade(wood, 1.08), stroke: false);
        canvas.drawCircle(p(x0 + 0.09, ky + kd + 0.004, kh - 0.13), 2.6, fill(woodDark));
      }
      // Countertop slab.
      box(kx - 0.012, ky - 0.012, kw + 0.024, kd + 0.024, 0.03, wood,
          z0: kh, castShadow: false);
      final top = kh + 0.03;
      for (var i = 0; i < 3; i++) {
        final gy = ky + 0.04 + i * 0.07;
        line(p(kx + 0.01, gy, top + 0.001), p(kx + kw - 0.01, gy + 0.010, top + 0.001),
            shade(wood, 0.82).withValues(alpha: 0.32), 1.2);
      }
      // Kettle: body, spout, handle, lid knob.
      final kettle = p(kx + 0.075, ky + 0.09, top);
      final kBody = Path()
        ..moveTo(kettle.dx - w * 0.034, kettle.dy)
        ..quadraticBezierTo(kettle.dx - w * 0.040, kettle.dy - h * 0.045,
            kettle.dx - w * 0.020, kettle.dy - h * 0.058)
        ..lineTo(kettle.dx + w * 0.020, kettle.dy - h * 0.058)
        ..quadraticBezierTo(kettle.dx + w * 0.040, kettle.dy - h * 0.045,
            kettle.dx + w * 0.034, kettle.dy)
        ..close();
      canvas.drawPath(kBody, fill(const Color(0xFFB56545)));
      canvas.drawPath(kBody, edge);
      final spout = Path()
        ..moveTo(kettle.dx - w * 0.030, kettle.dy - h * 0.038)
        ..lineTo(kettle.dx - w * 0.058, kettle.dy - h * 0.062)
        ..lineTo(kettle.dx - w * 0.046, kettle.dy - h * 0.030)
        ..close();
      canvas.drawPath(spout, fill(const Color(0xFFB56545)));
      canvas.drawArc(
          Rect.fromCenter(
              center: Offset(kettle.dx + w * 0.012, kettle.dy - h * 0.058),
              width: w * 0.055,
              height: h * 0.050),
          math.pi * 1.05,
          math.pi * 0.95,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.2
            ..color = const Color(0xFF263238));
      canvas.drawCircle(Offset(kettle.dx, kettle.dy - h * 0.064), 3.4, fill(woodDark));
      // Steam curls rising and fading with breath.
      for (final (sx, phase) in [(kx + 0.045, 0.0), (kx + 0.185, 0.5)]) {
        final base = p(sx, ky + 0.10, top + 0.10);
        final rise = (breath + phase) % 1.0;
        final steamPaint = Paint()
          ..color = ink.withValues(alpha: 0.20 * (1 - rise * 0.6))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round;
        final path = Path()
          ..moveTo(base.dx, base.dy)
          ..quadraticBezierTo(base.dx - w * 0.012, base.dy - h * 0.030,
              base.dx + w * 0.004, base.dy - h * (0.045 + 0.02 * rise))
          ..quadraticBezierTo(base.dx + w * 0.016, base.dy - h * (0.065 + 0.02 * rise),
              base.dx + w * 0.002, base.dy - h * (0.085 + 0.025 * rise));
        canvas.drawPath(path, steamPaint);
      }
      // Cezve + two cups + water bottle.
      final cezve = p(kx + 0.165, ky + 0.13, top);
      final cezveBody = Path()
        ..moveTo(cezve.dx - w * 0.020, cezve.dy)
        ..lineTo(cezve.dx - w * 0.014, cezve.dy - h * 0.042)
        ..lineTo(cezve.dx + w * 0.014, cezve.dy - h * 0.042)
        ..lineTo(cezve.dx + w * 0.020, cezve.dy)
        ..close();
      canvas.drawPath(cezveBody, fill(const Color(0xFFB56545)));
      canvas.drawPath(cezveBody, edge);
      line(Offset(cezve.dx + w * 0.014, cezve.dy - h * 0.036),
          Offset(cezve.dx + w * 0.052, cezve.dy - h * 0.058), woodDark, 3.2);
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(cezve.dx, cezve.dy - h * 0.042),
              width: w * 0.028,
              height: h * 0.009),
          fill(const Color(0xFF4E2A1A)));
      _mug(canvas, p(kx + 0.225, ky + 0.16, top), w, h, const Color(0xFF2E7D6B));
      _mug(canvas, p(kx + 0.19, ky + 0.19, top), w, h, const Color(0xFFD97706), scale: 0.85);
      // Water bottle with level.
      final bottle = p(kx + 0.035, ky + 0.185, top);
      final bottleRect = Rect.fromCenter(
          center: Offset(bottle.dx, bottle.dy - h * 0.038),
          width: w * 0.034,
          height: h * 0.076);
      canvas.drawRRect(RRect.fromRectAndRadius(bottleRect, const Radius.circular(7)),
          fill(const Color(0xFFBFE0EE).withValues(alpha: 0.85)));
      canvas.drawRRect(
          RRect.fromRectAndRadius(
              Rect.fromLTRB(bottleRect.left, bottleRect.top + bottleRect.height * 0.35,
                  bottleRect.right, bottleRect.bottom),
              const Radius.circular(7)),
          fill(const Color(0xFF4FA8C9).withValues(alpha: 0.8)));
      canvas.drawRect(
          Rect.fromCenter(
              center: Offset(bottle.dx, bottle.dy - h * 0.082),
              width: w * 0.016,
              height: h * 0.014),
          fill(const Color(0xFF2471A3)));
    }

    // ---- Walk/fitness mat front strip: stripes, dumbbells, footprints.
    {
      List<Offset> matQuad(double inset) => [
            p(0.32 + inset, 0.82 + inset),
            p(0.68 - inset, 0.82 + inset),
            p(0.68 - inset, 0.985 - inset),
            p(0.32 + inset, 0.985 - inset),
          ];
      shadow(0.32, 0.82, 0.36, 0.165, alpha: 0.10);
      poly(matQuad(0), const Color(0xFF8B7BB0));
      poly(matQuad(0.018), const Color(0xFF9A8ABC), stroke: false);
      for (var i = 1; i < 4; i++) {
        final t = i / 4;
        line(Offset.lerp(p(0.32, 0.82), p(0.68, 0.82), t)!,
            Offset.lerp(p(0.32, 0.985), p(0.68, 0.985), t)!,
            Colors.white.withValues(alpha: 0.18), 2);
      }
      final steps = (fitness * 6).ceil();
      for (var i = 0; i < steps && i < 6; i++) {
        final t = i / 5;
        canvas.drawOval(
          Rect.fromCenter(
            center: p(0.37 + 0.26 * t, 0.905 + (i.isOdd ? 0.028 : -0.028)),
            width: w * 0.030,
            height: h * 0.015,
          ),
          fill(Colors.white.withValues(alpha: 0.8)),
        );
      }
      // Dumbbells resting at the mat edge.
      for (final (dbx, dby) in [(0.345, 0.795)]) {
        final c = p(dbx, dby);
        line(Offset(c.dx - w * 0.026, c.dy), Offset(c.dx + w * 0.026, c.dy),
            const Color(0xFF37474F), 4);
        for (final s in [-1, 1]) {
          canvas.drawRRect(
              RRect.fromRectAndRadius(
                  Rect.fromCenter(
                      center: Offset(c.dx + s * w * 0.028, c.dy),
                      width: w * 0.016,
                      height: h * 0.034),
                  const Radius.circular(3)),
              fill(const Color(0xFF263238)));
        }
      }
    }

    // ---- Snack corner: fridge with magnets, side table, fruit bowl, jar.
    {
      const fx = 0.845, fw = 0.145, fy = 0.04, fd = 0.20, fh = 0.78;
      box(fx, fy, fw, fd, fh, const Color(0xFFE4ECEF));
      // Door split + handles on the front face.
      line(p(fx + 0.012, fy + fd + 0.002, fh * 0.62), p(fx + fw - 0.012, fy + fd + 0.002, fh * 0.62),
          const Color(0xFF9FB4C2), 2.2);
      line(p(fx + fw - 0.035, fy + fd + 0.004, fh * 0.66), p(fx + fw - 0.035, fy + fd + 0.004, fh * 0.80),
          const Color(0xFF7E97A8), 3.4);
      line(p(fx + fw - 0.035, fy + fd + 0.004, fh * 0.34), p(fx + fw - 0.035, fy + fd + 0.004, fh * 0.56),
          const Color(0xFF7E97A8), 3.4);
      // Magnets + a pinned note.
      for (final (mx, mz, c) in [
        (0.035, 0.82, 0xFFC08552), (0.07, 0.74, 0xFF6C8C5F),
      ]) {
        canvas.drawCircle(p(fx + mx, fy + fd + 0.004, fh * mz), 3.4, fill(Color(c)));
      }
      poly([p(fx + 0.075, fy + fd + 0.003, fh * 0.70), p(fx + 0.135, fy + fd + 0.003, fh * 0.70),
          p(fx + 0.135, fy + fd + 0.003, fh * 0.86), p(fx + 0.075, fy + fd + 0.003, fh * 0.86)],
          cream, stroke: false);
      line(p(fx + 0.085, fy + fd + 0.004, fh * 0.80), p(fx + 0.125, fy + fd + 0.004, fh * 0.80),
          ink.withValues(alpha: 0.4), 1.4);
      line(p(fx + 0.085, fy + fd + 0.004, fh * 0.75), p(fx + 0.118, fy + fd + 0.004, fh * 0.75),
          ink.withValues(alpha: 0.4), 1.4);
      // Side table + fruit bowl + cookie jar.
      box(0.84, 0.88, 0.12, 0.12, 0.27, wood);
      final bowlC = p(0.90, 0.94, 0.27);
      final bowl = Path()
        ..moveTo(bowlC.dx - w * 0.052, bowlC.dy)
        ..quadraticBezierTo(bowlC.dx, bowlC.dy + h * 0.045, bowlC.dx + w * 0.052, bowlC.dy)
        ..close();
      canvas.drawPath(bowl, fill(const Color(0xFFB56545)));
      canvas.drawPath(bowl, edge);
      for (final (dx, dy, c) in [
        (-0.028, -0.012, 0xFFC05B4D), (0.0, -0.021, 0xFFD9A441),
        (0.028, -0.012, 0xFF7A9A5B), (0.002, -0.030, 0xFFE0B45C),
      ]) {
        canvas.drawCircle(Offset(bowlC.dx + w * dx, bowlC.dy + h * dy), w * 0.016, fill(Color(c)));
        canvas.drawCircle(Offset(bowlC.dx + w * dx - 2, bowlC.dy + h * dy - 2), 2,
            fill(Colors.white.withValues(alpha: 0.55)));
      }
    }

    // ---- Beanbag + floor plant, front-left foreground.
    {
      final bb = p(0.10, 0.92);
      canvas.drawOval(Rect.fromCenter(center: bb, width: w * 0.17, height: h * 0.075),
          fill(const Color(0xFFC97B5A)));
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(bb.dx - w * 0.015, bb.dy - h * 0.028),
              width: w * 0.15,
              height: h * 0.075),
          fill(const Color(0xFFD98E6A)));
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(bb.dx - w * 0.015, bb.dy - h * 0.038),
              width: w * 0.085,
              height: h * 0.040),
          fill(const Color(0xFFC97B5A)));
    }
    box(0.915, 0.66, 0.075, 0.075, 0.10, const Color(0xFFB56545));
    _plant(canvas, p(0.952, 0.697, 0.10), w, h, breath, scale: 0.8);
    box(0.03, 0.30, 0.075, 0.075, 0.10, const Color(0xFF9C6B3A));
    _plant(canvas, p(0.067, 0.337, 0.10), w, h, breath, scale: 1.0);

    // ---- Cat asleep on the rug, breathing.
    {
      final cat = p(0.10, 0.92) + Offset(0, -h * 0.040);
      final breathe = 1 + 0.03 * breath;
      canvas.drawOval(
          Rect.fromCenter(
              center: Offset(cat.dx, cat.dy + h * 0.006),
              width: w * 0.115,
              height: h * 0.030),
          fill(const Color(0xFF4A2E18).withValues(alpha: 0.14)));
      canvas.drawOval(
          Rect.fromCenter(center: cat, width: w * 0.105 * breathe, height: h * 0.048 * breathe),
          fill(const Color(0xFFE8A15C)));
      // Stripes.
      for (var i = 0; i < 3; i++) {
        final sx = cat.dx - w * 0.02 + i * w * 0.022;
        line(Offset(sx, cat.dy - h * 0.020), Offset(sx + w * 0.006, cat.dy - h * 0.004),
            const Color(0xFFC97B3A), 2.6);
      }
      // Head tucked in, ears, closed eye.
      final head = Offset(cat.dx + w * 0.048, cat.dy - h * 0.008);
      for (final s in [-1, 1]) {
        final ear = Path()
          ..moveTo(head.dx + s * w * 0.016 - w * 0.008, head.dy - h * 0.016)
          ..lineTo(head.dx + s * w * 0.020, head.dy - h * 0.034)
          ..lineTo(head.dx + s * w * 0.016 + w * 0.010, head.dy - h * 0.014)
          ..close();
        canvas.drawPath(ear, fill(const Color(0xFFE8A15C)));
      }
      canvas.drawCircle(head, w * 0.026, fill(const Color(0xFFF0B878)));
      canvas.drawArc(
          Rect.fromCenter(
              center: Offset(head.dx + w * 0.010, head.dy),
              width: w * 0.020,
              height: h * 0.012),
          0.15 * math.pi,
          0.7 * math.pi,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.8
            ..color = const Color(0xFF7A4A22));
      // Tail curled around, tip twitching with breath.
      final tail = Path()
        ..moveTo(cat.dx - w * 0.050, cat.dy + h * 0.010)
        ..quadraticBezierTo(cat.dx - w * 0.075, cat.dy + h * 0.030,
            cat.dx - w * 0.030, cat.dy + h * (0.034 + 0.004 * breath));
      canvas.drawPath(
          tail,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 5
            ..strokeCap = StrokeCap.round
            ..color = const Color(0xFFE8A15C));
    }

    // ---- The inhabitant: small, simple, standing by the liveliest corner.
    _person(canvas, p(anchor.dx, anchor.dy), w, h, breath);

    // ---- String lights across the back corner; lit share = day progress.
    {
      final a = p(0.02, 0.98, 0.97);
      final b = p(0.98, 0.02, 0.97);
      final mid = Offset((a.dx + b.dx) / 2, math.max(a.dy, b.dy) + h * 0.040);
      final wire = Path()
        ..moveTo(a.dx, a.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, b.dx, b.dy);
      canvas.drawPath(
          wire,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = ink.withValues(alpha: 0.30));
      for (var i = 0; i < 9; i++) {
        final t = (i + 0.5) / 9;
        // Quadratic bezier point.
        final q = Offset(
          (1 - t) * (1 - t) * a.dx + 2 * (1 - t) * t * mid.dx + t * t * b.dx,
          (1 - t) * (1 - t) * a.dy + 2 * (1 - t) * t * mid.dy + t * t * b.dy,
        );
        final lit = overall > 0 && i < (overall * 9).ceil();
        final twinkle = 0.75 + 0.25 * math.sin(breath * math.pi * 2 + i * 1.7);
        line(q, Offset(q.dx, q.dy + h * 0.012), ink.withValues(alpha: 0.5), 1.4);
        if (lit) glow(Offset(q.dx, q.dy + h * 0.022), w * 0.035, const Color(0xFFF5B841), 0.22 * twinkle);
        canvas.drawCircle(
          Offset(q.dx, q.dy + h * 0.022),
          w * (lit ? 0.0115 : 0.0085),
          fill(lit ? const Color(0xFFFFD98A) : ink.withValues(alpha: 0.28)),
        );
      }
    }
  }

  /// Potted plant: layered leaves as rotated ellipses, swaying gently.
  void _plant(Canvas canvas, Offset base, double w, double h, double breath,
      {double scale = 1}) {
    final sway = (breath - 0.5) * 0.03;
    const greens = [Color(0xFF2E8B57), Color(0xFF3DA35D), Color(0xFF25704A), Color(0xFF57B06B)];
    for (var i = 0; i < 9; i++) {
      final ang = -math.pi / 2 + (i - 4) * 0.34 + sway;
      final len = h * (0.055 + (i % 3) * 0.016) * scale;
      final tip = Offset(base.dx + math.cos(ang) * len * 0.85, base.dy + math.sin(ang) * len);
      final midPt = Offset.lerp(base, tip, 0.55)!;
      canvas.save();
      canvas.translate(midPt.dx, midPt.dy);
      canvas.rotate(ang + math.pi / 2);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: w * 0.026 * scale, height: len * 0.95),
        Paint()..color = greens[i % greens.length],
      );
      canvas.restore();
      canvas.drawLine(
          base,
          tip,
          Paint()
            ..color = const Color(0xFF25704A).withValues(alpha: 0.7)
            ..strokeWidth = 1.6);
    }
  }

  void _mug(Canvas canvas, Offset base, double w, double h, Color c, {double scale = 1}) {
    final rect = Rect.fromCenter(
        center: Offset(base.dx, base.dy - h * 0.020 * scale),
        width: w * 0.042 * scale,
        height: h * 0.040 * scale);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(5)), Paint()..color = c);
    canvas.drawArc(
        Rect.fromCenter(
            center: Offset(rect.right + w * 0.008 * scale, rect.center.dy),
            width: w * 0.026 * scale,
            height: h * 0.026 * scale),
        -math.pi / 2,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = c);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(base.dx, rect.top + 1), width: rect.width * 0.92, height: h * 0.010 * scale),
        Paint()..color = const Color(0xFF4E2A1A));
  }

  /// The inhabitant: chibi-simple so he belongs in the flat iso box —
  /// sweater, jeans, cap, gentle bob. No face detail beyond a smile.
  void _person(Canvas canvas, Offset feet, double w, double h, double breath) {
    final bob = math.sin(breath * math.pi * 2) * h * 0.0025;
    final f = Offset(feet.dx, feet.dy + bob);
    final u = h / 132; // person unit
    // Shadow stays on the floor while he bobs.
    canvas.drawOval(
        Rect.fromCenter(center: feet, width: w * 0.085, height: h * 0.020),
        Paint()..color = const Color(0xFF4A2E18).withValues(alpha: 0.20));
    final skin = const Color(0xFFE8B48C);
    final sweater = const Color(0xFF357A68);
    final jeans = const Color(0xFF3D5A80);
    void limb(Offset a, Offset b, Color c, double width) {
      canvas.drawLine(
          a,
          b,
          Paint()
            ..color = c
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round);
    }

    final hip = Offset(f.dx, f.dy - 7.2 * u);
    // Legs mid-step + shoes.
    limb(hip, Offset(f.dx - 2.4 * u, f.dy - 0.6 * u), jeans, 3.4 * u);
    limb(hip, Offset(f.dx + 2.8 * u, f.dy - 1.4 * u), jeans, 3.4 * u);
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(f.dx - 2.8 * u, f.dy - 0.4 * u), width: 3.6 * u, height: 1.7 * u),
        Paint()..color = const Color(0xFFF3E3C8));
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(f.dx + 3.4 * u, f.dy - 1.2 * u), width: 3.6 * u, height: 1.7 * u),
        Paint()..color = const Color(0xFFF3E3C8));
    // Torso: rounded sweater with a stripe.
    final torso = RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(f.dx, f.dy - 10.6 * u), width: 7.6 * u, height: 7.4 * u),
        Radius.circular(3.2 * u));
    canvas.drawRRect(torso, Paint()..color = sweater);
    canvas.save();
    canvas.clipRRect(torso);
    canvas.drawRect(
        Rect.fromLTWH(f.dx - 3.8 * u, f.dy - 9.4 * u, 7.6 * u, 1.5 * u),
        Paint()..color = const Color(0xFFF5B841));
    canvas.restore();
    // Arms swinging opposite the step.
    final swing = math.sin(breath * math.pi * 2) * 0.8 * u;
    limb(Offset(f.dx - 3.4 * u, f.dy - 13.2 * u),
        Offset(f.dx - 5.0 * u, f.dy - 8.6 * u + swing), sweater, 2.9 * u);
    limb(Offset(f.dx + 3.4 * u, f.dy - 13.2 * u),
        Offset(f.dx + 5.0 * u, f.dy - 8.6 * u - swing), sweater, 2.9 * u);
    canvas.drawCircle(Offset(f.dx - 5.0 * u, f.dy - 8.4 * u + swing), 1.5 * u,
        Paint()..color = skin);
    canvas.drawCircle(Offset(f.dx + 5.0 * u, f.dy - 8.4 * u - swing), 1.5 * u,
        Paint()..color = skin);
    // Head, cap, beard, smile.
    final head = Offset(f.dx, f.dy - 17.4 * u);
    canvas.drawCircle(head, 3.9 * u, Paint()..color = skin);
    canvas.drawArc(
        Rect.fromCenter(center: Offset(head.dx, head.dy + 1.1 * u), width: 6.4 * u, height: 5.6 * u),
        0.15 * math.pi,
        0.7 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2 * u
          ..color = const Color(0xFF4A3220));
    canvas.drawArc(
        Rect.fromCenter(center: head, width: 8.2 * u, height: 7.6 * u),
        math.pi * 1.02,
        math.pi * 0.96,
        false,
        Paint()..color = const Color(0xFFD97706));
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(head.dx + 3.4 * u, head.dy - 2.2 * u), width: 4.6 * u, height: 1.5 * u),
        Paint()..color = const Color(0xFFB95F04));
    canvas.drawCircle(Offset(head.dx - 1.4 * u, head.dy - 0.2 * u), 0.42 * u,
        Paint()..color = const Color(0xFF263238));
    canvas.drawCircle(Offset(head.dx + 1.4 * u, head.dy - 0.2 * u), 0.42 * u,
        Paint()..color = const Color(0xFF263238));
    canvas.drawArc(
        Rect.fromCenter(
            center: Offset(head.dx, head.dy + 0.9 * u), width: 3.0 * u, height: 2.2 * u),
        0.2 * math.pi,
        0.6 * math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.55 * u
          ..color = const Color(0xFF7A4A22));
    // Rosy cheeks.
    canvas.drawCircle(Offset(head.dx - 2.5 * u, head.dy + 1.0 * u), 0.85 * u,
        Paint()..color = const Color(0xFFF2A65A).withValues(alpha: 0.55));
    canvas.drawCircle(Offset(head.dx + 2.5 * u, head.dy + 1.0 * u), 0.85 * u,
        Paint()..color = const Color(0xFFF2A65A).withValues(alpha: 0.55));
  }

  @override
  bool shouldRepaint(_RoomPainter old) =>
      old.prayer != prayer ||
      old.fitness != fitness ||
      old.overall != overall ||
      old.breath != breath ||
      old.dark != dark ||
      old.hour != hour ||
      old.anchor != anchor ||
      old.ink != ink;
}
