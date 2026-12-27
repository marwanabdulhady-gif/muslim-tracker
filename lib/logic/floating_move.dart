import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'companion.dart' show Say;

/// Today's sport, for the coach over other apps to offer. It shows between
/// [from] and [until], and never in the last minutes of a prayer's time.
class FloatingMove {
  final DateTime from, until;
  final Say line;
  final int minutes;
  const FloatingMove({required this.from, required this.until, required this.line, required this.minutes});
}

/// Null when there is nothing to do today, or it is done. The sport page says
/// what comes here.
final floatingMoveProvider = Provider<FloatingMove?>((ref) => null);
