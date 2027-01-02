import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What the phone said: it was them, it wasn't (or they turned back), or the
/// phone has no lock of its own.
enum LockSaid { yes, no, none }

/// The phone's own lock, finger or face or number, asked by PhoneLock.kt with
/// what Android has built in. The app never sees what was used.
class PhoneLock {
  const PhoneLock();
  static const _channel = MethodChannel('muslim_leader/lock');

  Future<LockSaid> ask(String title) async {
    try {
      return switch (await _channel.invokeMethod<String>('ask', {'title': title})) { 'ok' => LockSaid.yes, 'none' => LockSaid.none, _ => LockSaid.no };
    } on MissingPluginException {
      return LockSaid.none; // not on Android
    } on PlatformException catch (e) {
      debugPrint('lock: $e');
      return LockSaid.no;
    }
  }

  /// Keeps what is on the screen out of screenshots and the list of open apps.
  Future<void> secret(bool on) async {
    try {
      await _channel.invokeMethod<void>('secret', on);
    } on MissingPluginException {
      // not on Android
    } on PlatformException catch (e) {
      debugPrint('lock: $e');
    }
  }
}

final phoneLockProvider = Provider<PhoneLock>((ref) => const PhoneLock());
