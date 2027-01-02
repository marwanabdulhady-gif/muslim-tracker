import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/tab_layout.dart' show TabShape;
import '../../data/quran/quran_text.dart' show arabicDigits;
import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../ui/crayon.dart';
import '../ui/motion.dart';
import 'notebook.dart';

/// A line of the notebook's contents page: a corner, or a page pinned to the
/// top row.
class IndexEntry {
  final String id, label;
  final Color color;
  final List<PageTab> pages;

  /// Its pages put away from the side.
  final Set<String> rest;

  /// A page of some corner standing in the top row on its own.
  final bool pinned;
  const IndexEntry(this.id, this.label, this.color, this.pages, {this.pinned = false, this.rest = const {}});
}

/// The notebook's contents page, where its tabs are arranged.
///
/// One rule for everything in it: a line's little tab is the tab itself. Full,
/// it stands at the top of the notebook; touched, it is put away, and only its
/// pencil outline stays here, with the corner still in the room. Dragged, it
/// moves. Its name opens it.
class IndexPage extends StatefulWidget {
  final List<IndexEntry> entries;
  final Set<String> away, pins;
  final Set<String> fixed;
  final TabShape shape;
  final bool her;

  /// No more pages can be pinned.
  final bool pinsFull;
  final ValueChanged<String> onToggle, onPin, onOpen;
  final ValueChanged<TabShape> onShape;
  final void Function(String corner, String page) onPage, onRest;
  final ValueChanged<List<String>> onOrder;
  final double below;

  /// Back to the user's own arrangement, after a ready one was picked.
  final VoidCallback? onMine;

  /// The page is ruled every 36; a line of the index takes two of them.
  static const head = 118.0, line = 72.0;
  const IndexPage({super.key, required this.entries, required this.away, required this.pins, required this.fixed, required this.shape, this.her = false, this.pinsFull = false, required this.onToggle, required this.onPin, required this.onOpen, required this.onShape, required this.onPage, required this.onRest, required this.onOrder, this.below = 0, this.onMine});

  @override
  State<IndexPage> createState() => _IndexPageState();
}

class _IndexPageState extends State<IndexPage> {
  String? _open; // the corner whose pages are shown

