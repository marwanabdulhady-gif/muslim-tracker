import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// How long each step of the last opening took, in thousandths of a second
/// from the start of the app's own code. Kept in memory only, and written
/// under the build's number in Settings in test builds, so a real phone can
/// tell what a computer can't.
class StartTimes {
  static final _clock = Stopwatch()..start();
  static final marks = <String, int>{};

  /// How long the phone had been starting the app before its own code ran;
  /// null where nobody can say.
  static int? before;

  /// Notes the first time [step] is reached.
  static void mark(String step) => marks.putIfAbsent(step, () => _clock.elapsedMilliseconds);

  static Future<void> askPhone() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      final up = await const MethodChannel('muslim_leader/power').invokeMethod<int>('upFor');
      if (up != null) before = up - _clock.elapsedMilliseconds;
    } catch (_) {
      // an older phone, or nobody to ask
    }
  }

  /// "640 · cover 90 · data 300 · room 420 · open 1300"
  static String get line => [
        if (before case final b?) '$b',
        for (final e in marks.entries) '${e.key} ${e.value}',
      ].join(' · ');
}
