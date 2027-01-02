import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../config/supabase_config.dart';
import '../data/family/doors.dart';
import '../l10n/app_localizations.dart';
import 'package:flutter/widgets.dart' show Locale;

/// Lets the phone look for a knock while the app is closed (Knocks.kt). It
/// gets a key of its own, which can only hear who is at the door.
abstract class KnockWatch {
  static const channel = MethodChannel('muslim_leader/knocks'), box = 'knockKey';
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Once someone is in a circle, or waits at a door. Quietly does nothing
  /// where the server doesn't have the step.
  static Future<void> start(DoorsBackend doors, String uid, {required String lang, required bool her}) async {
    if (!supported) return;
    try {
      final settings = Hive.box('settings'), kept = settings.get(box);
      String key;
      if (kept is List && kept.length == 2 && kept[0] == uid) {
        key = kept[1] as String;
      } else {
        key = await doors.makeKnockKey();
        await settings.put(box, [uid, key]);
      }
      final l10n = AppLocalizations(Locale(lang));
      String say(String k) => l10n.get(k, her: her);
      String about(String k) => l10n.get('${k}_f') == '${k}_f' ? say(k) : l10n.get('${k}_f', her: her);
      await channel.invokeMethod('start', {
        'url': SupabaseConfig.url,
        'anon': SupabaseConfig.anonKey,
        'key': key,
        'channel': say('noticeChannel'),
        'title': say('noticeKnockTitle'),
        'him': say('noticeKnock'),
        'her': about('noticeKnock'),
        'openTitle': say('noticeOpenTitle'),
        'open': say('noticeOpen'),
      });
    } catch (e) {
      debugPrint('knocks: $e');
    }
  }

  /// On signing out, or deleting the account: the key ends with it.
  static Future<void> stop(DoorsBackend doors) async {
    final settings = Hive.box('settings'), kept = settings.get(box);
    await settings.delete(box);
    if (kept is List && kept.length == 2) {
      try {
        await doors.dropKnockKey(kept[1] as String).timeout(const Duration(seconds: 4));
      } catch (e) {
        debugPrint('knocks: $e');
      }
    }
    if (!supported) return;
    try {
      await channel.invokeMethod('stop');
    } catch (_) {}
  }
}
