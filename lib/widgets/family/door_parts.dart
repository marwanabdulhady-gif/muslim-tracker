import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:qr/qr.dart';

import '../../data/family/doors.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart' show speaksToHerProvider;
import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../illustrations/guest_icons.dart' show letterPainter;
import '../illustrations/habit_icons.dart' show growingBookPainter;
import '../illustrations/pack_icons.dart' show plantPainter, walkPainter;
import '../illustrations/room.dart';
import '../quran/halaqa.dart' show arabicOr;
import '../quran/halaqa_room.dart' show SeatTag;
import '../room/majlis.dart' show SlipPaper;
import '../room/notebook.dart' show InkWord;
import '../sky/page_scene.dart' show RoomStill;

/// What is shared by the doors, the square and its papers.

const slipInk = Color(0xFF2A3350), slipGreen = Color(0xFF2F6B55), slipSoft = Color(0xFF5C5140), slipRed = Color(0xFFA83E33), slipWood = Color(0xFF8A6A4E);

Widget slipWord(String s, VoidCallback onTap, {bool main = false, bool small = false, Color color = slipGreen}) =>
    InkWord(s, on: main, small: small, color: color, patch: main ? const Color(0xFF6BAA8A) : const Color(0xFFE9A93C), onTap: onTap);

/// Whether an avatar stands for a woman or a girl, for the words about her.
bool isHer(String avatar) => const {'👩', '🧕', '👧', '👵'}.contains(avatar);

/// The words of one page: to a man or a woman, and about one or the other.
class DoorWords {
  final AppLocalizations l10n;
  final bool her;
  const DoorWords(this.l10n, this.her);
  static DoorWords of(BuildContext context, WidgetRef ref) => DoorWords(AppLocalizations.of(context), ref.watch(speaksToHerProvider));
  static DoorWords read(BuildContext context, WidgetRef ref) => DoorWords(AppLocalizations.of(context), ref.read(speaksToHerProvider));

  String call(String key, [Map<String, Object> args = const {}]) => l10n.fmt(key, _own(args), her: her);

  /// A name keeps its own direction, so an Arabic one doesn't shuffle an
  /// English line, nor an English one an Arabic line.
  Map<String, Object> _own(Map<String, Object> args) => {
        for (final e in args.entries)
          e.key: e.value is String && (e.value as String).contains(RegExp(l10n.isRtl ? '[A-Za-z]' : '[\u0600-\u06FF]')) ? '\u2068${e.value}\u2069' : e.value,
      };

  /// About someone: [avatar] says whether as a man or a woman.
  String about(String key, String avatar, [Map<String, Object> args = const {}]) {
    final f = '${key}_f';
    return isHer(avatar) && l10n.get(f) != f ? l10n.fmt(f, _own(args), her: her) : l10n.fmt(key, _own(args), her: her);
  }

  String n(int v) => arabicOr(l10n, v);

  /// "٥ العصر", "6:30 AM".
  String time(Gathering g) {
    final part = switch (g.hour) { < 3 => 'night', < 5 => 'dawn', < 12 => 'morning', < 15 => 'noon', < 18 => 'asr', < 20 => 'evening', _ => 'night' };
    final h = g.hour % 12 == 0 ? 12 : g.hour % 12, half = l10n.isRtl ? '' : ' ';
    final at = g.minute == 0 ? n(h) : '${n(h)}:${g.minute < 10 ? n(0) : ''}${n(g.minute)}';
    return '$at${half.isEmpty ? ' ' : half}${l10n.isRtl ? l10n.get('at_$part') : (g.hour < 12 ? 'AM' : 'PM')}';
  }

  String day(Gathering g) => l10n.get('day_${g.weekday}');
  String when(Gathering g) => call('whenLine', {'day': call('everyDay', {'day': day(g)}), 'time': time(g)});
}

