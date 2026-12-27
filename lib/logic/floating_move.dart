import 'companion.dart' show Say;

/// Something to move for, that the coach over other apps may offer.
class FloatingMove {
  final DateTime from, until;
  final Say line;
  final int minutes;
  const FloatingMove({required this.from, required this.until, required this.line, required this.minutes});

  /// The same offer a minute later is no news: nothing is drawn or planned again.
  @override
  bool operator ==(Object other) =>
      other is FloatingMove && other.from == from && other.until == until && other.minutes == minutes && other.line.ar == line.ar;

  @override
  int get hashCode => Object.hash(from, until, minutes, line.ar);
}
