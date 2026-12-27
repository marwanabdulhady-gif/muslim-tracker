import 'companion.dart' show Say;

/// Something to move for, that the coach over other apps may offer.
class FloatingMove {
  final DateTime from, until;
  final Say line;
  final int minutes;
  const FloatingMove({required this.from, required this.until, required this.line, required this.minutes});
}
