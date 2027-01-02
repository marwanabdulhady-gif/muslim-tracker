import 'package:flutter/painting.dart' show Color;

/// The plant of rest: a leaf for each time the phone was put down for ten
/// minutes. Nothing takes a leaf back. It has nothing to do with worship.
class RestPlant {
  static const key = 'restLeaves';
  static const clay = Color(0xFF6FAE9B);

  /// Until it is full grown, and another one is begun. The phone counts the
  /// same (LEAVES in FloatingLife.kt).
  static const full = 12;

  final int leaves; // all of them, since the beginning
  const RestPlant(this.leaves);

  /// Those that are full grown.
  int get grown => leaves ~/ full;

  /// Leaves on the one that is growing.
  int get now => leaves % full;

  /// How big a pot with [leaves] of its twelve is drawn.
  static double growthOf(int leaves) => 0.02 + 0.98 * leaves / full;
}
