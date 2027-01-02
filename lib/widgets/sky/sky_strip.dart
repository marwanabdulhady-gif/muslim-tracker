import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hijri/hijri_calendar.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/day_light.dart';
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/prayer_schedule.dart';
import '../../logic/seasonal_resolver.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ai/ai_widgets.dart';
import '../illustrations/base.dart';
import '../illustrations/coach_pose.dart';
import '../illustrations/figures.dart';
import '../journal/ink_text.dart';
import '../ui/motion.dart';
import '../illustrations/flipbook.dart';
import '../illustrations/sheep_pet.dart';

/// The hour outside, in layers of cut paper: the sky in sheets around the sun
/// or tonight's moon, a city, and in front the coach's roof.
///
/// The coach does what the hour is for. The five lanterns are the day's
/// prayers, lit as they're recorded, and the plant grows with each glass of
/// water.
class SkyStrip extends ConsumerWidget {
  static const height = 204.0, lowHeight = 128.0;

  /// Only the sky and the city, for pages that need the room.
  final bool low;
  const SkyStrip({super.key, this.low = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final around = ref.watch(ambienceProvider), light = around.light;
    final moonDay = tonightsMoon(light, currentTime(ref));
    if (low) return ExcludeSemantics(child: SkyPicture(light: light, moonDay: moonDay));
    final (prayers, water) = ref.watch(dailyEntryProvider.select((e) => (e.prayerStatus, e.waterIntake)));
    final picture = ExcludeSemantics(
      child: SkyPicture(
        light: light,
        moonDay: moonDay,
        roof: Roof(
          lanterns: [for (final k in fardPrayers) prayers[k]?.fard == true],
          water: water,
          season: around.season,
          sheep: around.sheep ? around : null,
          resting: around.resting,
          coach: coachFigure(ref),
          mood: moodForToday(ref),
          look: ref.watch(coachLookProvider),
        ),
      ),
    );
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final says = ref.watch(asksNameProvider)
        ? AppLocalizations.of(context).get('companionAskName', her: her)
        : ref.watch(openingProvider)?.of(lang, her: her);
    return LayoutBuilder(
      builder: (context, box) => Stack(children: [
        picture,
        Positioned(
          left: 14,
          width: box.maxWidth * 0.78 - 44,
          top: 84,
          height: 104,
          child: AnimatedSwitcher(
            duration: AppMotion.medium,
            child: says == null
                ? const SizedBox.shrink()
                : SkySpeech(key: ValueKey(says), text: says, onTap: () => ref.read(showNoteProvider.notifier).state++),
          ),
        ),
      ]),
    );
  }
}

/// The day of the Hijri month whose moon is up. That day turns at Maghrib.
int tonightsMoon(DayLight light, DateTime now) => HijriCalendar.fromDate(
      light.part == DayPart.maghrib || light.part == DayPart.isha ? now.add(const Duration(days: 1)) : now,
    ).hDay;

/// The coach's own figure for the user.
FigureStyle coachFigure(WidgetRef ref) => switch (ref.watch(userRoleProvider)) {
      UserRole.adultFemale => FigureStyle.woman,
      UserRole.child => FigureStyle.kid,
      _ => FigureStyle.man,
    };

/// What the coach on the roof is saying, on a slip of paper. Tapping it goes
/// to the note where it can be answered.
class SkySpeech extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  final bool coachOnLeft;
  final int lines;
  const SkySpeech({super.key, required this.text, required this.onTap, this.coachOnLeft = false, this.lines = 3});

  @override
  Widget build(BuildContext context) => Align(
        alignment: coachOnLeft ? Alignment.centerLeft : Alignment.centerRight,
        child: Semantics(
          button: true,
          child: TapScale(
            onTap: onTap,
            child: CustomPaint(
              painter: _SpeechPainter(coachOnLeft),
              child: Padding(
                padding: EdgeInsets.fromLTRB(coachOnLeft ? 24 : 14, 9, coachOnLeft ? 14 : 24, 10),
                child: InkText(
                  text,
                  maxLines: lines,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleMedium?.copyWith(color: const Color(0xFF2E2614), height: 1.35),
                ),
              ),
            ),
          ),
        ),
      ).animate().fadeIn(delay: 500.ms, duration: 260.ms).scaleXY(begin: 0.7, delay: 500.ms, duration: 420.ms, curve: Curves.easeOutBack, alignment: coachOnLeft ? Alignment.centerLeft : Alignment.centerRight);
}

class _SpeechPainter extends CustomPainter {
  final bool flipped;
  _SpeechPainter(this.flipped);