  /// Large writing needs taller lines.
  double _big(BuildContext context) => MediaQuery.textScalerOf(context).scale(10) / 10;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    var place = 0;
    final places = {for (final e in widget.entries) e.id: widget.away.contains(e.id) ? 0 : ++place};
    final big = math.max(1.0, _big(context));
    return CustomScrollView(slivers: [
      SliverToBoxAdapter(
        child: SizedBox(
          height: IndexPage.head * big,
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const SizedBox(height: 2),
                // on one line, a little smaller where the writing is large
                FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.get('indexTitle'), style: TextStyle(fontFamily: l10n.isRtl ? 'Aref Ruqaa' : 'Caveat', fontSize: l10n.isRtl ? 29 : 31, height: 1.36, color: context.coachInk))),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text('${l10n.get('indexTap', her: widget.her)}\n${l10n.get('indexDrag', her: widget.her)}', style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.5)),
                ),
              ]),
            ),
            for (final (id, name) in const [(TabShape.calm, 'indexCalm'), (TabShape.full, 'indexFull')])
              Padding(padding: const EdgeInsets.only(top: 8), child: _Shape(l10n.get(name), id == TabShape.calm ? 3 : 7, on: widget.shape == id, onTap: () => widget.onShape(id))),
          ]),
        ),
      ),
      SliverReorderableList(
        itemCount: widget.entries.length,
        onReorder: (from, to) {
          if (to > from) to--;
          _carry(from, to);
        },
        proxyDecorator: (child, i, _) => Transform.rotate(
          angle: -0.018,
          child: CustomPaint(painter: _Strip(context.isDark), child: Material(color: Colors.transparent, child: child)),
        ),
        itemBuilder: (context, i) {
          final e = widget.entries[i];
          return KeyedSubtree(key: ValueKey('idx_${e.id}'), child: _line(context, e, i, places[e.id]!));
        },
      ),
      if (widget.onMine != null)
        SliverToBoxAdapter(child: Align(alignment: AlignmentDirectional.centerStart, child: InkWord(l10n.get('indexReturn', her: widget.her), small: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: widget.onMine!))),
      SliverToBoxAdapter(child: SizedBox(height: 24 + widget.below)),
    ]);
  }

  /// A line put in another place; what is fixed stays first.
  void _carry(int from, int to) {
    final ids = [for (final e in widget.entries) e.id], first = ids.takeWhile(widget.fixed.contains).length;
    if (from < first) return;
    final id = ids.removeAt(from);
    ids.insert(to.clamp(first, ids.length), id);
    widget.onOrder(ids);
  }

  Widget _line(BuildContext context, IndexEntry e, int i, int place) {
    final away = place == 0, fixed = widget.fixed.contains(e.id), open = _open == e.id && e.pages.length > 1;
    final text = context.text, l10n = AppLocalizations.of(context), big = math.max(1.0, _big(context));
    final tab = Semantics(
      button: !fixed,
      toggled: !away,
      label: e.label,
      customSemanticsActions: fixed
          ? null
          : {
              CustomSemanticsAction(label: l10n.get('indexUp')): () => _carry(i, i - 1),
              CustomSemanticsAction(label: l10n.get('indexDown')): () => _carry(i, i + 1),
            },
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: fixed
            ? null
            : () {
                HapticFeedback.selectionClick();
                widget.onToggle(e.id);
              },
        child: SizedBox(
          width: 54,
          height: 50,
          child: Align(alignment: const AlignmentDirectional(-1, 0.2), child: CustomPaint(size: const Size(42, 32), painter: LittleTab(e.color, away: away, pin: e.pinned))),
        ),
      ),
    );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SizedBox(
        height: (open ? 54 : IndexPage.line) * big,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          fixed ? tab : ReorderableDragStartListener(index: i, child: tab),
          Expanded(
            child: TapScale(
              scale: 0.985,
              onTap: () => widget.onOpen(e.id),
              child: SizedBox(
                height: (open ? 54 : IndexPage.line) * big,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const SizedBox(height: 16),
                  LayoutBuilder(builder: (context, box) {
                    // neither may push the other off the line
                    Widget fits(double part, String words, TextStyle? style) => ConstrainedBox(
                          constraints: BoxConstraints(maxWidth: box.maxWidth * part),
                          child: FittedBox(fit: BoxFit.scaleDown, child: Text(words, maxLines: 1, style: style)),
                        );
                    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      fits(0.52, e.label, text.titleMedium?.copyWith(color: away ? context.pencil : context.myInk, fontWeight: away ? FontWeight.w500 : FontWeight.w800, height: 1.25)),
                      const SizedBox(width: 8),
                      Expanded(child: SizedBox(height: 12, child: CustomPaint(painter: _Dots(context.pencil.withValues(alpha: 0.5))))),
                      const SizedBox(width: 8),
                      fits(0.34, away ? l10n.get('indexInRoom') : l10n.isRtl ? arabicDigits(place) : '$place', text.titleSmall?.copyWith(color: context.pencil, height: 1.25, fontWeight: away ? FontWeight.w400 : null)),
                    ]);
                  }),
                  if (e.pages.length > 1 && !open) Padding(padding: const EdgeInsets.only(top: 5), child: Align(alignment: AlignmentDirectional.centerStart, child: FittedBox(fit: BoxFit.scaleDown, child: Text(e.pages.map((p) => p.label).join(' · '), maxLines: 1, style: text.bodySmall?.copyWith(color: context.pencil.withValues(alpha: away ? 0.75 : 1), height: 1.3))))),
                ]),
              ),
            ),
          ),
          SizedBox(
            width: 34,
            height: 56,
            child: e.pages.length < 2
                ? null
                : Semantics(
                    container: true,
                    button: true,
                    expanded: open,
                    label: '${e.label}: ${l10n.get('indexPages')}',
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => setState(() => _open = open ? null : e.id),
                      child: CustomPaint(painter: _Chevron(context.pencil, up: open)),
                    ),
                  ),
          ),
        ]),
      ),
      if (open) ...[
        for (final p in e.pages) _pageLine(context, e, p, (((e.pages.length * 44 + 18) / 36).ceil() * 36 - 18) / e.pages.length * big),
      ],
    ]);
  }

  /// One of a corner's pages: its side tab, its name, and the pin that puts it
  /// at the top too.
  Widget _pageLine(BuildContext context, IndexEntry e, PageTab p, double high) {
    final l10n = AppLocalizations.of(context), pinned = widget.pins.contains(p.id), rest = e.rest.contains(p.id);
    return Padding(
      padding: const EdgeInsetsDirectional.only(start: 40, end: 34),
      child: SizedBox(
        height: high,
        child: Row(children: [
          Semantics(
            container: true,
            button: true,
            toggled: !rest,
            label: p.label,
            child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              HapticFeedback.selectionClick();
              widget.onRest(e.id, p.id);
            },
            child: SizedBox(width: 44, height: 44, child: Align(alignment: AlignmentDirectional.centerStart, child: CustomPaint(size: const Size(30, 22), painter: LittleSide(p.color, away: rest, left: Directionality.of(context) == TextDirection.rtl)))),
          ),
          ),
          Expanded(
            child: TapScale(
              onTap: () => widget.onPage(e.id, p.id),
              child: Align(alignment: AlignmentDirectional.centerStart, child: Text(p.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: rest ? context.pencil : context.myInk, fontWeight: rest ? FontWeight.w400 : null))),
            ),
          ),
          if (pinned || !widget.pinsFull)
            Semantics(
              container: true,
              button: true,
              label: l10n.fmt(pinned ? 'indexUnpin' : 'indexPin', {'page': p.label}, her: widget.her),
              excludeSemantics: true,
              child: TapScale(
                onTap: () {
                  HapticFeedback.selectionClick();
                  widget.onPin(p.id);
                },
                child: SizedBox(
                  height: 44,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (pinned)
                      CustomPaint(
                        painter: SwashPainter(const Color(0xFFE9A93C).withValues(alpha: 0.4), seed: 4, rtl: l10n.isRtl),
                        child: Padding(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), child: Text(l10n.get('indexOnTop'), style: context.text.titleSmall?.copyWith(color: context.myInk, fontWeight: FontWeight.w800))),
                      )
                    else
                      const SizedBox(width: 14),
                    SizedBox(width: 30, height: 34, child: CustomPaint(painter: PinMark(pinned, pencil: context.pencil))),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    );
  }
}

/// A tab as it stands in the top row, small; at rest, only its outline.
class LittleTab extends CustomPainter {
  final Color color;
  final bool away, pin;
  const LittleTab(this.color, {this.away = false, this.pin = false});

  static Path shape(Size s) => Path()
    ..moveTo(0, s.height)
    ..lineTo(1, 10)
    ..quadraticBezierTo(2, 1, 11, 1.5)
    ..lineTo(s.width - 11, 0.8)
    ..quadraticBezierTo(s.width - 2, 1, s.width - 1, 11)
    ..lineTo(s.width, s.height);

  @override
  void paint(Canvas canvas, Size s) {
    final p = shape(s);
    if (away) {
      final line = strokeP(const Color(0xFF9A8E80), 1.5);
      for (final m in p.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 7.5) {
          canvas.drawPath(m.extractPath(d, d + 4.2), line);
        }
      }
      canvas.drawLine(Offset(-3, s.height), Offset(s.width + 3, s.height), strokeP(const Color(0x669A8E80), 1.3));
      return;
    }
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
    c.drawPath(Path.from(p)..close(), fillP(color));
    canvas.drawPath(Path.from(p)..close(), fillP(Color.lerp(color, Colors.white, 0.1)!.withValues(alpha: 0.45)));
    // the page's edge it stands behind
    canvas.drawLine(Offset(-4, s.height + 0.5), Offset(s.width + 4, s.height - 0.5), strokeP(const Color(0xFF7A5A44), 1.8));
    if (pin) {
      canvas.save();
      canvas.translate(s.width / 2 - 8, 5);
      const PinMark(true, pencil: Color(0xFF6F6353)).paint(canvas, const Size(16, 21));
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(LittleTab old) => old.color != color || old.away != away || old.pin != pin;
}

/// A side tab, small: full, or only its outline while it is put away.
class LittleSide extends CustomPainter {
  final Color color;
  final bool away, left;
  const LittleSide(this.color, {required this.away, required this.left});

  @override
  void paint(Canvas canvas, Size s) {
    if (left) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width - 9, 0.6)
      ..quadraticBezierTo(s.width - 1, 1.5, s.width - 1, 9)
      ..lineTo(s.width - 0.5, s.height - 9)
      ..quadraticBezierTo(s.width - 1, s.height - 1, s.width - 10, s.height - 0.6)
      ..lineTo(0, s.height);
    if (away) {
      for (final m in p.computeMetrics()) {
        for (var d = 0.0; d < m.length; d += 7.5) {
          canvas.drawPath(m.extractPath(d, d + 4.2), strokeP(const Color(0xFF9A8E80), 1.5));
        }
      }
      return;
    }
    CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0).drawPath(Path.from(p)..close(), fillP(color));
    canvas.drawLine(Offset(0, -3), Offset(0, s.height + 3), strokeP(const Color(0xFF7A5A44), 1.7));
  }

  @override
  bool shouldRepaint(LittleSide old) => old.color != color || old.away != away || old.left != left;
}