/// The app's slip of paper, with a heading, a line, and what can be done.
class Slip extends StatelessWidget {
  final String? head, says;
  final Widget? top, middle;
  final List<Widget> doing;
  final VoidCallback? onClose;
  const Slip({super.key, this.head, this.says, this.top, this.middle, this.doing = const [], this.onClose});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        child: CustomPaint(
          painter: const SlipPaper(),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 14),
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (top != null) ...[top!, Container(height: 1, margin: const EdgeInsets.only(bottom: 10), color: const Color(0x33805038))],
              if (head != null)
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(child: Text(head!, style: context.text.titleLarge?.copyWith(color: slipInk, height: 1.35))),
                  if (onClose != null)
                    Semantics(
                      button: true,
                      label: AppLocalizations.of(context).get('close'),
                      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose, child: const SizedBox(width: 44, height: 40, child: Icon(Icons.close_rounded, size: 20, color: Color(0xFF8A7A62)))),
                    ),
                ]),
              if (says != null && says!.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 3), child: Text(says!, style: context.text.bodyMedium?.copyWith(color: slipSoft, height: 1.5))),
              if (middle != null) middle!,
              if (doing.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 14, runSpacing: 2, alignment: WrapAlignment.center, children: doing)),
            ]),
          ),
        ),
      );
}

/// A slip over whatever is open.
Future<T?> showSlip<T>(BuildContext context, WidgetBuilder slip) => showModalBottomSheet<T>(
      context: context,
      backgroundColor: Colors.transparent,
      elevation: 0,
      isScrollControlled: true,
      builder: (c) => Padding(
        padding: EdgeInsets.fromLTRB(14, 0, 14, 14 + MediaQuery.viewInsetsOf(c).bottom),
        child: SafeArea(
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: SingleChildScrollView(child: slip(c))),
          ),
        ),
      ),
    );

/// One line on a slip: a small drawing, words, and maybe something to touch.
class SlipLine extends StatelessWidget {
  final IconData icon;
  final String says;
  final Widget? end;
  final Color color;
  final VoidCallback? onTap;
  const SlipLine(this.icon, this.says, {super.key, this.end, this.color = slipInk, this.onTap});

  @override
  Widget build(BuildContext context) {
    final line = Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Icon(icon, size: 20, color: color == slipInk ? slipWood : color),
        const SizedBox(width: 10),
        Expanded(child: Text(says, style: context.text.bodyLarge?.copyWith(color: color, height: 1.35))),
        if (end != null) end!,
      ]),
    );
    if (onTap == null) return line;
    return Semantics(
      button: true,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 46), child: line)),
    );
  }
}

/// A line to write on.
class SlipField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String? hint;
  final int max;
  final bool autofocus;
  final ValueChanged<String>? onDone;
  const SlipField(this.controller, {super.key, required this.label, this.hint, this.max = 40, this.autofocus = false, this.onDone});

  @override
  Widget build(BuildContext context) {
    final words = context.text.bodyLarge?.copyWith(color: slipInk);
    OutlineInputBorder none() => const OutlineInputBorder(borderSide: BorderSide.none);
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: slipWood, width: 1.5))),
      child: TextField(
        controller: controller,
        autofocus: autofocus,
        maxLength: max,
        style: words,
        cursorColor: slipGreen,
        textInputAction: TextInputAction.done,
        onSubmitted: onDone,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          counterText: '',
          filled: false,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          labelStyle: context.text.bodyMedium?.copyWith(color: const Color(0xFF75674F)),
          floatingLabelStyle: context.text.bodyMedium?.copyWith(color: slipGreen),
          hintStyle: words?.copyWith(color: const Color(0xFF9A8B72)),
          border: none(),
          enabledBorder: none(),
          focusedBorder: none(),
        ),
      ),
    );
  }
}

/// One thing to choose, ringed by hand when it's chosen.
class SlipPick extends StatelessWidget {
  final String says;
  final bool on;
  final VoidCallback onTap;
  const SlipPick(this.says, {super.key, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46, minWidth: 48),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: CustomPaint(
                painter: on ? const _Ring() : null,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
                  child: Text(says, style: context.text.bodyLarge?.copyWith(height: 1.3, fontWeight: on ? FontWeight.w700 : FontWeight.w400, color: on ? slipInk : const Color(0xFF6B5D46))),
                ),
              ),
            ),
          ),
        ),
      );
}

