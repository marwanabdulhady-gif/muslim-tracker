import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// What the phone says about its battery. Needs no permission.
class PhonePower {
  static const _channel = MethodChannel('muslim_leader/power');

  /// Whether the user has the battery saver on.
  static Future<bool> saving() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
    try {
      return await _channel.invokeMethod<bool>('saving') ?? false;
    } catch (_) {
      return false; // nobody to ask
    }
  }

  /// Keeps the screen lit, while something is done with the phone put down.
  static Future<void> stayOn(bool on) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await const MethodChannel('muslim_leader/screen').invokeMethod<void>('keepOn', on);
    } catch (_) {
      // it goes dark as usual
    }
  }
}
