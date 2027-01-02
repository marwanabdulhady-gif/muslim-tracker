import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../journal/doodle_icons.dart';

import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../ui/crayon.dart';
import '../ui/motion.dart';
import 'index_page.dart' show IndexMark, PinMark;

/// The two hands that write in the notebook.
extension NotebookInk on BuildContext {
  Color get myInk => isDark ? const Color(0xFFC9D6F5) : const Color(0xFF2A3350);
  Color get coachInk => isDark ? const Color(0xFF8FD0BA) : const Color(0xFF2C7360);
  Color get pencil => isDark ? const Color(0xFFA9A193) : const Color(0xFF6F6353); // 5:1 on the paper
}

/// A paper tab standing out of the notebook's top edge.
class PageTab {
  final String id, label;
  final Color color;

  /// Something is waiting there.
  final bool next;

  /// A page pinned to the top row.
  final bool pinned;
  const PageTab(this.id, this.label, this.color, {this.next = false, this.pinned = false});
}

/// The notebook, open in front of the user: its cover, the leaves under the
/// page, the tabs of the other pages, and [child] on the page itself.
///
/// A tab is held to move it: held, it lifts under the finger and goes where
/// it is let go along its own row; let go on the page, it is put away; let go
/// where it was, the list of all the tabs opens, the ones put away with them.
class OpenNotebook extends StatefulWidget {
  static const tabsHigh = 48.0, _edge = 34.0; // of the tabs; where the page's edge is

  final List<PageTab> tabs;
  final String open;
  final ValueChanged<String> onTab;

  /// The coloured glass and the leaves outside, thrown on the page.
  final bool sunny;
  final Animation<double>? breeze;
  final VoidCallback onUp, onDown;

  /// What's on the page has margins of its own.
  final bool wide;
  final Widget child;

  /// The open corner's own pages, as dividers standing out from under the
  /// page's free edge.
  final List<PageTab> side;
  final String? sideOpen;
  final ValueChanged<String>? onSide;

  /// A tab of the top row, or of the side, held and let go where it was.
  final VoidCallback? onArrangeTabs, onArrangeSide;

  /// The row in its new order, after a tab was moved along it.
  final ValueChanged<List<String>>? onMoveTabs, onMoveSide;

  /// A tab let go on the page.
  final ValueChanged<String>? onHideTab, onHideSide;

  /// The tabs that stay where they are.
  final Set<String> fixed;
  /// Opens the contents page, from its own small tab at the end of the row.
  final VoidCallback? onIndex;
  static const sideOut = 28.0; // how far they stand out
  const OpenNotebook({super.key, this.wide = false, required this.tabs, required this.open, required this.onTab, required this.child, required this.onUp, required this.onDown, this.sunny = false, this.breeze, this.side = const [], this.sideOpen, this.onSide, this.onArrangeTabs, this.onArrangeSide, this.onMoveTabs, this.onMoveSide, this.onHideTab, this.onHideSide, this.fixed = const {}, this.onIndex});

  static double lift(double x, double w) => 8 * math.sin((x / w).clamp(0.0, 1.0) * math.pi * 0.92);

  @override
  State<OpenNotebook> createState() => _OpenNotebookState();
}

/// The tab being held, and the row it belongs to.
class _Held {
  final bool side;
  final String id;
  const _Held(this.side, this.id);
}

class _OpenNotebookState extends State<OpenNotebook> {
  _Held? _held;

  /// The held tab's row as it would be if let go now.
  List<String>? _order;
  Offset? _from;
  double _far = 0;
  bool _overPage = false;

  List<PageTab> _row(bool side) {
    final all = side ? widget.side : widget.tabs;
    final order = _held?.side == side ? _order : null;
    if (order == null) return all;
    return [for (final id in order) ...all.where((t) => t.id == id)];
  }

  void _start(bool side, String id) => setState(() {
        _held = _Held(side, id);
        _order = [for (final t in side ? widget.side : widget.tabs) t.id];
        _from = null;
        _far = 0;
        _overPage = false;
      });

  void _over(String at) {
    final held = _held, order = _order;
    if (held == null || order == null || at == held.id || widget.fixed.contains(at)) return;
    final to = order.indexOf(at);
    setState(() => _order = [...order]
      ..remove(held.id)
      ..insert(to, held.id));
  }

