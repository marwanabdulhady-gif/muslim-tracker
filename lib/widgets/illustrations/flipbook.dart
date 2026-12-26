import 'dart:async';

import 'package:flutter/widgets.dart';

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
    if (_untouched * page.inMilliseconds > (_staying > 0 ? longPatience : patience).inMilliseconds * _beats) return _rest();
    for (final turn in [..._smooth, if (_beat % _beats < step) ..._books]) {
      turn();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _away = state != AppLifecycleState.resumed;
    _away ? _rest() : _wake();
  }
}

/// A drawing in the flipbook. [page] counts up while it can be seen; it stops
/// in tabs and under pages where animations are off.
mixin FlipbookState<T extends StatefulWidget> on State<T> {
  final page = ValueNotifier(0);
  bool _open = false;

  /// Whether it moves at every beat.
  bool get smooth => false;

  void _next() => page.value++;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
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

/// Builds with the page number, again for each page.
class Flip extends StatefulWidget {
  final Widget Function(BuildContext context, int page, Widget? child) builder;
  final Widget? child;
  const Flip({super.key, required this.builder, this.child});

  @override
  State<Flip> createState() => _FlipState();
}

class _FlipState extends State<Flip> with FlipbookState {
  @override
  Widget build(BuildContext context) => ValueListenableBuilder(valueListenable: page, builder: widget.builder, child: widget.child);
}
