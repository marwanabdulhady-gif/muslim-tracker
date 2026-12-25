import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// In-app text size multiplier on top of the OS accessibility scale.
/// Grandmother test: a few big chips (عادي / أكبر / …) — no slider.
final textScaleProvider = StateNotifierProvider<TextScaleNotifier, double>((ref) {
  return TextScaleNotifier();
});

class TextScaleNotifier extends StateNotifier<double> {
  TextScaleNotifier() : super(_load());

  /// Allowed steps. 1.5 is the ceiling so layouts stay readable on small phones;
  /// the OS scale is applied on top (capped at 2.0 total in main.dart).
  static const allowed = <double>[1.0, 1.15, 1.3, 1.5];

  static double _load() {
    final saved = Hive.box('settings').get('textScale', defaultValue: 1.0);
    final v = (saved as num?)?.toDouble() ?? 1.0;
    return allowed.contains(v) ? v : 1.0;
  }

  void set(double scale) {
    final v = allowed.contains(scale) ? scale : 1.0;
    state = v;
    Hive.box('settings').put('textScale', v);
  }
}

/// System font scale × in-app scale, clamped so nothing explodes.
/// Used by MaterialApp.builder — never disables the OS accessibility setting.
TextScaler composeTextScaler(BuildContext context, double appScale) {
  final system = MediaQuery.maybeTextScalerOf(context) ?? TextScaler.noScaling;
  final systemFactor = system.scale(1.0);
  final combined = (systemFactor * appScale).clamp(0.8, 2.0);
  return TextScaler.linear(combined);
}