  /// Let go: on the page, along the row, or where it was.
  void _end({bool onPage = false}) {
    final held = _held, order = _order;
    if (held == null) return;
    final before = [for (final t in held.side ? widget.side : widget.tabs) t.id];
    setState(() {
      _held = null;
      _order = null;
      _overPage = false;
    });
    if (onPage) {
      HapticFeedback.lightImpact();
      (held.side ? widget.onHideSide : widget.onHideTab)?.call(held.id);
    } else if (order != null && order.join(',') != before.join(',')) {
      HapticFeedback.selectionClick();
      (held.side ? widget.onMoveSide : widget.onMoveTabs)?.call(order);
    } else if (_far < 14) {
      (held.side ? widget.onArrangeSide : widget.onArrangeTabs)?.call();
    }
  }

  /// [child] as a tab that can be held and moved along its row.
  Widget _holdable(bool side, PageTab t, Widget child, Widget lifted) {
    if (widget.fixed.contains(t.id) || (side ? widget.onMoveSide : widget.onMoveTabs) == null) {
      return DragTarget<_Held>(
        onWillAcceptWithDetails: (d) => d.data.side == side,
        onMove: (_) => _over(t.id),
        builder: (_, __, ___) => child,
      );
    }
    return DragTarget<_Held>(
      onWillAcceptWithDetails: (d) => d.data.side == side,
      onMove: (_) => _over(t.id),
      onAcceptWithDetails: (_) => _end(),
      builder: (_, __, ___) => LongPressDraggable<_Held>(
        data: _Held(side, t.id),
        hapticFeedbackOnStart: true,
        delay: const Duration(milliseconds: 380),
        onDragStarted: () => _start(side, t.id),
        onDragUpdate: (d) {
          _from ??= d.globalPosition;
          _far = math.max(_far, (d.globalPosition - _from!).distance);
        },
        onDraggableCanceled: (_, __) => _end(),
        feedback: Transform.rotate(angle: side ? 0.03 : -0.05, child: Transform.scale(scale: 1.08, child: lifted)),
        childWhenDragging: Opacity(opacity: 0.22, child: child),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl, dark = context.isDark;
    final side = _row(true), high = side.length > 5 ? 68.0 : 84.0;
    return GestureDetector(
      onVerticalDragEnd: (d) {
        final v = d.primaryVelocity ?? 0;
        if (v > 180) widget.onDown();
        if (v < -180) widget.onUp();
      },
      child: Stack(clipBehavior: Clip.none, children: [
        // under the notebook, so the page lies over their feet
        if (side.isNotEmpty)
          PositionedDirectional(
            end: 0,
            top: OpenNotebook._edge + 22,
            bottom: 0,
            width: OpenNotebook.sideOut + 18,
            child: SingleChildScrollView(
              child: Column(children: [
                for (final t in side)
                  KeyedSubtree(
                    key: ValueKey('side_${t.id}'),
                    child: _holdable(
                      true,
                      t,
                      _Divider(t, open: t.id == widget.sideOpen, high: high, onTap: () => widget.onSide?.call(t.id)),
                      SizedBox(width: OpenNotebook.sideOut + 18, child: Directionality(textDirection: Directionality.of(context), child: _Divider(t, open: true, high: high, onTap: () {}))),
                    ),
                  ),
              ]),
            ),
          ),
        Positioned.fill(child: Padding(padding: EdgeInsetsDirectional.only(end: side.isEmpty ? 0 : OpenNotebook.sideOut), child: _book(context, rtl, dark))),
        // while a tab is held, the page takes the ones put away
        if (_held != null)
          PositionedDirectional(
            start: 24,
            end: side.isEmpty ? 24 : OpenNotebook.sideOut + 18,
            top: OpenNotebook._edge + 26,
            height: 76,
            child: DragTarget<_Held>(
              onWillAcceptWithDetails: (d) => !widget.fixed.contains(d.data.id),
              onMove: (_) {
                if (!_overPage) setState(() => _overPage = true);
              },
              onLeave: (_) => setState(() => _overPage = false),
              onAcceptWithDetails: (_) => _end(onPage: true),
              builder: (context, _, __) => _PutAway(over: _overPage),
            ),
          ),
      ]),
    );
  }

  /// Sharing the width, every tab gets the size the longest label fits at,
  /// written bold as if open, so none is smaller than its neighbours.
  double? _shared(BuildContext context, List<PageTab> tabs, double width) {
    if (tabs.isEmpty || width <= 0) return null;
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.2), base = _Tab.style(context, open: true);
    final room = width / tabs.length - 4 - 8 - 1; // each tab's margin and padding
    var fit = 1.0;
    for (final t in tabs) {
      final tp = TextPainter(text: TextSpan(text: t.next ? '${t.label} •' : t.label, style: base), textDirection: Directionality.of(context), textScaler: scaler, maxLines: 1)..layout();
      if (tp.width > room) fit = math.min(fit, room / tp.width);
      tp.dispose();
    }
    return (base.fontSize ?? 14) * fit;
  }

  Widget _book(BuildContext context, bool rtl, bool dark) {
    final tabs = _row(false), tight = tabs.length > 5 && tabs.length <= 9, room = widget.onIndex == null ? 0.0 : 34.0;
    Widget tab(PageTab t, [double? size]) => KeyedSubtree(
          key: ValueKey('top_${t.id}'),
          child: _holdable(
            false,
            t,
            _Tab(t, open: t.id == widget.open, tight: tight, size: size, onTap: () => widget.onTab(t.id)),
            SizedBox(height: OpenNotebook.tabsHigh - 4, child: _Tab(t, open: true, onTap: () {})),
          ),
        );
    return Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _LeavesPainter(rtl, dark)))),
        Positioned(
          left: 6,
          right: 6,
          top: 0,
          height: OpenNotebook.tabsHigh + 14,
          // many tabs share the width, so every one of them is in sight
          child: tight
              ? Padding(
                  padding: EdgeInsetsDirectional.only(start: 6, end: 6 + room),
                  child: LayoutBuilder(builder: (context, box) {
                    final size = _shared(context, tabs, box.maxWidth);
                    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final t in tabs) Expanded(key: ValueKey('slot_${t.id}'), child: tab(t, size))]);
                  }),
                )
              : SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: EdgeInsetsDirectional.only(start: 12, end: 12 + room),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final t in tabs) tab(t)]),
                ),
        ),
        // the contents page's own small tab, always at the end of the row
        if (widget.onIndex case final open?)
          PositionedDirectional(end: 0, top: 0, width: 46, height: OpenNotebook.tabsHigh + 14, child: _IndexTab(open: widget.open == 'index', onTap: open)),
        Positioned.fill(child: RepaintBoundary(child: CustomPaint(painter: _PagePainter(rtl, dark, widget.sunny)))),
        // the tabs are touched through the painted page's empty top
        PositionedDirectional(
          start: widget.wide ? 30 : 42,
          end: widget.wide ? 12 : 16,
          top: OpenNotebook._edge + 12,
          bottom: 0,
          child: widget.child,
        ),
      ]);
  }
}

