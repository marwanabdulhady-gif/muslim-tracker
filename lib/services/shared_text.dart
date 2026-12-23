import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Text the user shared into the app from another one, such as a bank message
/// (see ShareActivity.kt). Needs no permission: the app sees only what the
/// user picked. It's kept in memory until taken, never written down.
class SharedText {
  static const _ch = MethodChannel('muslim_leader/share');

  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Hands over text that is already waiting, then any that arrives later.
  static Future<void> listen(void Function(String text) onText) async {
    if (!supported) return;
    Future<void> take() async {
      try {
        final text = await _ch.invokeMethod<String>('take');
        if (text != null && text.trim().isNotEmpty) onText(text);
      } on MissingPluginException {
        // tests, or a build without the share entry
      }
    }

    _ch.setMethodCallHandler((call) async {
      if (call.method == 'arrived') await take();
    });
    await take();
  }

  static void stop() => _ch.setMethodCallHandler(null);
}
