import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../../services/phone_power.dart';

/// The one hand that turns every moving drawing's pages, ten a second. The
/// screen is only drawn again when a page turns, and when nobody has touched
/// it for a while the drawings rest, to spare the battery. People move at three
/// times that ([beat]): a body needs it to look alive.
class Flipbook with WidgetsBindingObserver {
  Flipbook._();
  static final _hand = Flipbook._();

  static const page = Duration(milliseconds: 100);
  static const _beats = 3; // in a page
  static final beat = page ~/ _beats;

  /// How long the drawings go on after the last touch.
  static const patience = Duration(seconds: 30);

  /// The same while the phone is saving its battery.
  static const savingPatience = Duration(seconds: 6);
  bool _saving = false;

  Future<void> _askSaving() async => _saving = await PhonePower.saving();

  /// The same while a living place is looked at: it's there to be watched, and
  /// most screens go dark before that by themselves.
  static const watchedPatience = Duration(minutes: 3), savingWatched = Duration(seconds: 20);
  int _watching = 0;

  static void watch() => _hand._watching++;
  static void unwatch() => _hand._watching--;

  /// The same while something is done together, with the phone put down.
  static const longPatience = Duration(minutes: 20);
  int _staying = 0;

  static void stay() {
    _hand._staying++;
    if (!_hand._empty) _hand._wake();
  }

  static void leave() => _hand._staying--;

  final _books = <VoidCallback>{}, _smooth = <VoidCallback>{};
  Timer? _timer;
  bool _quick = false; // the timer beats, rather than turning pages
  int _beat = 0;
  int _untouched = 0; // beats since the last touch
  bool _away = false; // the app isn't on the screen

  static void open(VoidCallback turn, {bool smooth = false}) {
    final h = _hand;
    if (h._empty) {
      final binding = WidgetsBinding.instance;
      binding.addObserver(h);
      binding.pointerRouter.addGlobalRoute(h._touched);
      final state = binding.lifecycleState;
      h._away = state != null && state != AppLifecycleState.resumed;
      h._askSaving();
    }
    (smooth ? h._smooth : h._books).add(turn);
    h._wake(); // something new to look at
  }

  static void close(VoidCallback turn) {
    final h = _hand;
    if (!(h._books.remove(turn) | h._smooth.remove(turn))) return;
    if (!h._empty) {
      if (h._timer != null) h._start();
      return;
    }
    h._rest();
    WidgetsBinding.instance
      ..removeObserver(h)
      ..pointerRouter.removeGlobalRoute(h._touched);
  }

  bool get _empty => _books.isEmpty && _smooth.isEmpty;

  void _touched(PointerEvent _) => _wake();

  void _wake() {
    _untouched = 0;
    if (!_away) _start();
  }

  void _start() {
    final quick = _smooth.isNotEmpty;
    if (_timer != null && quick == _quick) return;
    _timer?.cancel();
    _quick = quick;
    _timer = Timer.periodic(quick ? beat : page, _turn);
  }

  void _rest() {
    _timer?.cancel();
    _timer = null;
  }

  void _turn(Timer _) {
    final step = _quick ? 1 : _beats;
    _untouched += step;
    _beat += step;
    final long = _staying > 0 ? longPatience : (_watching > 0 ? (_saving ? savingWatched : watchedPatience) : (_saving ? savingPatience : patience));
    if (_untouched * page.inMilliseconds > long.inMilliseconds * _beats) return _rest();
    for (final turn in [..._smooth, if (_beat % _beats < step) ..._books]) {
      turn();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _away = state != AppLifecycleState.resumed;
    if (_away) return _rest();
    _askSaving();
    _wake();
  }
}

/// A drawing in the flipbook. [page] counts up while it can be seen; it stops
/// in tabs and under pages where animations are off, and while it is scrolled
/// out of sight.
///
/// Draw from it with [FlipPaint] or [FlipMove], not with an AnimatedBuilder:
/// anything rebuilt under a LayoutBuilder has the whole page around it laid out
/// and painted again, at every page.
mixin FlipbookState<T extends StatefulWidget> on State<T> {
  final page = ValueNotifier(0);
  bool _open = false;
  Size? _screen;

  /// Whether it moves at every beat.
  bool get smooth => false;

  /// How many beats one drawing of it stays, when it is too small for each to
  /// be seen.
  int get stride => 1;
  int _waited = 0;

  void _next() {
    if (++_waited < stride) return;
    _waited = 0;
    if (!_outOfSight) page.value += stride;
  }

  bool get _outOfSight {
    final box = context.findRenderObject(), screen = _screen;
    if (screen == null || box is! RenderBox || !box.attached || !box.hasSize) return false;
    const near = 60.0; // what sticks out of its box, or is about to come in
    final a = box.localToGlobal(Offset.zero), b = box.localToGlobal(box.size.bottomRight(Offset.zero));
    return (a.dy > screen.height + near && b.dy > screen.height + near) || (a.dy < -near && b.dy < -near);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _screen = MediaQuery.maybeSizeOf(context);
    final seen = TickerMode.valuesOf(context).enabled && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (seen == _open) return;
    _open = seen;
    seen ? Flipbook.open(_next, smooth: smooth) : Flipbook.close(_next);
  }

  @override
  void dispose() {
    if (_open) Flipbook.close(_next);
    page.dispose();
    super.dispose();
  }
}

/// Paints the picture for the page that [page] is on, again at each turn. Only
/// the painting is done again: nothing is built or laid out.
class FlipPaint extends StatelessWidget {
  final Listenable page;
  final CustomPainter Function() painter;
  final Size size;
  const FlipPaint({super.key, required this.page, required this.painter, this.size = Size.zero});

