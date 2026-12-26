import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logic/health_source.dart';

/// MethodChannel bridge to the phone's health store.
///
/// Channel contract (`muslim_leader/health`, implemented natively in
/// MainActivity.kt / AppDelegate.swift):
///   availability()                  -> String, a HealthAvailability name
///   requestPermission()             -> bool
///   readToday({startMs, endMs})     -> Map with nullable int fields
///                                      steps / sleepMinutes /
///                                      exerciseMinutes, or null
///
/// The window is local midnight → now, computed here so both platforms
/// agree on "today"; sleep is the sleep that ended inside that window
/// (last night), steps/exercise are sums inside it.
///
/// No new pub dependency: HealthKit is a system framework on iOS, and
/// Health Connect on Android needs the Jetpack client — until that
/// dependency is approved, the Android handler honestly answers
/// `notWired` (see docs/health-native-reading.md for the wiring steps).
/// Every failure maps to an availability/false/null; this never throws
/// into the UI and never reads without the proposeHealthReading gate.
class MethodChannelHealthSource implements HealthSource {
  const MethodChannelHealthSource({
    MethodChannel channel = const MethodChannel('muslim_leader/health'),
    bool? supportedOverride,
    DateTime Function()? clock,
  })  : _channel = channel,
        _supportedOverride = supportedOverride,
        _clock = clock;

  final MethodChannel _channel;
  final bool? _supportedOverride;
  final DateTime Function()? _clock;

  bool get _supported =>
      _supportedOverride ??
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.android ||
              defaultTargetPlatform == TargetPlatform.iOS));

  @override
  Future<HealthAvailability> availability() async {
    if (!_supported) return HealthAvailability.notSupported;
    try {
      final raw = await _channel.invokeMethod<String>('availability');
      return HealthAvailability.values.firstWhere(
        (a) => a.name == raw,
        orElse: () => HealthAvailability.unknown,
      );
    } on MissingPluginException {
      return HealthAvailability.notSupported;
    } on PlatformException {
      return HealthAvailability.unknown;
    }
  }

  @override
  Future<bool> requestPermission() async {
    if (!_supported) return false;
    try {
      return await _channel.invokeMethod<bool>('requestPermission') ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  @override
  Future<HealthDayReading?> readToday() async {
    if (!_supported) return null;
    final now = (_clock ?? DateTime.now)();
    final start = DateTime(now.year, now.month, now.day);
    try {
      final raw = await _channel.invokeMethod<Object?>('readToday', {
        'startMs': start.millisecondsSinceEpoch,
        'endMs': now.millisecondsSinceEpoch,
      });
      return HealthDayReading.fromMap(raw);
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
    }
  }
}