class _Ring extends CustomPainter {
  const _Ring();
  @override
  void paint(Canvas canvas, Size s) {
    final r = (Offset.zero & s).deflate(1.5), p = Path();
    for (var i = 0; i <= 40; i++) {
      final t = -0.9 - i / 40 * (2 * math.pi + 0.35), k = 1 + 0.03 * math.sin(i * 0.9);
      final o = Offset(r.center.dx + math.cos(t) * r.width / 2 * k, r.center.dy + math.sin(t) * r.height / 2 * k);
      i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
    }
    canvas
      ..drawRRect(RRect.fromRectAndRadius(r.deflate(3), Radius.circular(s.height / 2)), Paint()..color = const Color(0x446BAA8A))
      ..drawPath(p, strokeP(const Color(0xFF4F8472), 1.9));
  }

  @override
  bool shouldRepaint(_Ring old) => false;
}

/// A paper sign hung on a wall.
class WallSign extends StatelessWidget {
  final String says;
  const WallSign(this.says, {super.key});
  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: const SlipPaper(),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 5, 18, 8),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.15,
            child: Text(says, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: TextStyle(fontFamily: AppLocalizations.of(context).isRtl ? 'Aref Ruqaa' : 'Caveat', fontWeight: FontWeight.w700, fontSize: 21, height: 1.35, color: slipInk)),
          ),
        ),
      );
}

/// A code for the phone next to you, in the app's own ink, with the small
/// house in its middle.
class InkQr extends StatelessWidget {
  final String data;
  final double size;
  const InkQr(this.data, {super.key, this.size = 148});

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        child: SizedBox.square(
          dimension: size,
          child: Stack(alignment: Alignment.center, children: [
            CustomPaint(size: Size.square(size), painter: QrInk(data)),
            SizedBox(width: size * 0.2, height: size * 0.23, child: FittedBox(child: SizedBox.fromSize(size: SmallHousePainter.size, child: const CustomPaint(painter: SmallHousePainter(lit: true))))),
          ]),
        ),
      );
}

class QrInk extends CustomPainter {
  final String data;
  const QrInk(this.data);

  @override
  void paint(Canvas canvas, Size s) {
    // a small middle is covered by the house: a quarter of it can be repaired
    final img = QrImage(QrCode.fromData(data: data, errorCorrectLevel: QrErrorCorrectLevel.Q)), n = img.moduleCount, k = s.width / n, mid = n / 2, hole = n * 0.11;
    final p = Paint()..color = slipInk;
    const eye = 7;
    bool inEye(int r, int c) => (r < eye && c < eye) || (r < eye && c >= n - eye) || (r >= n - eye && c < eye);
    bool on(int r, int c) => r >= 0 && c >= 0 && r < n && c < n && img.isDark(r, c) && !inEye(r, c) && !((r + 0.5 - mid).abs() < hole && (c + 0.5 - mid).abs() < hole);
    // squares touch, and only a free corner is round: a gap between them stops some cameras
    final ink = Path();
    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (!on(r, c)) continue;
        Radius at(int dr, int dc) => on(r + dr, c) || on(r, c + dc) ? Radius.zero : Radius.circular(k * 0.34);
        ink.addRRect(RRect.fromRectAndCorners(Rect.fromLTWH(c * k, r * k, k * 1.02, k * 1.02), topLeft: at(-1, -1), topRight: at(-1, 1), bottomLeft: at(1, -1), bottomRight: at(1, 1)));
      }
    }
    canvas.drawPath(ink, p);
    for (final (r, c) in [(0, 0), (0, n - eye), (n - eye, 0)]) {
      final o = Rect.fromLTWH(c * k, r * k, eye * k, eye * k);
      canvas
        ..drawRRect(RRect.fromRectAndRadius(o.deflate(k / 2), Radius.circular(k * 1.1)), strokeP(slipInk, k))
        ..drawRRect(RRect.fromRectAndRadius(o.deflate(k * 2), Radius.circular(k * 0.6)), p);
    }
  }

  @override
  bool shouldRepaint(QrInk old) => old.data != data;
}

/// Twelve places, some taken, without saying by whom.
class PlacesRow extends StatelessWidget {
  final int taken, of;
  const PlacesRow(this.taken, {super.key, this.of = 12});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(child: CustomPaint(size: Size(of * 22.0, 20), painter: _Places(taken, of, Directionality.of(context) == TextDirection.rtl)))),
      );
}

