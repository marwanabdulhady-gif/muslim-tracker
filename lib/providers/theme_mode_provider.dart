import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Light / dark / system, saved in the Hive settings box.
final themeModeProvider = StateNotifierProvider<ThemeModeNotifier, ThemeMode>((ref) {
  return ThemeModeNotifier();
});

class ThemeModeNotifier extends StateNotifier<ThemeMode> {
  ThemeModeNotifier() : super(ThemeMode.light) {
    final saved = Hive.box('settings').get('themeMode', defaultValue: 'light') as String;
    state = ThemeMode.values.firstWhere((m) => m.name == saved, orElse: () => ThemeMode.light);
  }

  void set(ThemeMode mode) {
    state = mode;
    Hive.box('settings').put('themeMode', mode.name);
  }
}
