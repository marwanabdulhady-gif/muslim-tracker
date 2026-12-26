import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/adhan_plan.dart';
import '../services/adhan.dart';

/// The choices are saved under 'remindAdhan...', so they come along to a new
/// phone; the picked files stay on this one.
class AdhanPrefsNotifier extends StateNotifier<AdhanPrefs> {
  AdhanPrefsNotifier() : super(_saved());

  static Box get _box => Hive.box('settings');

  static AdhanPrefs _saved() {
    const d = AdhanPrefs();
    return AdhanPrefs(
      on: _box.get('remindAdhan', defaultValue: d.on) as bool,
      prayers: {...(_box.get('remindAdhanPrayers', defaultValue: adhanPrayers) as List).cast<String>()},
      volume: AdhanVolume.values.asNameMap()[_box.get('remindAdhanVolume')] ?? d.volume,
      evenSilent: _box.get('remindAdhanEvenSilent', defaultValue: d.evenSilent) as bool,
      file: _box.get('adhanFile') as String?,
      fajrFile: _box.get('adhanFileFajr') as String?,
    );
  }

  void set(AdhanPrefs next) {
    state = next;
    _box.putAll({
      'remindAdhan': next.on,
      'remindAdhanPrayers': [for (final k in adhanPrayers) if (next.prayers.contains(k)) k],
      'remindAdhanVolume': next.volume.name,
      'remindAdhanEvenSilent': next.evenSilent,
      'adhanFile': next.file,
      'adhanFileFajr': next.fajrFile,
    });
  }
}

final adhanPrefsProvider = StateNotifierProvider<AdhanPrefsNotifier, AdhanPrefs>((ref) => AdhanPrefsNotifier());

/// The prayer whose adhan is sounding now ('asr'), or null. [Adhan.stop] ends it.
final adhanSoundingProvider = Provider<String?>((ref) {
  Adhan.sounding.addListener(ref.invalidateSelf);
  ref.onDispose(() => Adhan.sounding.removeListener(ref.invalidateSelf));
  return Adhan.sounding.value;
});