/// Where a held tab is let go to put it away: a scrap of paper on the page.
class _PutAway extends StatelessWidget {
  final bool over;
  const _PutAway({required this.over});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AnimatedScale(
      scale: over ? 1.04 : 1,
      duration: const Duration(milliseconds: 160),
      child: CustomPaint(
        painter: _ScrapPainter(over ? const Color(0xFFF6D9CF) : const Color(0xFFF4EBD6)),
        child: Center(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Doodle(Icons.visibility_off_outlined, size: 24, color: context.pencil),
            const SizedBox(width: 10),
            Flexible(child: Text(l10n.get('tabsDropHide'), maxLines: 2, textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: const Color(0xFF2A3350), height: 1.3))),
          ]),
        ),
      ),
    );
  }
}

/// A torn scrap with a dashed pencil line round it.
class _ScrapPainter extends CustomPainter {
  final Color color;
  const _ScrapPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final r = math.Random(7), p = Path()..moveTo(0, 4);
    for (var x = 0.0; x <= size.width; x += 9) {
      p.lineTo(x, 2 + r.nextDouble() * 4);
    }
    p.lineTo(size.width, size.height - 3);
    for (var x = size.width; x >= 0; x -= 9) {
      p.lineTo(x, size.height - 1 - r.nextDouble() * 4);
    }
    p.close();
    canvas.drawShadow(p, Colors.black, 3, false);
    canvas.drawPath(p, Paint()..color = color);
    final line = Paint()
      ..color = const Color(0x66857866)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final rr = RRect.fromRectAndRadius(Rect.fromLTWH(8, 10, size.width - 16, size.height - 20), const Radius.circular(10));
    for (final m in (Path()..addRRect(rr)).computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 12) {
        canvas.drawPath(m.extractPath(d, d + 6), line);
      }
    }
  }

  @override
  bool shouldRepaint(_ScrapPainter old) => old.color != color;
}