  @override
  void paint(Canvas canvas, Size size) {
    if (flipped) {
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    const tail = 11.0;
    final body = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, size.width - tail, size.height), const Radius.circular(15)));
    final y = size.height / 2;
    final tip = Path()
      ..moveTo(size.width - tail - 1, y - 9)
      ..quadraticBezierTo(size.width - tail + 3, y - 1, size.width, y + 3)
      ..quadraticBezierTo(size.width - tail + 2, y + 5, size.width - tail - 1, y + 8)
      ..close();
    _sheet(canvas, Path.combine(PathOperation.union, body, tip), const Color(0xFFFFFBF2), from: const Offset(0, 2), edge: 0.6);
  }

  @override
  bool shouldRepaint(_SpeechPainter old) => old.flipped != flipped;
}

/// What's on the coach's roof.
class Roof {
  final List<bool> lanterns;
  final int water; // glasses
  final FigureStyle coach;
  final CoachMood mood;
  final CoachLook look;

  /// Hung between the lanterns.
  final SeasonalEvent season;

  /// Paper flowers on the rope instead of lanterns waiting to be lit.
  final bool resting;

  /// The Eid sheep beside the coach, while it's here.
  final Ambience? sheep;

  /// Where the coach and the plant are, across the picture; no plant if null.
  final double coachAt;
  final double? plantAt;

  const Roof({
    required this.lanterns,
    required this.water,
    required this.coach,
    required this.mood,
    this.look = const CoachLook(),
    this.season = SeasonalEvent.none,
    this.resting = false,
    this.sheep,
    this.coachAt = 0.78,
    this.plantAt = 0.10,
  });
}

class SkyPicture extends StatefulWidget {
  final DayLight light;
  final int moonDay; // day of the Hijri month
  final Roof? roof;
  final double? height;

  /// The coach was tapped; it waves back either way.
  final VoidCallback? onCoach;
  const SkyPicture({super.key, required this.light, required this.moonDay, this.roof, this.height, this.onCoach});

  @override
  State<SkyPicture> createState() => _SkyPictureState();
}

class _SkyPictureState extends State<SkyPicture> with FlipbookState {
  static const _pages = 960; // until the clouds are back where they began
  final _litAt = <int, int>{}; // lantern: the frame it was lit in
  bool _greeted = false;

  int get _frame => page.value % _pages;

  @override
  void didUpdateWidget(SkyPicture old) {
    super.didUpdateWidget(old);
    final was = old.roof?.lanterns, now = widget.roof?.lanterns;
    if (was == null || now == null) return;
    for (var i = 0; i < now.length; i++) {
      if (now[i] && !was[i]) _litAt[i] = _frame;
      if (!now[i]) _litAt.remove(i);
    }
  }