class _Places extends CustomPainter {
  final int taken, of;
  final bool rtl;
  const _Places(this.taken, this.of, this.rtl);
  @override
  void paint(Canvas canvas, Size s) {
    for (var i = 0; i < of; i++) {
      final x = 11 + i * 22.0, o = Rect.fromCenter(center: Offset(rtl ? s.width - x : x, 10), width: 18, height: 11);
      if (i < taken) {
        canvas
          ..drawOval(o.shift(const Offset(0, 2)), Paint()..color = const Color(0xFF7A2F2A))
          ..drawOval(o, Paint()..color = const [Color(0xFFB4463A), Color(0xFF6E9A5E), Color(0xFF6F93B0), Color(0xFFE2AC48)][i % 4])
          ..drawOval(o, strokeP(const Color(0xFF3B2A22), 1));
      } else {
        canvas.drawOval(o, strokeP(const Color(0xFFB49A74), 1.3));
      }
    }
  }

  @override
  bool shouldRepaint(_Places old) => old.taken != taken || old.of != of || old.rtl != rtl;
}

/// Someone knocking: small lines by the door.
class KnockLines extends StatelessWidget {
  const KnockLines({super.key});
  @override
  Widget build(BuildContext context) => const IgnorePointer(child: CustomPaint(size: Size(22, 46), painter: _Knock()));
}

class _Knock extends CustomPainter {
  const _Knock();
  @override
  void paint(Canvas canvas, Size s) {
    for (final (x, r) in const [(18.0, 10.0), (11.0, 16.0), (4.0, 22.0)]) {
      final p = Path()
        ..moveTo(x, 23 - r)
        ..quadraticBezierTo(x - r * 0.45, 23, x, 23 + r);
      canvas
        ..drawPath(p, strokeP(const Color(0xFFFFF8E6), 5))
        ..drawPath(p, strokeP(const Color(0xFFB4463A), 2.4));
    }
  }

  @override
  bool shouldRepaint(_Knock old) => false;
}

typedef GatheringArt = (IlloPainterFn, Color);

/// The drawing on a gathering's paper.
GatheringArt gatheringArt(String what) => switch (what) {
      'walking' => (walkPainter, const Color(0xFF6F93B0)),
      'football' => (ballPainter, const Color(0xFF6E9A5E)),
      'planting' => (plantPainter, const Color(0xFF6E9A5E)),
      'writing' => (letterPainter, const Color(0xFFB4763A)),
      _ => (growingBookPainter, const Color(0xFF4F8472)),
    };

/// A football on a bit of grass.
void ballPainter(Canvas canvas, Size s, double t, double done, IlloColors c) {
  final k = s.width / 100, o = Offset(50 * k, 50 * k), r = 27 * k, line = strokeP(c.ink, 2.6 * k);
  canvas
    ..drawOval(Rect.fromCenter(center: Offset(o.dx, 82 * k), width: 46 * k, height: 7 * k), fillP(c.accent.withValues(alpha: 0.35)))
    ..drawCircle(o, r, fillP(const Color(0xFFFFFBF2)));
  Offset at(double a, double by) => o + Offset(math.cos(a), math.sin(a)) * by;
  const turn = -math.pi / 2;
  final mid = [for (var i = 0; i < 5; i++) at(turn + i * 2 * math.pi / 5, r * 0.4)];
  canvas.drawPath(Path()..addPolygon(mid, true), fillP(c.ink));
  for (var i = 0; i < 5; i++) {
    final a = turn + i * 2 * math.pi / 5;
    canvas.drawLine(mid[i], at(a, r * 0.72), line);
    canvas.drawPath(Path()..addPolygon([at(a, r * 0.72), at(a + 0.36, r * 0.97), at(a - 0.36, r * 0.97)], true), fillP(c.ink));
  }
  canvas.drawCircle(o, r, line);
  for (final x in const [24.0, 30.0, 70.0, 77.0]) {
    canvas.drawLine(Offset(x * k, 83 * k), Offset((x + (x < 50 ? -2 : 2)) * k, 74 * k), strokeP(c.accent, 2.6 * k));
  }
}

