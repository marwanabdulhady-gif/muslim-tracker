import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logic/bank_sms.dart';

/// Bridge to the Android inbox (see MainActivity.kt). Everything stays on
/// the phone; on other platforms it reports "not available".
class SmsReader {
  static const _ch = MethodChannel('muslim_leader/sms');

  /// Off by default: the READ_SMS permission it needs makes Play Protect block
  /// the APK when it's installed from a browser or a chat app. To bring it
  /// back (e.g. for a Play Store build), add READ_SMS to AndroidManifest.xml
  /// and build with --dart-define=BANK_SMS=true.
  static const enabled = bool.fromEnvironment('BANK_SMS');

  static bool get supported => enabled && !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<bool> hasPermission() async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('hasPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestPermission() async {
    if (!supported) return false;
    try {
      return await _ch.invokeMethod<bool>('requestPermission') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Inbox messages newer than [since], newest first.
  static Future<List<SmsMessage>> read(DateTime since, {int limit = 400}) async {
    if (!supported) return const [];
    final raw = await _ch.invokeMethod<List<dynamic>>('read', {'since': since.millisecondsSinceEpoch, 'limit': limit}) ?? const [];
    return [
      for (final r in raw)
        if (r is Map)
          SmsMessage(
            r['sender'] as String? ?? '',
            r['body'] as String? ?? '',
            DateTime.fromMillisecondsSinceEpoch((r['date'] as num?)?.toInt() ?? 0),
          ),
    ];
  }
}