  void _poke() {
    HapticFeedback.lightImpact();
    widget.onCoach?.call();
    setState(() => _greeted = true);
    Future.delayed(coachLoop * 0.8, () {
      if (mounted) setState(() => _greeted = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final light = widget.light, roof = widget.roof;
    final paper = context.palette.paper;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    Widget moving(CustomPainter Function(int frame) painter) => RepaintBoundary(
          child: AnimatedBuilder(
            animation: page,
            builder: (context, _) => CustomPaint(painter: painter(still ? 40 : _frame)),
          ),
        );
    final height = widget.height ?? (roof == null ? SkyStrip.lowHeight : SkyStrip.height);
    return SizedBox(
      height: height,
      width: double.infinity,
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, box) => Stack(
            fit: StackFit.expand,
            children: [
              RepaintBoundary(child: CustomPaint(painter: _SheetsPainter(light, widget.moonDay))),
              moving((f) => _DriftPainter(light, f, _pages, roof != null)),
              RepaintBoundary(child: CustomPaint(painter: _CityPainter(light, paper, roof != null))),
              if (roof != null) ...[
                Positioned(
                  left: box.maxWidth * roof.coachAt - 62,
                  top: height * _wallTop - 106,
                  child: GestureDetector(
                    onTap: _poke,
                    child: Illustration(
                      key: ValueKey((_greeted, roof.mood)),
                      painter: _cutOut(coachPainter(roof.coach, mood: _greeted ? CoachMood.wave : roof.mood, sky: const Color(0x00000000), look: roof.look)),
                      color: coachColor,
                      size: 124,
                      period: coachLoop,
                      smooth: true,
                      still: coachStill,
                    ),
                  ),
                ),
                if (roof.sheep case final around?)
                  Positioned(
                    left: box.maxWidth * roof.coachAt + 48 - SheepPet.box.width * 0.45,
                    top: height * _wallTop - SheepPet.box.height * 0.8 + 6,
                    child: SheepPet(around: around, scale: 0.8, hops: _greeted),
                  ),
                IgnorePointer(child: RepaintBoundary(child: CustomPaint(painter: _RoofPainter(light, paper)))),
                IgnorePointer(child: moving((f) => _LanternsPainter(light, roof, Map.of(_litAt), rtl, f))),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A figure cut out of white paper, with a thin border left around it.
IlloPainterFn _cutOut(IlloPainterFn figure) => (canvas, size, t, done, c) {
      canvas.saveLayer(
        null,
        Paint()
          ..colorFilter = const ColorFilter.mode(Color(0xFFFFFBF2), BlendMode.srcIn)
          ..imageFilter = ui.ImageFilter.dilate(radiusX: 1.5, radiusY: 1.5),
      );
      figure(canvas, size, t, done, c);
      canvas.restore();
      figure(canvas, size, t, done, c);
    };

// ---------------------------------------------------------------- paper

const _shade = Color(0xFF1B2240);

Color _mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

/// The darkest paper of the hour.
Color _deep(DayLight l) => _mix(const Color(0xFF35507A), const Color(0xFF141B38), l.stars);

/// One sheet of cut paper: its shadow on the sheets behind, the sheet, and the
/// lighter cut edge. A moving sheet has a plain shadow, which is cheap to draw
/// again and again.
void _sheet(Canvas c, Path p, Color color, {double lift = 1, Offset from = const Offset(0, -2), double edge = 0.35, bool moves = false}) {
  final shadow = Paint()..color = _shade.withValues(alpha: moves ? 0.14 : 0.26);
  if (!moves) shadow.maskFilter = MaskFilter.blur(BlurStyle.normal, 3.2 * lift);
  c.drawPath(p.shift(from * lift), shadow);
  c.drawPath(p, Paint()..color = color);
  c.drawPath(
    p,
    Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.9
      ..color = _mix(color, Colors.white, 0.55).withValues(alpha: edge),
  );
}

Path _union(Path a, Path b) => Path.combine(PathOperation.union, a, b);

/// Where the sun or the moon stands.
Offset _orb(DayLight l, Size s) {
  final u = l.sun ?? l.moon ?? 0.5;
  return Offset(s.width * (0.12 + 0.76 * u), s.height * (0.62 - 0.40 * math.sin(math.pi * u)));
}

/// Sheets of sky with a hole cut around the sun, each deeper one lighter.
class _SheetsPainter extends CustomPainter {
  final DayLight l;
  final int moonDay;
  _SheetsPainter(this.l, this.moonDay);

  Path _ring(Offset c, double r, int seed) {
    final p = Path();
    for (var i = 0; i <= 72; i++) {
      final a = i * math.pi / 36;
      final d = r * (1 + 0.035 * math.sin(a * 3 + seed * 1.7) + 0.022 * math.sin(a * 5 + seed));
      final o = c + Offset(math.cos(a) * d * 1.12, math.sin(a) * d);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    return p..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    final o = _orb(l, size), near = _mix(l.skyLow, Colors.white, 0.12 * (1 - l.stars));
    canvas.drawRect(Offset.zero & size, Paint()..color = l.skyTop);
    const n = 5;
    for (var i = 0; i < n; i++) {
      _sheet(canvas, _ring(o, 250 - i * 47.0, i), _mix(l.skyTop, near, Curves.easeOut.transform((i + 1) / n)), lift: 1.5, from: Offset.zero, edge: 0.28);
    }
    if (l.sun case final double u) {
      final low = (u - 0.5).abs() * 2;
      _sheet(canvas, Path()..addOval(Rect.fromCircle(center: o, radius: 21)), _mix(const Color(0xFFFFF0B8), const Color(0xFFFFC56B), low), from: Offset.zero, edge: 0.9);
    } else {
      _sheet(canvas, moonShape(o, 18, moonDay), const Color(0xFFFFEFC2), from: Offset.zero, edge: 0.9);
    }
  }

  @override
  bool shouldRepaint(_SheetsPainter old) => old.l != l || old.moonDay != moonDay;
}

/// Stars, clouds and birds, and the call to prayer from the minaret.
class _DriftPainter extends CustomPainter {
  final DayLight l;
  final int frame, frames;
  final bool roof;
  _DriftPainter(this.l, this.frame, this.frames, this.roof);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height, t = frame / 10, day = 1 - l.stars, loop = frame / frames;
    if (l.stars > 0.05) {
      final r = math.Random(8), o = _orb(l, size);
      for (var i = 0; i < 30; i++) {
        final p = Offset(r.nextDouble() * w, r.nextDouble() * h * 0.55);
        final z = (1 + r.nextDouble() * 2) * (0.75 + 0.25 * math.sin(t * 1.3 + i));
        if ((p - o).distance < 32) continue;
        final star = Path();
        for (var k = 0; k < 8; k++) {
          final q = p + Offset.fromDirection(k * math.pi / 4, k.isEven ? z * 1.5 : z * 0.45);
          k == 0 ? star.moveTo(q.dx, q.dy) : star.lineTo(q.dx, q.dy);
        }
        canvas.drawPath(star..close(), Paint()..color = const Color(0xFFFFE9B0).withValues(alpha: l.stars * 0.9));
      }
    }
    final cloud = _mix(_mix(l.skyTop, const Color(0xFF7A86B4), 0.5), _mix(l.skyLow, Colors.white, 0.75), day);
    for (final (at, y, z, laps) in [(0.12, 0.22, 0.9, 1), (0.62, 0.36, 0.72, 2), (0.9, 0.15, 0.58, 1)]) {
      final c = Offset(((at + loop * laps) % 1.0) * (w + 140) - 70, h * y);
      var p = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: c.translate(0, 6 * z), width: 78 * z, height: 13 * z), Radius.circular(7 * z)));
      for (final (dx, dy, r) in [(-14.0, 0.0, 12.0), (6.0, -5.0, 16.0), (22.0, 2.0, 9.0)]) {
        p = _union(p, Path()..addOval(Rect.fromCircle(center: c + Offset(dx, dy) * z, radius: r * z)));
      }
      _sheet(canvas, p, cloud, from: const Offset(0, 2.4), moves: true);
    }
    // birds leave in the morning and come home before Maghrib
    if (l.stars < 0.4) {
      final u = (t % 32) / 24;
      for (var i = 0; i < 3 && u < 1; i++) {
        final b = Offset(u * (w + 80) - 40 - i * 13, h * 0.32 - 12 * math.sin(u * 3) + (i == 1 ? -7 : 2));
        final f = math.sin(t * 7 + i) * 4;
        canvas.drawPath(
          Path()
            ..moveTo(b.dx - 7, b.dy - f)
            ..quadraticBezierTo(b.dx - 2, b.dy - 2, b.dx, b.dy)
            ..quadraticBezierTo(b.dx + 2, b.dy - 2, b.dx + 7, b.dy - f)
            ..quadraticBezierTo(b.dx, b.dy + 1, b.dx - 7, b.dy - f),
          Paint()..color = _deep(l).withValues(alpha: 0.75),
        );
      }
    }
    if (l.adhan) {
      final k = roof ? 1.0 : _CityPainter.lowScale;
      final from = Offset(w * _CityPainter.mosque + 62 * k, h * 0.88 - 92 * k);
      for (var i = 0; i < 3; i++) {
        final u = (t / 2.2 + i / 3) % 1;
        canvas.drawCircle(
          from,
          8 + u * 34,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = _mix(Colors.white, const Color(0xFFFFDF9A), l.stars).withValues(alpha: 0.7 * (1 - u)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_DriftPainter old) => old.frame != frame || old.l != l;
}

void _dome(Path p, double x, double base, double w, double h, {bool finial = true}) {
  final r = w / 2;
  p.addPath(
      Path()
        ..moveTo(x - r * .92, base)
        ..cubicTo(x - r * 1.25, base - h * .5, x - r * .5, base - h * .72, x, base - h)
        ..cubicTo(x + r * .5, base - h * .72, x + r * 1.25, base - h * .5, x + r * .92, base)
        ..close(),
      Offset.zero);
  if (finial) {
    p.addRect(Rect.fromCenter(center: Offset(x, base - h - 3), width: 1.3, height: 8));
    p.addOval(Rect.fromCircle(center: Offset(x, base - h - 7), radius: 1.8));
  }
}


void _minaret(Path p, double x, double base, double w, double h) {
  p.addRect(Rect.fromLTRB(x - w / 2, base - h, x + w / 2, base));
  p.addRect(Rect.fromLTRB(x - w * .85, base - h * .62, x + w * .85, base - h * .62 + 3));
  p.addRect(Rect.fromLTRB(x - w * .85, base - h, x + w * .85, base - h + 3));
  p.addRect(Rect.fromLTRB(x - w * .33, base - h - 9, x + w * .33, base - h));
  _dome(p, x, base - h - 8, w * .9, 10, finial: false);
  p.addRect(Rect.fromCenter(center: Offset(x, base - h - 20), width: 1.2, height: 7));
}


Path _hill(Size s, double y, double amp, double phase) {
  final p = Path()..moveTo(-10, s.height + 10);
  for (double x = -10; x <= s.width + 10; x += 6) {
    p.lineTo(x, y + amp * math.sin(x / s.width * 4.4 + phase) + amp * .3 * math.sin(x / s.width * 11 + phase));
  }
  return p
    ..lineTo(s.width + 10, s.height + 10)
    ..close();
}


Path _palm(Offset b, double z, double sway) {
  final top = b + Offset(5 * z + sway, -52 * z);
  var p = Path()
    ..moveTo(b.dx - 3.4 * z, b.dy + 4)
    ..quadraticBezierTo(b.dx + 4 * z, b.dy - 24 * z, top.dx - 1.8 * z, top.dy)
    ..lineTo(top.dx + 1.8 * z, top.dy)
    ..quadraticBezierTo(b.dx + 9 * z, b.dy - 24 * z, b.dx + 3.4 * z, b.dy + 4)
    ..close();
  for (final (dx, dy) in [(-30.0, 8.0), (-25.0, -9.0), (-9.0, -19.0), (12.0, -18.0), (27.0, -6.0), (29.0, 11.0), (-17.0, 19.0), (16.0, 20.0)]) {
    final e = top + Offset(dx * z + sway, dy * z);
    final m = Offset((top.dx + e.dx) / 2, math.min(top.dy, e.dy) - 4 * z);
    final n = Offset(-(e - top).dy, (e - top).dx) / (e - top).distance * 4.2 * z;
    p = _union(
        p,
        Path()
          ..moveTo(top.dx, top.dy)
          ..quadraticBezierTo(m.dx + n.dx, m.dy + n.dy, e.dx, e.dy)
          ..quadraticBezierTo(m.dx - n.dx, m.dy - n.dy, top.dx, top.dy)
          ..close());
  }
  return p;
}


/// Two rows of the city, with the mosque in the nearer one. After dark the
/// windows are lit. Without a roof there are palms in front, and the page.
class _CityPainter extends CustomPainter {
  static const mosque = 0.31; // from the left, as a fraction of the width
  static const lowScale = 0.72;

  final DayLight l;
  final Color paper;
  final bool roof;
  _CityPainter(this.l, this.paper, this.roof);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    var s = size;
    if (!roof) {
      canvas.scale(lowScale);
      s = size / lowScale;
    }
    final w = s.width, h = s.height, deep = _deep(l);
    final far = _mix(l.skyLow, deep, 0.22), mid = _mix(l.skyLow, deep, 0.46);

    final back = Path();
    for (final (x, ww, hh) in [(0.05, 30.0, 22.0), (0.15, 22.0, 32.0), (0.40, 34.0, 18.0), (0.52, 24.0, 30.0), (0.66, 30.0, 22.0), (0.93, 34.0, 28.0)]) {
      back.addRect(Rect.fromLTWH(w * x - ww / 2, h * 0.74 - hh, ww, hh + 10));
    }
    _dome(back, w * 0.40, h * 0.74 - 18, 24, 18);
    _minaret(back, w * 0.56, h * 0.76, 6, 48);
    _minaret(back, w * 0.10, h * 0.76, 5, 42);
    _sheet(canvas, _union(_hill(s, h * 0.72, 4, 0.4), back), far, lift: 1.1);

    final mx = w * mosque;
    final m = Path()..addRect(Rect.fromLTRB(mx - 52, h * 0.82 - 30, mx + 52, h * 0.9));
    _dome(m, mx, h * 0.82 - 38, 52, 42);
    m.addRect(Rect.fromLTRB(mx - 26, h * 0.82 - 40, mx + 26, h * 0.82 - 28));
    _dome(m, mx - 38, h * 0.82 - 29, 20, 16);
    _dome(m, mx + 38, h * 0.82 - 29, 20, 16);
    _minaret(m, mx - 62, h * 0.88, 9, 84);
    _minaret(m, mx + 62, h * 0.88, 9, 84);
    const houses = [(0.66, 34.0, 28.0), (0.76, 28.0, 40.0), (0.98, 40.0, 30.0)];
    for (final (x, ww, hh) in houses) {
      m.addRect(Rect.fromLTWH(w * x - ww / 2, h * 0.84 - hh, ww, hh + 10));
    }
    _sheet(canvas, _union(_hill(s, h * 0.81, 5, 1.8), m), mid, lift: 1.4);

    // windows, cut through to the lamp behind
    void window(double x, double y, double ww, double hh) {
      final q = Path()
        ..moveTo(x - ww / 2, y)
        ..lineTo(x - ww / 2, y - hh * 0.6)
        ..quadraticBezierTo(x - ww / 2, y - hh * 0.85, x, y - hh)
        ..quadraticBezierTo(x + ww / 2, y - hh * 0.85, x + ww / 2, y - hh * 0.6)
        ..lineTo(x + ww / 2, y)
        ..close();
      if (l.stars > 0.4) {
        canvas.drawPath(
          q,
          Paint()
            ..color = const Color(0xFFFFC45A).withValues(alpha: 0.5 * l.stars)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
        );
      }
      canvas.drawPath(q, Paint()..color = _mix(_mix(mid, l.skyLow, 0.55), const Color(0xFFFFCF70), l.stars));
    }

    window(mx, h * 0.82 + 2, 15, 24);
    for (final dx in [-38.0, -24.0, 24.0, 38.0]) {
      window(mx + dx, h * 0.82 - 8, 6, 12);
    }
    for (final (x, _, hh) in houses) {
      for (final dx in [-6.0, 6.0]) {
        window(w * x + dx, h * 0.84 - hh + 14, 5, 7);
      }
    }
    if (!roof) {
      var front = _hill(s, h * 0.885, 5, 3.4);
      for (final (x, z) in [(0.88, 1.0), (0.79, 0.72), (0.05, 0.8)]) {
        front = _union(front, _palm(Offset(w * x, h * 0.9), z, 0));
      }
      _sheet(canvas, front, _mix(_mix(l.land, deep, 0.30), deep, 0.22), lift: 1.8);
    }
    canvas.restore();
    _grain(canvas, size);
    if (!roof) _tornPage(canvas, size, paper);
  }

  @override
  bool shouldRepaint(_CityPainter old) => old.l != l || old.paper != paper || old.roof != roof;
}

void _grain(Canvas c, Size s) {
  final r = math.Random(3);
  List<Offset> dots() => [for (var i = 0; i < 400; i++) Offset(r.nextDouble() * s.width, r.nextDouble() * s.height)];
  c.drawPoints(ui.PointMode.points, dots(), Paint()..color = Colors.white.withValues(alpha: 0.13)..strokeWidth = 1);
  c.drawPoints(ui.PointMode.points, dots(), Paint()..color = _shade.withValues(alpha: 0.07)..strokeWidth = 1);
}

/// The page below, torn along its top edge, lying over the picture.
void _tornPage(Canvas c, Size s, Color paper) {
  final r = math.Random(21);
  final p = Path()..moveTo(-10, s.height + 10);
  for (double x = -10; x <= s.width + 10; x += 5) {
    p.lineTo(x, s.height - 9 + 2.4 * math.sin(x / 37) + r.nextDouble() * 2.6);
  }
  p
    ..lineTo(s.width + 10, s.height + 10)
    ..close();
  c.drawPath(
    p.shift(const Offset(0, -3)),
    Paint()
      ..color = _shade.withValues(alpha: 0.3)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
  );
  c.drawPath(p.shift(const Offset(0, -2)), Paint()..color = _mix(paper, Colors.white, 0.5));
  c.drawPath(p, Paint()..color = paper);
}

/// Where the top of the roof's wall is, as a fraction of the height.
const _wallTop = 0.85;

/// The wall the coach leans on.
class _RoofPainter extends CustomPainter {
  final DayLight l;
  final Color paper;
  _RoofPainter(this.l, this.paper);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, y = size.height * _wallTop;
    var wall = Path()..addRect(Rect.fromLTRB(-10, y, w + 10, size.height + 10));
    for (double x = -4; x < w + 20; x += 34) {
      wall = _union(wall, Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTWH(x, y - 9, 21, 16), const Radius.circular(3))));
    }
    _sheet(canvas, wall, _mix(_mix(const Color(0xFFE9CFAE), l.skyLow, 0.25), const Color(0xFF3C4674), l.stars * 0.72), lift: 2);
    _tornPage(canvas, size, paper);
  }

  @override
  bool shouldRepaint(_RoofPainter old) => old.l != l || old.paper != paper;
}

/// Five lanterns on a rope, Fajr first in the reading direction, and the
/// plant on the wall.
class _LanternsPainter extends CustomPainter {
  final DayLight l;
  final Roof roof;
  final Map<int, int> litAt;
  final bool rtl;
  final int frame;
  _LanternsPainter(this.l, this.roof, this.litAt, this.rtl, this.frame);

  List<bool> get on => roof.lanterns;
  int get water => roof.water;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, t = frame / 10;
    Offset rope(double u) => Offset(w * u, 10 + 22 * math.sin(math.pi * u));
    // On a low strip they keep clear of the coach's face.
    final low = size.height < SkyStrip.height, first = low ? 0.06 : 0.11, step = low ? 0.145 : 0.17;
    double place(double i) => low
        ? (rtl ? 1 - first - i * step : first + i * step)
        : (rtl ? 0.87 - i * step : first + i * step);
    final line = Path()..moveTo(0, 10);
    for (var i = 1; i <= 25; i++) {
      line.lineTo(rope(i / 25).dx, rope(i / 25).dy);
    }
    canvas.drawPath(
      line,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..color = _mix(_deep(l), Colors.white, l.stars * 0.5).withValues(alpha: 0.75),
    );
    for (var i = 0; i < on.length; i++) {
      final at = rope(place(i.toDouble()));
      canvas.save();
      canvas.translate(at.dx, at.dy);
      final age = litAt[i] == null ? null : (frame - litAt[i]!) / 14; // 0 to 1 while it's being lit
      final fresh = age != null && age >= 0 && age < 1;
      canvas.rotate(math.sin(t * 1.1 + i * 1.3) * (fresh ? 0.07 + 0.16 * (1 - age) : 0.07));
      roof.resting ? _flower(canvas, i) : _lantern(canvas, on[i], t + i, fresh ? age : null);
      canvas.restore();
    }
    if (roof.season != SeasonalEvent.none) {
      for (var i = low ? 1 : 0; i < (low ? 5 : 6); i++) {
        final at = rope(place(i - 0.5));
        canvas.save();
        canvas.translate(at.dx, at.dy);
        canvas.rotate(math.sin(t * 1.4 + i * 1.9) * 0.12);
        _ornament(canvas, i, t);
        canvas.restore();
      }
    }
    if (roof.plantAt case final x?) _plant(canvas, Offset(w * x, size.height * _wallTop - 8), t);
  }

  static const _petals = [Color(0xFFF0A8A4), Color(0xFFF7D3A0), Color(0xFFC9B3DE), Color(0xFFF3BFC9), Color(0xFFA9CDBE)];

  /// A flower cut from paper, on a short thread.
  void _flower(Canvas canvas, int i) {
    const c = Offset(0, 17);
    canvas.drawLine(Offset.zero, const Offset(0, 9), Paint()..color = _mix(_deep(l), Colors.white, 0.4)..strokeWidth = 1.2);
    final petal = _mix(_petals[i % _petals.length], const Color(0xFF6A6C9A), l.stars * 0.35);
    var p = Path();
    for (var k = 0; k < 6; k++) {
      p = _union(p, Path()..addOval(Rect.fromCircle(center: c + Offset.fromDirection(k * math.pi / 3 + i * 0.4, 5.6), radius: 4.6)));
    }
    _sheet(canvas, p, petal, from: const Offset(0, 1.5), moves: true);
    canvas.drawCircle(c, 3.4, Paint()..color = const Color(0xFFFFE3A1));
  }

  /// The season's own small decoration, hung between the lanterns.
  void _ornament(Canvas canvas, int i, double t) {
    final gold = _mix(const Color(0xFFE2AE45), const Color(0xFFFFDD8A), l.stars);
    void thread(double to) => canvas.drawLine(Offset.zero, Offset(0, to), Paint()..color = _mix(_deep(l), Colors.white, 0.4)..strokeWidth = 1);
    Path star(Offset c, double r, int points) => Path()
      ..addPolygon([
        for (var k = 0; k < points * 2; k++) c + Offset.fromDirection(k * math.pi / points - math.pi / 2, k.isEven ? r : r * 0.5),
      ], true);
    switch (roof.season) {
      case SeasonalEvent.none:
        break;
      case SeasonalEvent.eidFitr || SeasonalEvent.eidAdha:
        const cloth = [Color(0xFFE58A6F), Color(0xFFF2C75C), Color(0xFF6FAE9A), Color(0xFF8FA6DB), Color(0xFFE79BB0)];
        final flag = Path()..addPolygon(const [Offset(-7, 0), Offset(7, 0), Offset(0, 15)], true);
        _sheet(canvas, flag, _mix(cloth[i % cloth.length], const Color(0xFF4A5388), l.stars * 0.35), from: const Offset(0, 1.5), moves: true);
      case SeasonalEvent.dhulHijjah:
        thread(8);
        _sheet(canvas, star(const Offset(0, 14), 6.5, 8), gold, from: const Offset(0, 1.5), moves: true);
      case SeasonalEvent.israMiraj || SeasonalEvent.lastTenNights:
        thread(8);
        final glow = 0.5 + 0.5 * math.sin(t * 2 + i * 2.1);
        canvas.drawCircle(const Offset(0, 14), 11, Paint()..color = gold.withValues(alpha: 0.12 + 0.16 * glow * l.stars));
        _sheet(canvas, star(const Offset(0, 14), 6.8, 5), gold, from: const Offset(0, 1.5), moves: true);
      case SeasonalEvent.ramadan || SeasonalEvent.muharram:
        thread(7);
        i.isEven
            ? _sheet(canvas, moonShape(const Offset(0, 14), 7, 6), gold, from: const Offset(0, 1.5), moves: true)
            : _sheet(canvas, star(const Offset(0, 13), 5.6, 5), gold, from: const Offset(0, 1.5), moves: true);
    }
  }

  void _lantern(Canvas canvas, bool lit, double t, double? age) {
    const middle = Offset(0, 17);
    if (lit) {
      canvas.drawCircle(
        middle,
        24,
        Paint()
          ..shader = RadialGradient(colors: [const Color(0xFFFFCB62).withValues(alpha: 0.35 + 0.4 * l.stars), const Color(0x00FFCB62)])
              .createShader(Rect.fromCircle(center: middle, radius: 24)),
      );
    }
    if (age != null) {
      final ray = Paint()
        ..color = const Color(0xFFF2B33D).withValues(alpha: 1 - age)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 8; k++) {
        final d = Offset.fromDirection(k * math.pi / 4 + 0.2);
        canvas.drawLine(middle + d * (13 + 14 * age), middle + d * (18 + 18 * age), ray);
      }
    }
    final metal = _mix(const Color(0xFFB98A3E), const Color(0xFF8C7040), l.stars);
    canvas.drawLine(Offset.zero, const Offset(0, 6), Paint()..color = metal..strokeWidth = 1.4);
    Path shape(List<Offset> half) => Path()..addPolygon([...half, for (final p in half.reversed) Offset(-p.dx, p.dy)], true);
    _sheet(canvas, shape(const [Offset(3, 6), Offset(8, 13), Offset(6, 26)]), metal, from: const Offset(0, 1.5), moves: true);
    canvas.drawPath(
      shape(const [Offset(1.8, 9), Offset(5, 14), Offset(3.8, 23)]),
      Paint()
        ..color = lit
            ? _mix(const Color(0xFFFFD873), const Color(0xFFFFF0B4), 0.5 + 0.5 * math.sin(t * 5))
            : _mix(const Color(0xFF9AA3B5), const Color(0xFF4B5379), l.stars),
    );
    canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-7, 25, 7, 28.5), const Radius.circular(1.5)), Paint()..color = metal);
  }

