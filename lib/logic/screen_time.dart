/// On-device screen-time model (Android UsageStats). Nothing here leaves the
/// phone unless the app's own coach context explicitly asks for totals.

enum ScreenTimeStatus { ready, denied, unsupported, unavailable, disabled }

class AppUsageStat {
  final String packageName;
  final String label;
  final Duration foreground;
  final DateTime? lastUsedAt;

  const AppUsageStat({
    required this.packageName,
    this.label = '',
    required this.foreground,
    this.lastUsedAt,
  });

  String get displayName => label.trim().isNotEmpty ? label.trim() : packageName;
}

class ScreenTimeSnapshot {
  final ScreenTimeStatus status;
  final DateTime checkedAt;
  final List<AppUsageStat> apps;

  const ScreenTimeSnapshot({
    required this.status,
    required this.checkedAt,
    this.apps = const [],
  });

  factory ScreenTimeSnapshot.empty(ScreenTimeStatus status, DateTime checkedAt) =>
      ScreenTimeSnapshot(status: status, checkedAt: checkedAt);

  bool get isReady => status == ScreenTimeStatus.ready;
  bool get hasAccess => isReady;

  Duration get total => apps.fold<Duration>(Duration.zero, (sum, app) => sum + app.foreground);
  int get totalMinutes => total.inMinutes;

  AppUsageStat? get topApp => apps.isEmpty ? null : apps.first;

  bool isOverLimit(int limitMinutes) => isReady && totalMinutes > limitMinutes;

  String formattedTotal({required bool arabic}) => formatScreenDuration(total, arabic: arabic);
}

/// Merges duplicate package rows, drops excluded packages (this app) and
/// zero/negative rows, then sorts busiest-first.
ScreenTimeSnapshot summarizeScreenTime(
  Iterable<AppUsageStat> stats, {
  required DateTime checkedAt,
  Set<String> excludedPackages = const {},
  ScreenTimeStatus status = ScreenTimeStatus.ready,
}) {
  final byPackage = <String, AppUsageStat>{};
  for (final stat in stats) {
    if (stat.packageName.isEmpty || excludedPackages.contains(stat.packageName)) continue;
    if (stat.foreground <= Duration.zero) continue;
    final old = byPackage[stat.packageName];
    if (old == null) {
      byPackage[stat.packageName] = stat;
    } else {
      final DateTime? last;
      if (old.lastUsedAt != null && stat.lastUsedAt != null) {
        last = old.lastUsedAt!.isAfter(stat.lastUsedAt!) ? old.lastUsedAt : stat.lastUsedAt;
      } else {
        last = old.lastUsedAt ?? stat.lastUsedAt;
      }
      byPackage[stat.packageName] = AppUsageStat(
        packageName: stat.packageName,
        label: old.label.trim().isNotEmpty ? old.label : stat.label,
        foreground: old.foreground + stat.foreground,
        lastUsedAt: last,
      );
    }
  }
  final apps = byPackage.values.toList()
    ..sort((a, b) => b.foreground.compareTo(a.foreground));
  return ScreenTimeSnapshot(status: status, checkedAt: checkedAt, apps: List.unmodifiable(apps));
}

/// Short human duration used by the coach, insights and settings card.
String formatScreenDuration(Duration duration, {required bool arabic}) {
  final totalMinutes = duration.inMinutes;
  if (totalMinutes < 60) {
    return arabic ? '$totalMinutes دقيقة' : '${totalMinutes}m';
  }
  final hours = totalMinutes ~/ 60;
  final minutes = totalMinutes % 60;
  if (arabic) {
    return minutes == 0 ? '$hours ساعة' : '$hours ساعة و$minutes دقيقة';
  }
  return minutes == 0 ? '${hours}h' : '${hours}h ${minutes}m';
}
