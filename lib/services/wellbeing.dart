import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logic/wellbeing.dart' show Span;

/// When the phone was in use (see Wellbeing.kt): from when to when, never what
/// was on it. It is read on the phone and stays there.
class Wellbeing {
  static const _ch = MethodChannel('muslim_leader/wellbeing');

  static Future<T?> _ask<T>(String method, [Object? args]) async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return null;
    try {
      return await _ch.invokeMethod<T>(method, args);
    } on MissingPluginException {
      return null; // tests
    } on PlatformException catch (e) {
      debugPrint('wellbeing $method: $e');
      return null;
    }
  }

  /// Whether this phone can tell at all.
  static Future<bool> supported() async => await _ask<bool>('supported') ?? false;

  /// The user allowed "usage access".
  static Future<bool> allowed() async => await _ask<bool>('allowed') ?? false;

  /// The coach over other apps already speaks of long phone use, so no note is sent for it.
  static Future<bool> guideSpeaks() async => await _ask<bool>('guideSpeaks') ?? false;

  /// Opens the phone's page where that is allowed.
  static Future<void> askAccess() => _ask<void>('askAccess');

  /// The times the phone was in use; null when that can't be known.
  static Future<List<Span>?> spans(DateTime from, DateTime to) async {
    final flat = await _ask<List<Object?>>('spans', {'from': from.millisecondsSinceEpoch, 'to': to.millisecondsSinceEpoch});
    if (flat == null) return null;
    DateTime at(int i) => DateTime.fromMillisecondsSinceEpoch(flat[i] as int);
    return [for (var i = 0; i + 1 < flat.length; i += 2) (from: at(i), to: at(i + 1))];
  }

  /// What the coach may say while the app is closed, and when.
  static Future<void> plan(Map<String, Object> plan) => _ask<void>('plan', jsonEncode(plan));

  /// No more watching, and nothing kept on the phone's side.
  static Future<void> stop() => _ask<void>('stop');
}