  void _plant(Canvas canvas, Offset at, double t) {
    final root = at.translate(0, -17), leaves = 1 + water.clamp(0, 8);
    for (var i = 0; i < leaves; i++) {
      final a = -math.pi / 2 + (i - (leaves - 1) / 2) * math.min(0.36, 2.6 / leaves) + math.sin(t * 0.9 + i) * 0.03;
      final end = root + Offset.fromDirection(a, i.isEven ? 30 : 23);
      final side = Offset.fromDirection(a + math.pi / 2, 6), half = Offset.lerp(root, end, 0.55)!;
      final leaf = Path()
        ..moveTo(root.dx, root.dy)
        ..quadraticBezierTo((half + side).dx, (half + side).dy, end.dx, end.dy)
        ..quadraticBezierTo((half - side).dx, (half - side).dy, root.dx, root.dy)
        ..close();
      _sheet(canvas, leaf, _mix(i.isEven ? const Color(0xFF6FA36E) : const Color(0xFF8DBB7B), const Color(0xFF2F4A5C), l.stars * 0.6), from: const Offset(0, -1), moves: true);
    }
    // eight glasses: it flowers
    if (water >= 8) {
      final top = root.translate(math.sin(t * 0.9) * 0.8, -36);
      canvas.drawLine(root, top, Paint()..color = const Color(0xFF6FA36E)..strokeWidth = 1.8);
      for (var k = 0; k < 5; k++) {
        canvas.drawCircle(top + Offset.fromDirection(k * math.pi * 0.4 - 1.57, 4.4), 3.5, Paint()..color = _mix(const Color(0xFFE58A93), const Color(0xFF9A6C93), l.stars * 0.6));
      }
      canvas.drawCircle(top, 2.6, Paint()..color = const Color(0xFFFFD873));
    }
    final pot = Path()..addPolygon([at.translate(-13, -17), at.translate(13, -17), at.translate(9, 2), at.translate(-9, 2)], true);
    _sheet(canvas, pot, _mix(const Color(0xFFC9764F), const Color(0xFF6A4A58), l.stars * 0.6), moves: true);
  }