/// A drawing pin: pencilled, or in red once it holds something.
class PinMark extends CustomPainter {
  final bool on;
  final Color pencil;
  const PinMark(this.on, {required this.pencil});

  @override
  void paint(Canvas canvas, Size s) {
    canvas.save();
    canvas.translate(s.width / 2, s.height / 2);
    canvas.scale(math.min(s.width / 26, s.height / 32));
    canvas.rotate(0.32);
    final head = Path()
      ..moveTo(-6, -12)
      ..lineTo(6, -12)
      ..quadraticBezierTo(4, -6, 5, -2)
      ..quadraticBezierTo(9, 0, 9, 3)
      ..lineTo(-9, 3)
      ..quadraticBezierTo(-9, 0, -5, -2)
      ..quadraticBezierTo(-4, -6, -6, -12)
      ..close();
    if (on) {
      final c = CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
      c.drawLine(const Offset(0, 3), const Offset(0, 14), strokeP(const Color(0xFF6B5A4A), 2));
      c.drawPath(head, fillP(const Color(0xFFD9584F)));
    } else {
      final pen = strokeP(pencil.withValues(alpha: 0.75), 1.7);
      canvas
        ..drawLine(const Offset(0, 3), const Offset(0, 14), pen)
        ..drawPath(head, pen);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PinMark old) => old.on != on || old.pencil != pencil;
}

/// A ready arrangement: a little notebook with its tabs, and its name.
class _Shape extends StatelessWidget {
  final String name;
  final int tabs;
  final bool on;
  final VoidCallback onTap;
  const _Shape(this.name, this.tabs, {required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: on,
        child: TapScale(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(start: 10),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              CustomPaint(size: const Size(62, 46), painter: TinyNotebook(tabs, rtl: Directionality.of(context) == TextDirection.rtl, dark: context.isDark)),
              CustomPaint(
                painter: on ? SwashPainter(const Color(0xFFE9A93C).withValues(alpha: 0.42), seed: name.length, rtl: Directionality.of(context) == TextDirection.rtl) : null,
                child: Container(constraints: const BoxConstraints(maxWidth: 66), padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3), child: FittedBox(fit: BoxFit.scaleDown, child: Text(name, maxLines: 1, style: context.text.titleSmall?.copyWith(color: on ? context.myInk : context.pencil, fontWeight: on ? FontWeight.w800 : FontWeight.w500, height: 1.25)))),
              ),
            ]),
          ),
        ),
      );
}