/// A paper pinned to the board.
class PinnedPaper extends StatelessWidget {
  final Widget child;
  final Color paper;
  final double turn;
  final EdgeInsets padding;
  final VoidCallback? onTap;
  const PinnedPaper({super.key, required this.child, this.paper = const Color(0xFFFFFAEC), this.turn = 0, this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 12), this.onTap});

  @override
  Widget build(BuildContext context) => Transform.rotate(
        angle: turn,
        child: Semantics(
          button: onTap != null,
          container: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Stack(clipBehavior: Clip.none, alignment: Alignment.topCenter, children: [
              CustomPaint(painter: PaperSheet(paper), child: SizedBox(width: double.infinity, child: Padding(padding: padding, child: child))),
              const Positioned(top: -5, child: CustomPaint(size: Size(16, 18), painter: _Pin())),
            ]),
          ),
        ),
      );
}

class PaperSheet extends CustomPainter {
  final Color paper;
  const PaperSheet(this.paper);
  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()
      ..moveTo(2, 3)
      ..quadraticBezierTo(s.width / 2, -1, s.width - 3, 2)
      ..quadraticBezierTo(s.width + 1, s.height / 2, s.width - 2, s.height - 12)
      ..lineTo(s.width - 16, s.height - 1)
      ..quadraticBezierTo(s.width / 2, s.height + 2, 3, s.height - 2)
      ..quadraticBezierTo(-1, s.height / 2, 2, 3)
      ..close();
    canvas
      ..drawPath(p.shift(const Offset(1, 5)), Paint()
        ..color = const Color(0x40352A20)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4))
      ..drawPath(p, Paint()..color = paper)
      ..drawPath(p, strokeP(slipWood, 1.4))
      ..drawPath(Path()..addPolygon([Offset(s.width - 2, s.height - 12), Offset(s.width - 14, s.height - 13), Offset(s.width - 16, s.height - 1)], true), Paint()..color = const Color(0xFFE6D3AE));
  }

  @override
  bool shouldRepaint(PaperSheet old) => old.paper != paper;
}

class _Pin extends CustomPainter {
  const _Pin();
  @override
  void paint(Canvas canvas, Size s) => canvas
    ..drawCircle(const Offset(8.5, 9.5), 6.4, Paint()..color = const Color(0x40352A20))
    ..drawCircle(const Offset(8, 7), 6.4, Paint()..color = const Color(0xFFB4463A))
    ..drawCircle(const Offset(8, 7), 6.4, strokeP(const Color(0xFF6F2A24), 1.2))
    ..drawCircle(const Offset(6, 5), 1.8, Paint()..color = const Color(0xCCFFE3D6));
  @override
  bool shouldRepaint(_Pin old) => false;
}

/// A place left on the board, in pencil.
class FreePlace extends StatelessWidget {
  final String says, under;
  final bool night; // the board is dark: written in light pencil
  final VoidCallback onTap;
  const FreePlace(this.says, this.under, {super.key, this.night = false, required this.onTap});
  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: CustomPaint(
            painter: _Pencil(night ? const Color(0xFFD9C29A) : const Color(0xFF7A5A38)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 16),
              child: Column(children: [
                Text(says, textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: night ? const Color(0xFFFFF3D6) : slipInk, height: 1.3)),
                Text(under, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: night ? const Color(0xFFF1E2C2) : slipSoft, height: 1.4)),
              ]),
            ),
          ),
        ),
      );
}

class _Pencil extends CustomPainter {
  final Color color;
  const _Pencil(this.color);
  @override
  void paint(Canvas canvas, Size s) {
    final path = Path()..addRRect(RRect.fromRectAndRadius((Offset.zero & s).deflate(2), const Radius.circular(8)));
    for (final m in path.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 13) {
        canvas.drawPath(m.extractPath(d, math.min(d + 7.5, m.length)), strokeP(color, 1.9));
      }
    }
  }

  @override
  bool shouldRepaint(_Pencil old) => old.color != color;
}