  @override
  bool shouldRepaint(_LanternsPainter old) =>
      old.frame != frame ||
      old.l != l ||
      old.water != water ||
      old.rtl != rtl ||
      old.roof.season != roof.season ||
      old.roof.resting != roof.resting ||
      old.roof.plantAt != roof.plantAt ||
      !listEquals(old.on, on);
}

/// The lit part of the moon on [day] of the Hijri month: a thin crescent at
/// first, full at the middle, thin again on the other side at the end.
Path moonShape(Offset c, double r, int day) {
  final age = ((day - 0.5) / 29.5).clamp(0.02, 0.98); // 0 new, 0.5 full
  final waxing = age <= 0.5;
  final lit = (1 - math.cos(age * 2 * math.pi)) / 2;
  final box = Rect.fromCircle(center: c, radius: r);
  final bulge = r * (2 * lit - 1); // the inner edge: inwards for a crescent, outwards near full
  final side = waxing ? 1.0 : -1.0;
  final p = Path()..arcTo(box, -math.pi / 2, math.pi * side, true);
  // back up along half an ellipse
  for (var i = 1; i <= 16; i++) {
    final a = math.pi / 2 - math.pi * i / 16;
    p.lineTo(c.dx - side * bulge * math.cos(a), c.dy + r * math.sin(a));
  }
  return p..close();
}