class TinyNotebook extends CustomPainter {
  final int tabs;
  final bool rtl, dark;
  const TinyNotebook(this.tabs, {this.rtl = true, this.dark = false});
  static const colors = [Color(0xFFF3C766), Color(0xFFA9CDB6), Color(0xFFB9D08B), Color(0xFFF0B8C4), Color(0xFFA8CBE0), Color(0xFFCDB6DA), Color(0xFFE7A79B)];

  @override
  void paint(Canvas canvas, Size s) {
    if (!rtl) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
    final cols = tabs == 3 ? [colors[0], colors[1], colors[5]] : colors;
    final w = tabs == 3 ? 12.0 : (s.width - 10) / 7;
    for (final (i, col) in cols.indexed) {
      final r = s.width - 5 - i * (w + (tabs == 3 ? 3 : 0));
      c.drawPath(
          Path()
            ..moveTo(r - w, 16)
            ..lineTo(r - w + 0.5, 6)
            ..quadraticBezierTo(r - w + 1, 3, r - w + 3, 3)
            ..lineTo(r - 2.5, 3)
            ..quadraticBezierTo(r - 0.5, 3, r - 0.5, 6)
            ..lineTo(r, 16)
            ..close(),
          fillP(col));
    }
    final page = Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(2, 12, s.width - 1, s.height - 2), const Radius.circular(3)));
    dark ? canvas.drawPath(page, fillP(const Color(0xFF453E34))) : c.drawPath(page, fillP(const Color(0xFFFFF6E0)));
    canvas.drawPath(page, strokeP(dark ? const Color(0x99A9A193) : const Color(0xAA7A5A44), 1.2));
    canvas.drawLine(Offset(s.width - 9, 14), Offset(s.width - 9, s.height - 4), strokeP(const Color(0x88D9776E), 1));
    for (var y = 21.0; y < s.height - 5; y += 7) {
      canvas.drawLine(Offset(8, y), Offset(s.width - 14, y), strokeP(const Color(0x557E9CC0), 1));
    }
  }

  @override
  bool shouldRepaint(TinyNotebook old) => old.tabs != tabs || old.rtl != rtl || old.dark != dark;
}

