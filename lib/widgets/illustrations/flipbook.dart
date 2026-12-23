import 'dart:async';

import 'package:flutter/widgets.dart';

/// The one hand that turns every moving drawing's pages, ten a second. The
/// screen is only drawn again when a page turns, and when nobody has touched
/// it for a while the drawings rest, to spare the battery.
class Flipbook with WidgetsBindingObserver {
  Flipbook._();
  static final _hand = Flipbook._();

  static const page = Duration(milliseconds: 100);

  /// How long the drawings go on after the last touch.
  static const patience = Duration(seconds: 30);

  final _books = <VoidCallback>{};
  Timer? _timer;
  int _untouched = 0; // pages since the last touch
  bool _away = false; // the app isn't on the screen

  static void open(VoidCallback turn) {
    final h = _hand;
    if (h._books.isEmpty) {
      final binding = WidgetsBinding.instance;
      binding.addObserver(h);
      binding.pointerRouter.addGlobalRoute(h._touched);
      final state = binding.lifecycleState;
      h._away = state != null && state != AppLifecycleState.resumed;
    }
    h._books.add(turn);
    h._wake(); // something new to look at
  }

  static void close(VoidCallback turn) {
    final h = _hand;
    if (!h._books.remove(turn) || h._books.isNotEmpty) return;
    h._rest();
    WidgetsBinding.instance
      ..removeObserver(h)
      ..pointerRouter.removeGlobalRoute(h._touched);
  }

  void _touched(PointerEvent _) => _wake();

  void _wake() {
    _untouched = 0;
    if (!_away) _timer ??= Timer.periodic(page, _turn);
  }

  void _rest() {
    _timer?.cancel();
    _timer = null;
  }

  void _turn(Timer _) {
    if (++_untouched * page.inMilliseconds > patience.inMilliseconds) return _rest();
    for (final turn in _books.toList()) {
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

  void _next() => page.value++;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final seen = TickerMode.valuesOf(context).enabled && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (seen == _open) return;
    _open = seen;
    seen ? Flipbook.open(_next) : Flipbook.close(_next);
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
