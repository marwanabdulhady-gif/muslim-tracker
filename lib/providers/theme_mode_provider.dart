import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/day_light.dart';
import '../theme/app_palette.dart';
import 'rukhsah_provider.dart';

/// The paper the user writes on. [day] follows the hours: the light on the
/// paper changes from Fajr to Maghrib, and it's night paper after Isha.
enum PaperLook { day, light, dark, system }

/// Saved in the Hive settings box. [PaperLook.day] until the user chooses.
final paperLookProvider = StateNotifierProvider<PaperLookNotifier, PaperLook>((ref) => PaperLookNotifier());

class PaperLookNotifier extends StateNotifier<PaperLook> {
  static const _key = 'themeMode';

  PaperLookNotifier() : super(PaperLook.values.asNameMap()[Hive.box('settings').get(_key)] ?? PaperLook.day);

  void set(PaperLook look) {
    state = look;
    Hive.box('settings').put(_key, look.name);
  }
}

final themeModeProvider = Provider<ThemeMode>((ref) => switch (ref.watch(paperLookProvider)) {
      PaperLook.light => ThemeMode.light,
      PaperLook.dark => ThemeMode.dark,
      PaperLook.system => ThemeMode.system,
      PaperLook.day => ref.watch(dayLightProvider.select((l) => l.isNight)) ? ThemeMode.dark : ThemeMode.light,
    });

/// The light on the paper now, or null when the user picked one fixed look.
final paperTintProvider = Provider<PaperTint?>((ref) {
  if (ref.watch(paperLookProvider) != PaperLook.day) return null;
  final (color, amount) = ref.watch(dayLightProvider.select((l) => (l.tint, l.tintAmount)));
  // a day of rest warms the paper a little
  if (ref.watch(restingProvider)) return PaperTint(Color.lerp(color, const Color(0xFFF9DDDA), 0.45)!, amount);
  return PaperTint(color, amount);
});
