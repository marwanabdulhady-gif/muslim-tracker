import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The coach as a small button over other apps (see FloatingCoach.kt).
///
/// The phone side only shows pictures made here, so the app doesn't have to
/// run while the button waits.
class FloatingCoach {
  static const _ch = MethodChannel('muslim_leader/floating');

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<T?> _ask<T>(String method, [Object? args]) async {
    if (!supported) return null;
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null; // tests, or a build without the button
    } on PlatformException catch (e) {
      debugPrint('floating coach $method: $e');
      return null;
    }
  }

  /// The user allowed the app to appear over other apps.
  static Future<bool> allowed() async => await _ask<bool>('allowed') ?? false;
  static Future<bool> isOn() async => await _ask<bool>('isOn') ?? false;

  /// Opens the phone's page where that is allowed.
  static Future<void> askPermission() => _ask<void>('askPermission');

  /// Opens the phone's page about this app.
  static Future<void> openAppInfo() => _ask<void>('appInfo');

  static Future<bool> turnOn() async => await _ask<bool>('turnOn') ?? false;

  static Future<void> turnOff() async {
    _last = null;
    await _ask<void>('turnOff');
  }

  /// Turns it off and removes the pictures of the day from the phone.
  static Future<void> clear() async {
    _last = null;
    await _ask<void>('clear');
  }

  static String? _last;

  /// Leaves new pictures for the button, unless [key] says nothing changed.
  /// They are only drawn when needed.
  static Future<void> save(String key, Future<Map<String, Object>> Function() draw) async {
    if (!supported || key == _last) return;
    _last = key;
    try {
      await _ask<void>('save', await draw());
    } catch (e) {
      _last = null;
      debugPrint('floating coach pictures: $e');
    }
  }
}