  @override
  Widget build(BuildContext context) => CustomPaint(size: size, painter: _TurningPainter(page, painter));
}

class _TurningPainter extends CustomPainter {
  final CustomPainter Function() now;
  CustomPainter? _drawn;
  _TurningPainter(Listenable page, this.now) : super(repaint: page);

  @override
  void paint(Canvas canvas, Size size) => (_drawn = now()).paint(canvas, size);

  @override
  bool shouldRepaint(_TurningPainter old) {
    final was = old._drawn, next = _drawn = now();
    return was == null || was.runtimeType != next.runtimeType || next.shouldRepaint(was);
  }

  @override
  bool shouldRebuildSemantics(_TurningPainter old) => false;
}

/// Moves [child] a little at each page, around its middle, without building or
/// laying out anything.
class FlipMove extends StatefulWidget {
  final Matrix4 Function(int page) move;

  /// At every beat, rather than page by page.
  final bool smooth;
  final Widget child;
  const FlipMove({super.key, required this.move, this.smooth = false, required this.child});

  @override
  State<FlipMove> createState() => _FlipMoveState();
}

class _FlipMoveState extends State<FlipMove> with FlipbookState {
  @override
  bool get smooth => widget.smooth;

  @override
  Widget build(BuildContext context) => _Moved(page: page, move: widget.move, child: RepaintBoundary(child: widget.child));
}

class _Moved extends SingleChildRenderObjectWidget {
  final ValueNotifier<int> page;
  final Matrix4 Function(int page) move;
  const _Moved({required this.page, required this.move, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMoved(page, move);

  @override
  void updateRenderObject(BuildContext context, _RenderMoved box) => box.move = move;
}

class _RenderMoved extends RenderProxyBox {
  final ValueNotifier<int> page; // the state's own, the same for as long as it lives
  Matrix4 Function(int page) _move;
  _RenderMoved(this.page, this._move);

  set move(Matrix4 Function(int page) to) {
    _move = to;
    markNeedsPaint();
  }

  @override
  bool get isRepaintBoundary => true;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    page.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    page.removeListener(markNeedsPaint);
    super.detach();
  }

  Matrix4 get _now {
    final middle = size.center(Offset.zero);
    return Matrix4.translationValues(middle.dx, middle.dy, 0)
      ..multiply(_move(page.value))
      ..multiply(Matrix4.translationValues(-middle.dx, -middle.dy, 0));
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) => transform.multiply(_now);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      result.addWithPaintTransform(transform: _now, position: position, hitTest: (result, at) => super.hitTestChildren(result, position: at));

  @override
  void paint(PaintingContext context, Offset offset) {
    context.pushTransform(needsCompositing, offset, _now, super.paint);
  }
}

/// Builds with the page number, again for each page; with [of], only when what
/// it makes of the page changes. For words. Drawings use [FlipPaint].
class Flip extends StatefulWidget {
  final Widget Function(BuildContext context, int page, Widget? child) builder;
  final Object? Function(int page)? of;
  final Widget? child;
  const Flip({super.key, required this.builder, this.of, this.child});

  @override
  State<Flip> createState() => _FlipState();
}

class _FlipState extends State<Flip> with FlipbookState {
  Object? _shown;

  @override
  void initState() {
    super.initState();
    page.addListener(() {
      final now = widget.of == null ? page.value : widget.of!(page.value);
      if (now != _shown) setState(() => _shown = now);
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, page.value, widget.child);
}
