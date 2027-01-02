import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logic/prayer_rest.dart';

/// Something the user told the coach outside the app: [key] of [day], [at] a time.
typedef FloatingAnswer = ({String id, DateTime day, String key, DateTime at});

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
    _last = _drawing = null;
    await _ask<void>('turnOff');
  }

  /// Turns it off and removes the pictures of the day from the phone.
  static Future<void> clear() async {
    _last = _drawing = null;
    await _ask<void>('clear');
  }

  /// Called when the user answers the coach while the app is still in memory.
  static void listen(void Function()? onAnswer) =>
      _ch.setMethodCallHandler(onAnswer == null ? null : (call) async => call.method == 'answered' ? onAnswer() : null);

  /// What the user told the coach outside the app and isn't written yet.
  static Future<List<FloatingAnswer>> answers() async => [
        for (final a in await _ask<List<Object?>>('answers') ?? const [])
          if (a case {'id': final String id, 'at': final int at})
            (id: id, day: DateTime.parse(id.split(' ').first), key: id.split(' ').last, at: DateTime.fromMillisecondsSinceEpoch(at)),
      ];

  /// These answers are in the journal now.
  static Future<void> written(List<String> ids) => _ask<void>('written', ids);

  /// Where a tap on the coach leads: 'azkar_morning', 'azkar_evening' or 'coach'.
  static Future<String?> opens() => _ask<String>('opens');

  /// What to ask in the coming days; null stops the asking.
  static Future<void> plan(List<Map<String, Object>>? asks, {bool notices = false, bool gentle = false, bool wordless = false, List<String> rest = const []}) async {
    if (asks == null) _drawing = null;
    await _ask<void>('plan', asks == null ? null : {'asks': jsonEncode(asks), 'notices': notices, 'gentle': gentle, 'wordless': wordless, if (rest.isNotEmpty) 'rest': jsonEncode(rest)});
  }

  static String? _drawing;

  /// Draws the questions' pictures one by one, in the order given, and hands
  /// over each as it is done, so an app closed halfway goes on from there. The
  /// phone keeps them for as long as [art], the name of the set, stays the same.
  static Future<void> drawArt(String art, Map<String, Future<Uint8List> Function()> pictures) async {
    final job = '$art ${pictures.length}';
    if (!supported || _drawing == job) return;
    _drawing = job;
    try {
      final have = await _ask<List<Object?>>('art', art) ?? const [];
      for (final MapEntry(key: name, value: draw) in pictures.entries) {
        if (have.contains(name)) continue;
        if (_drawing != job) return;
        final picture = await draw();
        if (_drawing != job) return;
        await _ask<void>('saveArt', {'art': art, 'name': name, 'picture': picture});
        await Future<void>.delayed(const Duration(milliseconds: 16)); // let the app breathe
      }
    } catch (e) {
      debugPrint('floating coach questions: $e');
    } finally {
      if (_drawing == job) _drawing = null;
    }
  }

  /// The last days she asked not to be asked about prayer, over or not. It
  /// stays on the phone, and nothing says why.
  static Future<PrayerRest?> rest() async => switch (await _ask<List<Object?>>('rest')) {
        [final int from, final int until] => PrayerRest(DateTime.fromMillisecondsSinceEpoch(from), DateTime.fromMillisecondsSinceEpoch(until)),
        _ => null,
      };

  static Future<void> endRest() => _ask<void>('endRest');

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
