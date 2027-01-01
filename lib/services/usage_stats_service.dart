import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../logic/screen_time.dart';

/// Bridge to Android's UsageStatsManager (see MainActivity.kt).
///
/// The phone only reports aggregate foreground time per app for today. The
/// data is read on the device after the user grants usage access in Android
/// Settings; unsupported platforms and missing plugins degrade quietly.
class UsageStats {
  static const channelName = 'muslim_leader/usage';
  static const ownPackage = 'com.marwanabdulhady.korrasti';

  static const _channel = MethodChannel(channelName);

  static bool get supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<ScreenTimeSnapshot> loadToday({
    DateTime? now,
    MethodChannel channel = _channel,
  }) async {
    final at = now ?? DateTime.now();
    // An explicitly supplied channel (tests / a future fake) is always tried;
    // the platform gate only guards the real native bridge.
    if (!supported && identical(channel, _channel)) {
      return ScreenTimeSnapshot.empty(ScreenTimeStatus.unsupported, at);
    }
    try {
      final granted = await channel.invokeMethod<bool>('hasUsageAccess') ?? false;
      if (!granted) return ScreenTimeSnapshot.empty(ScreenTimeStatus.denied, at);

      final begin = DateTime(at.year, at.month, at.day);
      final raw = await channel.invokeMethod<dynamic>('todayUsage', {
        'beginMs': begin.millisecondsSinceEpoch,
        'endMs': at.millisecondsSinceEpoch,
      });
      return parseToday(raw, checkedAt: at);
    } on MissingPluginException {
      return ScreenTimeSnapshot.empty(ScreenTimeStatus.unsupported, at);
    } catch (_) {
      return ScreenTimeSnapshot.empty(ScreenTimeStatus.unavailable, at);
    }
  }

  static Future<bool> openSettings({MethodChannel channel = _channel}) async {
    if (!supported && identical(channel, _channel)) return false;
    try {
      return await channel.invokeMethod<bool>('openUsageAccessSettings') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Parses the native payload: either a bare list of rows or
  /// `{granted: bool, apps: [...]}`.
  static ScreenTimeSnapshot parseToday(Object? raw, {required DateTime checkedAt}) {
    List<dynamic> rows = const [];
    var granted = true;
    if (raw is Map) {
      granted = raw['granted'] != false;
      final value = raw['apps'];
      if (value is List) rows = value;
    } else if (raw is List) {
      rows = raw;
    }
    if (!granted) return ScreenTimeSnapshot.empty(ScreenTimeStatus.denied, checkedAt);

    final stats = <AppUsageStat>[];
    for (final row in rows) {
      if (row is! Map) continue;
      final packageName = '${row['packageName'] ?? ''}'.trim();
      if (packageName.isEmpty) continue;
      final foregroundMs = (row['foregroundMs'] as num?)?.toInt() ??
          (row['foreground'] as num?)?.toInt() ??
          0;
      final lastUsedMs = (row['lastUsedMs'] as num?)?.toInt();
      stats.add(AppUsageStat(
        packageName: packageName,
        label: '${row['label'] ?? ''}',
        foreground: Duration(milliseconds: foregroundMs),
        lastUsedAt: lastUsedMs == null || lastUsedMs <= 0
            ? null
            : DateTime.fromMillisecondsSinceEpoch(lastUsedMs),
      ));
    }
    return summarizeScreenTime(
      stats,
      checkedAt: checkedAt,
      excludedPackages: const {ownPackage},
    );
  }
}
