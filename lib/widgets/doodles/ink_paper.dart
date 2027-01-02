import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../logic/ink.dart';

/// What is on the paper, and what the hand holds.
class InkPen extends ChangeNotifier {
  InkPen({List<InkStroke> strokes = const [], this.tool = InkTool.crayon, this.color = const Color(0xFF2A3350), this.width = 16}) : _strokes = List.unmodifiable(strokes);

  InkTool tool;
  Color color;
  double width; // against [Strokes.across]
  bool rubbing = false; // the eraser is in hand

  List<InkStroke> _strokes;
  final List<List<InkStroke>> _before = [];
  List<InkStroke> get strokes => _strokes;
  bool get isEmpty => _strokes.isEmpty;
  bool get canUndo => _before.isNotEmpty;

  /// The line being drawn now.
  InkStroke? live;

  void hold({InkTool? tool, Color? color, double? width}) {
    this.tool = tool ?? this.tool;
    this.color = color ?? this.color;
    this.width = width ?? this.width;
    rubbing = false;
    notifyListeners();
  }

  void rub() {
    rubbing = true;
    notifyListeners();
  }

  void undo() {
    if (_before.isEmpty) return;
    _strokes = _before.removeLast();
    notifyListeners();
  }

  void clear() {
    if (isEmpty) return;
    _change(const []);
    notifyListeners();
  }

  void _change(List<InkStroke> to) {
    _before.add(_strokes);
    if (_before.length > 60) _before.removeAt(0);
    _strokes = List.unmodifiable(to);
  }

  List<InkStroke>? _rubbed; // as it was before this rub

  void _down(Offset at) {
    if (rubbing) {
      _rubbed = _strokes;
      return _move(at);
    }
    live = InkStroke(tool, color, width, [at]);
    notifyListeners();
  }

  void _move(Offset at) {
    if (rubbing) {
      final left = [for (final s in _strokes) if (!s.near(at, 22)) s];
      if (left.length == _strokes.length) return;
      _strokes = List.unmodifiable(left);
      return notifyListeners();
    }
    final line = live;
    if (line == null || (line.points.last - at).distance < 3) return;
    line.points.add(at);
    notifyListeners();
  }

  void _up() {
    if (_rubbed case final was?) {
      if (was.length != _strokes.length) _before.add(was);
      _rubbed = null;
      return notifyListeners();
    }
    if (live case final line?) {
      live = null;
      _change([..._strokes, line]);
      notifyListeners();
    }
  }

  void _drop() {
    live = null;
    if (_rubbed case final was?) _strokes = was;
    _rubbed = null;
    notifyListeners();
  }
}

/// Paper to draw or write on with a finger. It has no colour of its own, so
/// what lies under it shows. With [onScroll], a second finger moves the page
/// instead and the line it began is taken back.
class InkPaper extends StatefulWidget {
  final InkPen pen;
  final double height;
  final ValueChanged<double>? onScroll;
  final String? label;
  const InkPaper({super.key, required this.pen, required this.height, this.onScroll, this.label});

  @override
  State<InkPaper> createState() => _InkPaperState();
}

class _InkPaperState extends State<InkPaper> {
  final _fingers = <int>{};
  int? _draws;

  Offset _on(PointerEvent e, double width) => Offset(e.localPosition.dx.clamp(0, width), e.localPosition.dy.clamp(0, widget.height)) * (Strokes.across / width);

  void _lift(PointerEvent e, {bool dropped = false}) {
    _fingers.remove(e.pointer);
    if (_draws != e.pointer) return;
    _draws = null;
    dropped ? widget.pen._drop() : widget.pen._up();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final width = box.maxWidth;
        return Semantics(
          label: widget.label,
          child: RawGestureDetector(
            // a page or a scroll view around it doesn't get the line
            gestures: {EagerGestureRecognizer: GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {})},
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) {
                _fingers.add(e.pointer);
                if (_fingers.length == 1) {
                  _draws = e.pointer;
                  widget.pen._down(_on(e, width));
                } else if (_draws != null) {
                  _draws = null;
                  widget.pen._drop();
                }
              },
              onPointerMove: (e) {
                if (_draws == e.pointer) return widget.pen._move(_on(e, width));
                if (_fingers.length > 1) widget.onScroll?.call(e.delta.dy / _fingers.length);
              },
              onPointerUp: _lift,
              onPointerCancel: (e) => _lift(e, dropped: true),
              child: SizedBox(
                width: width,
                height: widget.height,
                child: ClipRect(
                  child: Stack(fit: StackFit.expand, children: [
                    RepaintBoundary(child: ListenableBuilder(listenable: widget.pen, builder: (_, __) => CustomPaint(painter: _InkPainter(widget.pen.strokes)))),
                    RepaintBoundary(child: CustomPaint(painter: _LivePainter(widget.pen))),
                  ]),
                ),
              ),
            ),
          ),
        );
      });
}

/// A finished drawing, as wide as the room it's given.
class InkPicture extends StatelessWidget {
  final List<InkStroke> strokes;
  final double? height; // as deep as it was drawn when left out
  const InkPicture(this.strokes, {super.key, this.height});

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, box) => RepaintBoundary(
          child: CustomPaint(size: Size(box.maxWidth, height ?? Strokes.depth(strokes) * box.maxWidth / Strokes.across), painter: _InkPainter(strokes)),
        ),
      );
}

class _InkPainter extends CustomPainter {
  final List<InkStroke> strokes;
  const _InkPainter(this.strokes);

  @override
  void paint(Canvas canvas, Size size) => paintInk(canvas, strokes, size.width);

  @override
  bool shouldRepaint(_InkPainter old) => !identical(old.strokes, strokes) && !listEquals(old.strokes, strokes);
}

class _LivePainter extends CustomPainter {
  final InkPen pen;
  _LivePainter(this.pen) : super(repaint: pen);

  @override
  void paint(Canvas canvas, Size size) {
    if (pen.live case final line?) paintInk(canvas, [line], size.width);
  }

  @override
  bool shouldRepaint(_LivePainter old) => old.pen != pen;
}