/// One of the corner's pages, standing out from under the free edge of the
/// one that is open; the open one stands out the furthest.
class _Divider extends StatelessWidget {
  final PageTab tab;
  final bool open;
  final VoidCallback onTap;
  final double high;
  const _Divider(this.tab, {required this.open, required this.onTap, this.high = 84});

  @override
  Widget build(BuildContext context) {
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Semantics(
      button: true,
      selected: open,
      label: tab.label,
      excludeSemantics: true,
      child: TapScale(
        onTap: onTap,
        scale: 0.97,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          padding: EdgeInsetsDirectional.only(end: open ? 0 : 8, top: 2, bottom: 2),
          child: CustomPaint(
            painter: SideTabPaper(tab.color, open, outRight: !rtl),
            child: Container(
              width: double.infinity,
              height: high,
              padding: const EdgeInsetsDirectional.only(start: 16, end: 2, top: 6, bottom: 6),
              alignment: Alignment.center,
              child: RotatedBox(
                quarterTurns: rtl ? 3 : 1,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(tab.label, maxLines: 1, style: context.text.labelLarge?.copyWith(color: const Color(0xFF2A3350), fontWeight: open ? FontWeight.w800 : FontWeight.w500, height: 1.1)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The page's outline, for the right-hand margin of an Arabic notebook.
Path _sheet(Size s, double dx, double dy) {
  final w = s.width, p = Path()..moveTo(w + 20, 34 + dy);
  for (var x = w; x >= 28; x -= 10) {
    p.lineTo(x, 36 + dy - OpenNotebook.lift(x, w));
  }
  return p
    ..quadraticBezierTo(8 - dx, 34 + dy, 7 - dx, 54 + dy)
    ..quadraticBezierTo(10 - dx, s.height * 0.6, 5 - dx, s.height + 30)
    ..lineTo(w + 20, s.height + 30)
    ..close();
}

void _mirror(Canvas canvas, Size size, bool rtl) {
  if (rtl) return;
  canvas.translate(size.width, 0);
  canvas.scale(-1, 1);
}

/// What lies under the page: the notebook's shadow, its cover and its leaves.
class _LeavesPainter extends CustomPainter {
  final bool rtl, dark;
  const _LeavesPainter(this.rtl, this.dark);

  @override
  void paint(Canvas canvas, Size size) {
    _mirror(canvas, size, rtl);
    canvas.drawPath(
        _sheet(size, 8, -8),
        Paint()
          ..color = const Color(0x664A2C1C)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14));
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
    c.drawPath(_sheet(size, 6, -4), fillP(const Color(0xFF7A2F55)));
    for (var i = 3; i > 0; i--) {
      final leaf = _sheet(size, i * 1.6, -i * 1.1);
      canvas
        ..drawPath(leaf, fillP(dark ? (i.isOdd ? const Color(0xFF39332B) : const Color(0xFF453E34)) : (i.isOdd ? const Color(0xFFE9DCC0) : const Color(0xFFF8EED6))))
        ..drawPath(leaf, strokeP(const Color(0x40806040), 0.7));
    }
  }

  @override
  bool shouldRepaint(_LeavesPainter old) => old.rtl != rtl || old.dark != dark;
}

class _PagePainter extends CustomPainter {
  final bool rtl, dark, sunny;
  const _PagePainter(this.rtl, this.dark, this.sunny);

  @override
  bool? hitTest(Offset at) => at.dy > 47;

  @override
  void paint(Canvas canvas, Size size) {
    _mirror(canvas, size, rtl);
    final w = size.width, h = size.height, face = _sheet(size, 0, 0);
    canvas
      ..drawPath(
          face,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.centerRight,
              end: Alignment.centerLeft,
              colors: dark ? const [Color(0xFF241F19), Color(0xFF312B23), Color(0xFF352F26), Color(0xFF2E2820)] : const [Color(0xFFE8D6B2), Color(0xFFFFF6E0), Color(0xFFFFFAEC), Color(0xFFFBEFD5)],
              stops: const [0, 0.13, 0.5, 1],
            ).createShader(Offset.zero & size))
      ..drawPath(face, strokeP(const Color(0x66806040), 1))
      ..save()
      ..clipPath(face);
    final rule = strokeP(dark ? const Color(0x2E9DB4D6) : const Color(0x337E9CC0), 1);
    for (var y = 92.0; y < h; y += 36) {
      final p = Path()..moveTo(0, y);
      for (var x = 0.0; x <= w; x += 13) {
        p.lineTo(x, y - OpenNotebook.lift(x, w) * 0.45 + 3);
      }
      canvas.drawPath(p, rule);
    }
    canvas.drawPath(
        Path()
          ..moveTo(w - 32, 20)
          ..quadraticBezierTo(w - 35, h / 2, w - 31, h),
        strokeP(const Color(0x77D9776E), 1.3));
    if (sunny && !dark) {
      for (final x in const [40.0, 190.0]) {
        canvas.drawPath(
            Path()..addPolygon([Offset(x + 70, 0), Offset(x + 170, 0), Offset(x + 40, h), Offset(x - 60, h)], true),
            Paint()
              ..color = const Color(0x24FFD56B)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12));
      }
      // what the coloured glass above the window throws on the page
      canvas.translate(w * 0.42, 40);
      canvas.skew(-0.5, 0);
      for (final (i, col) in const [Color(0xFFF2A81D), Color(0xFFE2486B), Color(0xFF2FA7A0), Color(0xFF3C6FD1), Color(0xFFF2A81D), Color(0xFFE2486B), Color(0xFF2FA7A0)].indexed) {
        final an = i / 6 * math.pi;
        canvas.drawOval(
            Rect.fromCenter(center: Offset(math.cos(an) * 150, 60 + math.sin(an) * 210), width: 62, height: 92),
            Paint()
              ..color = col.withValues(alpha: 0.11)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 9));
      }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PagePainter old) => old.rtl != rtl || old.dark != dark || old.sunny != sunny;
}

class _Tab extends StatefulWidget {
  final PageTab tab;
  final bool open;
  final VoidCallback onTap;
  final bool tight; // sharing the width with many others
  final double? size; // the one text size the whole row shares
  const _Tab(this.tab, {required this.open, required this.onTap, this.tight = false, this.size});

  /// How the label is written: the same in every tab, open or not, so the row
  /// reads as one. Short lines, so no letter's tail goes under the page.
  static TextStyle style(BuildContext context, {required bool open, double? size}) =>
      context.text.labelLarge!.copyWith(color: const Color(0xFF2A3350), fontWeight: open ? FontWeight.w800 : FontWeight.w500, height: 1.15, fontSize: size);

  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  PageTab get tab => widget.tab;
  bool get open => widget.open;
  VoidCallback get onTap => widget.onTap;

  /// Opened from the room, its tab comes into sight.
  @override
  void didUpdateWidget(_Tab old) {
    super.didUpdateWidget(old);
    if (!open || old.open) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Scrollable.ensureVisible(context, alignment: 0.5, duration: const Duration(milliseconds: 320), curve: Curves.easeOut);
    });
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: open,
        label: tab.label,
        excludeSemantics: true,
        child: TapScale(
          onTap: onTap,
          scale: 0.97,
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            // a closed tab stands a little lower, its label still clear of the page's curved edge
            padding: EdgeInsets.only(top: open ? 0 : 4, left: 2, right: 2),
            child: CustomPaint(
              painter: TabPaper(tab.color, open),
              foregroundPainter: tab.pinned ? const _PinOnTab() : null,
              child: Container(
                constraints: BoxConstraints(minWidth: widget.tight ? 0 : 52),
                padding: widget.tight ? const EdgeInsets.fromLTRB(4, 3, 4, 0) : const EdgeInsets.fromLTRB(11, 3, 11, 0),
                alignment: Alignment.topCenter,
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.2,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(tab.next ? '${tab.label} •' : tab.label, maxLines: 1, style: _Tab.style(context, open: open, size: widget.size)),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// The small tab of the contents page: no word, only its lines.
class _IndexTab extends StatelessWidget {
  final bool open;
  final VoidCallback onTap;
  const _IndexTab({required this.open, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        container: true,
        button: true,
        selected: open,
        label: AppLocalizations.of(context).get('indexTab'),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: AnimatedPadding(
            duration: const Duration(milliseconds: 260),
            curve: Curves.easeOutBack,
            padding: EdgeInsetsDirectional.only(top: open ? 0 : 6, start: 4, end: 12),
            child: CustomPaint(
              painter: TabPaper(const Color(0xFFF2E2BE), open),
              child: Align(
                alignment: const Alignment(0, -0.62),
                child: CustomPaint(size: const Size(16, 15), painter: IndexMark(open ? const Color(0xFF2A3350) : const Color(0xFF6F6353), rtl: Directionality.of(context) == TextDirection.rtl)),
              ),
            ),
          ),
        ),
      );
}

/// The pin that holds a page's tab in the top row.
class _PinOnTab extends CustomPainter {
  const _PinOnTab();

  // on the tab's corner, low enough to stay clear of the door above the row
  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    canvas.translate(-1, -3);
    const PinMark(true, pencil: Color(0xFF6F6353)).paint(canvas, const Size(12, 15));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PinOnTab old) => false;
}

/// A paper tab, standing up out of what's under it.
class TabPaper extends CustomPainter {
  final Color color;
  final bool open;
  const TabPaper(this.color, this.open);

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
    final p = Path()
      ..moveTo(0, s.height + 10)
      ..lineTo(1, 11)
      ..quadraticBezierTo(2, 1, 13, 1.5)
      ..lineTo(s.width - 13, 0.5)
      ..quadraticBezierTo(s.width - 2, 1, s.width - 1, 12)
      ..lineTo(s.width, s.height + 10)
      ..close();
    c.drawPath(p, fillP(color));
    canvas.drawPath(p, fillP(Color.lerp(color, Colors.white, open ? 0.25 : 0.05)!.withValues(alpha: 0.62)));
  }

  @override
  bool shouldRepaint(TabPaper old) => old.color != color || old.open != open;
}

/// The same paper tab, standing out of the side of the page: its rounded
/// end faces the binding, its foot runs under the page.
class SideTabPaper extends CustomPainter {
  final Color color;
  final bool open, outRight;
  const SideTabPaper(this.color, this.open, {required this.outRight});

  @override
  void paint(Canvas canvas, Size s) {
    if (!outRight) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
    final p = Path()
      ..moveTo(-10, 0)
      ..lineTo(s.width - 11, 1)
      ..quadraticBezierTo(s.width - 1, 2, s.width - 1.5, 12)
      ..lineTo(s.width - 0.5, s.height - 12)
      ..quadraticBezierTo(s.width - 1, s.height - 1.5, s.width - 12, s.height - 1)
      ..lineTo(-10, s.height)
      ..close();
    c.drawPath(p, fillP(color));
    canvas.drawPath(p, fillP(Color.lerp(color, Colors.white, open ? 0.25 : 0.05)!.withValues(alpha: 0.62)));
  }

  @override
  bool shouldRepaint(SideTabPaper old) => old.color != color || old.open != open || old.outRight != outRight;
}

/// A word on the page that can be tapped, on a light patch of crayon when it's
/// the one that is [on].
class InkWord extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final Color? color, patch;
  final bool on, small;
  const InkWord(this.label, {super.key, required this.onTap, this.color, this.patch, this.on = false, this.small = false});

  @override
  Widget build(BuildContext context) {
    final c = color ?? context.myInk, patch = this.patch ?? const Color(0xFFE9A93C);
    return Semantics(
      button: true,
      selected: on,
      child: TapScale(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 46, minWidth: 48),
          child: Center(
            widthFactor: 1,
            child: CustomPaint(
              painter: on ? SwashPainter(patch.withValues(alpha: 0.4), seed: label.length, rtl: Directionality.of(context) == TextDirection.rtl) : _UnderlinePainter(patch.withValues(alpha: 0.75), label.length),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                child: Text(label, style: (small ? context.text.titleSmall : context.text.titleMedium)?.copyWith(color: c, height: 1.3, fontWeight: small ? FontWeight.w600 : FontWeight.w700)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _UnderlinePainter extends CustomPainter {
  final Color color;
  final int seed;
  const _UnderlinePainter(this.color, this.seed);

  @override
  void paint(Canvas canvas, Size s) => canvas.drawPath(
      Path()
        ..moveTo(s.width - 6, s.height - 3)
        ..quadraticBezierTo(s.width * 0.5, s.height + (seed.isEven ? 1.5 : -0.5), 6, s.height - 2),
      strokeP(color, 2.2));

  @override
  bool shouldRepaint(_UnderlinePainter old) => old.color != color;
}