/// The lines of a contents page, on the index's own tab.
class IndexMark extends CustomPainter {
  final Color color;
  final bool rtl;
  const IndexMark(this.color, {this.rtl = true});

  @override
  void paint(Canvas canvas, Size s) {
    if (!rtl) {
      canvas.translate(s.width, 0);
      canvas.scale(-1, 1);
    }
    final pen = strokeP(color, 1.9);
    for (final (i, y) in [s.height * 0.2, s.height * 0.5, s.height * 0.8].indexed) {
      canvas.drawCircle(Offset(s.width - 2, y), 1.5, fillP(color));
      canvas.drawLine(Offset(s.width - 6.5, y + (i.isOdd ? 0.5 : -0.3)), Offset(i == 1 ? 3 : 0.5, y + (i.isOdd ? -0.4 : 0.5)), pen);
    }
  }

  @override
  bool shouldRepaint(IndexMark old) => old.color != color || old.rtl != rtl;
}

/// Pencil dots from a name to its place.
class _Dots extends CustomPainter {
  final Color color;
  const _Dots(this.color);

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.Random(3), dot = Paint()..color = color;
    for (var x = 3.0; x < s.width - 2; x += 7) {
      canvas.drawCircle(Offset(x, s.height - 5 + r.nextDouble() * 0.9), 1.05, dot);
    }
  }

  @override
  bool shouldRepaint(_Dots old) => old.color != color;
}

class _Chevron extends CustomPainter {
  final Color color;
  final bool up;
  const _Chevron(this.color, {required this.up});

  @override
  void paint(Canvas canvas, Size s) {
    final c = Offset(s.width / 2 - 2, s.height / 2), d = up ? -1.0 : 1.0;
    canvas.drawPath(
        Path()
          ..moveTo(c.dx - 6, c.dy - 3 * d)
          ..quadraticBezierTo(c.dx - 2, c.dy + d, c.dx, c.dy + 3.4 * d)
          ..quadraticBezierTo(c.dx + 2, c.dy + d, c.dx + 6.4, c.dy - 3.2 * d),
        strokeP(color, 2));
  }

  @override
  bool shouldRepaint(_Chevron old) => old.up != up || old.color != color;
}

/// The strip of paper a line becomes while it is carried.
class _Strip extends CustomPainter {
  final bool dark;
  const _Strip(this.dark);

  @override
  void paint(Canvas canvas, Size s) {
    final r = math.Random(5), p = Path()..moveTo(-8, 3);
    for (var x = -8.0; x <= s.width + 6; x += 10) {
      p.lineTo(x, 1.5 + r.nextDouble() * 2);
    }
    p.lineTo(s.width + 6, s.height - 2);
    for (var x = s.width + 6; x >= -8; x -= 10) {
      p.lineTo(x, s.height - 1 - r.nextDouble() * 2);
    }
    p.close();
    canvas
      ..drawShadow(p, const Color(0xFF4A2C1C), 7, false)
      ..drawPath(p, Paint()..color = dark ? const Color(0xFF453E34) : const Color(0xFFFFFBEF))
      ..drawPath(p, strokeP(const Color(0x66806040), 1));
  }

  @override
  bool shouldRepaint(_Strip old) => old.dark != dark;
}
