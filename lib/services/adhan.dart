import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:intl/intl.dart' show DateFormat;

import '../l10n/app_localizations.dart';
import '../logic/adhan_plan.dart';
import 'notification_service.dart';

/// The adhan out loud, on Android (Adhan.kt plays it, with the app closed too).
/// Elsewhere nothing here does anything.
class Adhan {
  static const _ch = MethodChannel('korrasti/adhan');

  static bool get _android => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  /// Whether this phone can do it: known once [init] has run.
  static final works = ValueNotifier(false);

  /// The prayer being called right now ('asr'), or null.
  static final sounding = ValueNotifier<String?>(null);

  /// The file ('' or 'fajr') being tried out in Settings.
  static final listening = ValueNotifier<String?>(null);

  static Future<T?> _call<T>(String method, [Object? arguments]) async {
    if (!_android) return null;
    try {
      return await _ch.invokeMethod<T>(method, arguments);
    } on MissingPluginException {
      return null;
    }
  }

  static Future<void> init() async {
    if (!_android) return;
    _ch.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'sounding':
          sounding.value = call.arguments as String?;
        case 'listened':
          listening.value = null;
        case 'opened':
          _opened(call.arguments as String?);
      }
    });
    works.value = await _call<bool>('works') ?? false;
    sounding.value = await _call<String>('sounding');
    _opened(await _call<String>('opened'));
  }

  static void _opened(String? prayer) {
    if (prayer != null) NotificationService.opened.value = 'adhan:$prayer';
  }

  /// Replaces everything planned before.
  static Future<void> plan({required AdhanPrefs prefs, required List<AdhanCall> calls, required String lang}) async {
    final l10n = AppLocalizations(Locale(lang));
    await _call<void>('plan', jsonEncode({
      'volume': prefs.volume.level,
      'evenSilent': prefs.evenSilent,
      'channel': l10n.get('adhan'),
      'stop': l10n.get('adhanEndListen'),
      'calls': [for (final c in calls) _json(prefs, c.prayer, c.at, l10n.fmt('prayerInTitle', {'p': l10n.get(c.prayer)}), l10n, lang)],
    }));
  }

  static Map<String, Object> _json(AdhanPrefs prefs, String prayer, DateTime at, String title, AppLocalizations l10n, String lang) {
    return {
      'at': at.millisecondsSinceEpoch,
      'key': prayer,
      'file': prefs.slotFor(prayer),
      'title': title,
      'body': l10n.fmt('prayerInBody', {'t': DateFormat('h:mm a', lang).format(at)}),
    };
  }

  /// One adhan a minute from now, to see that the phone lets it through.
  static Future<void> tryInAMinute(AdhanPrefs prefs, String lang) {
    final l10n = AppLocalizations(Locale(lang));
    final at = DateTime.now().add(const Duration(minutes: 1));
    return _call<void>('trial', jsonEncode(_json(prefs, 'dhuhr', at, l10n.get('adhanTrialTitle'), l10n, lang)));
  }

  static Future<void> clear() async {
    await stop();
    await _call<void>('plan', '{}');
  }

  /// Silences the adhan that is sounding, at once.
  static Future<void> stop() async {
    if (sounding.value == null) return;
    await _call<void>('stop');
  }

  static Future<void> listen(String file, AdhanVolume volume) async {
    listening.value = file;
    if (await _call<bool>('listen', {'file': file, 'volume': volume.level}) != true) listening.value = null;
  }

  static Future<void> endListen() async {
    if (listening.value == null) return;
    listening.value = null;
    await _call<void>('endListen');
  }

  /// Copies an audio file the user picks into the app; gives its name, or null
  /// if none was picked. Throws a [PlatformException] if it can't be played.
  static Future<String?> pick({required bool fajr}) => _call<String>('pick', fajr ? 'fajr' : '');

  static Future<bool> canBeOnTime() async => await _call<bool>('canBeOnTime') ?? true;

  static Future<void> askOnTime() => _call<void>('askOnTime');

  static Future<String> maker() async => await _call<String>('maker') ?? '';
}
