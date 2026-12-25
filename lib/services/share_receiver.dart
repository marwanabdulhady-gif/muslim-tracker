import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Text shared into the app from other apps (WhatsApp, SMS, browser…).
/// Android: ACTION_SEND intent handled in MainActivity. iOS needs a Share
/// Extension target (documented in docs/connectivity-research.md) — until
/// then this is a no-op there. No permission is involved on either side.
class ShareReceiver {
  static const _ch = MethodChannel('muslim_leader/share');
  static final _controller = StreamController<String>.broadcast();
  static bool _wired = false;

  static bool get supported => !kIsWeb && Platform.isAndroid;

  static Stream<String> get stream {
    _wire();
    return _controller.stream;
  }

  static void _wire() {
    if (_wired || !supported) return;
    _wired = true;
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'sharedText' && call.arguments is String) {
        final text = (call.arguments as String).trim();
        if (text.isNotEmpty) _controller.add(text);
      }
    });
  }

  /// Text that launched the app via share, if any. Consumed once natively.
  static Future<String?> initial() async {
    if (!supported) return null;
    _wire();
    try {
      final text = await _ch.invokeMethod<String>('initialSharedText');
      final t = text?.trim() ?? '';
      return t.isEmpty ? null : t;
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}