/// A scene drawn 390 wide with a slip of paper lying over its foot. The eye
/// moves down just enough for what matters ([needs], how far down the scene it
/// reaches) to stay above the slip, whatever the phone's height, the words'
/// size, or how much is written. On a short phone the scene is drawn smaller.
class SceneOver extends StatefulWidget {
  final Widget? slip;
  final Widget? corner; // stands on the slip, on the right
  final double needs, least; // least: how much of the scene's height must fit
  final double besideCorner; // how far down what stands next to [corner] reaches
  final CustomPainter Function(Size size) painter;
  final List<Widget> Function(double shift) things; // in the scene's own measure
  final Color ground;
  const SceneOver({super.key, this.slip, this.corner, required this.needs, this.besideCorner = 0, this.least = 700, required this.painter, this.things = _none, this.ground = const Color(0xFFE3BE8C)});
  static List<Widget> _none(double _) => const [];

  @override
  State<SceneOver> createState() => _SceneOverState();
}

class _SceneOverState extends State<SceneOver> {
  final _slip = GlobalKey();
  double _high = 0;

  void _measure() => WidgetsBinding.instance.addPostFrameCallback((_) {
        final h = (_slip.currentContext?.findRenderObject() as RenderBox?)?.size.height ?? 0;
        if (mounted && (h - _high).abs() > 0.5) setState(() => _high = h);
      });

  @override
  Widget build(BuildContext context) {
    _measure();
    final media = MediaQuery.of(context), still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Scaffold(
      backgroundColor: widget.ground,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(builder: (context, box) {
        final size = box.biggest, foot = media.padding.bottom + 12 + media.viewInsets.bottom;
        final clear = size.height - foot - _high - (_high > 0 ? 6 : 0);
        // small enough to show the scene, never so small that the people are dots
        final k = math.min(size.width / 390, math.max(size.height / math.max(widget.least, 1), 0.72 * size.width / 390)).clamp(0.5, 1.35);
        final beside = widget.corner == null ? 0.0 : widget.besideCorner * k - (clear - 84);
        final shift = [0.0, widget.needs * k - clear, beside].reduce(math.max), design = Size(size.width / k, (size.height + shift) / k);
        final side = (design.width - 390) / 2;
        return Stack(clipBehavior: Clip.hardEdge, children: [
          AnimatedPositioned(
            duration: still || _high == 0 ? Duration.zero : const Duration(milliseconds: 320),
            curve: Curves.easeOutCubic,
            left: 0,
            top: -shift,
            width: size.width,
            height: size.height + shift,
            child: FittedBox(
              fit: BoxFit.fill,
              child: SizedBox.fromSize(
                size: design,
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(child: RoomStill(size: design, scale: (media.devicePixelRatio * k).clamp(1.0, 3.5), painter: widget.painter(design))),
                  Positioned(left: side, top: 0, width: 390, height: design.height, child: Stack(clipBehavior: Clip.none, children: widget.things(shift / k))),
                ]),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: foot,
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 460, maxHeight: math.max(120, size.height - foot - media.padding.top - 12)),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  if (widget.corner != null) Padding(padding: const EdgeInsets.only(right: 12), child: Align(alignment: Alignment.centerRight, child: widget.corner)),
                  if (widget.slip != null)
                    Flexible(
                      child: SingleChildScrollView(
                        key: _slip,
                        child: NotificationListener<SizeChangedLayoutNotification>(
                          onNotification: (_) {
                            _measure();
                            return false;
                          },
                          child: SizeChangedLayoutNotifier(child: widget.slip!),
                        ),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ]);
      }),
    );
  }
}

/// A first name on a paper label, in the scene.
class NameTag extends StatelessWidget {
  final String name;
  final Offset at; // the middle of its top
  final VoidCallback? onTap;
  const NameTag(this.name, this.at, {super.key, this.onTap});
  @override
  Widget build(BuildContext context) => Positioned(
        left: at.dx - 70,
        top: at.dy - 11,
        width: 140,
        child: Center(
          child: Semantics(
            button: onTap != null,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6), child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.2, child: SeatTag([(name.length > 14 ? '${name.substring(0, 13)}…' : name, true)]))),
            ),
          ),
        ),
      );
}
