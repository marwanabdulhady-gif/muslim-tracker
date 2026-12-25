import 'dart:convert';

/// Builds the user's own data export (roadmap item 11, DPIA open item).
///
/// The export is a structured, machine-readable JSON document the person
/// can keep, inspect, or move elsewhere — the same shape GDPR Art. 20
/// describes for data portability. It is built entirely on-device from
/// the local Hive boxes; nothing is uploaded to produce it.
///
/// Two safety rules, both tested:
///  * credential-shaped keys (token / password / secret / api key) are
///    dropped at any depth, so an export pasted somewhere careless does
///    not carry a session with it;
///  * values JSON cannot hold (DateTime, sets, non-string map keys,
///    unknown objects) are converted instead of crashing the export.
class DataExport {
  static const schemaVersion = 1;

  static final _secretKey = RegExp(
    r'(token|password|passwd|secret|api[_-]?key|anon[_-]?key|refresh)',
    caseSensitive: false,
  );

  static Map<String, dynamic> build({
    required List<Map<String, dynamic>> dailyEntries,
    required Map<dynamic, dynamic> settings,
    required Map<dynamic, dynamic> userDocs,
    Map<String, dynamic>? gamification,
    required DateTime exportedAt,
  }) {
    final entries = [...dailyEntries]
      ..sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));
    return {
      'app': 'korrasti',
      'schemaVersion': schemaVersion,
      'exportedAt': exportedAt.toIso8601String(),
      'dailyEntries': sanitize(entries),
      'settings': sanitize(settings),
      'userDocs': sanitize(userDocs),
      if (gamification != null) 'gamification': sanitize(gamification),
    };
  }

  static String encode(Map<String, dynamic> export) =>
      const JsonEncoder.withIndent('  ').convert(export);

  /// Deep-converts [value] into JSON-safe data, dropping secret keys.
  static Object? sanitize(Object? value) {
    if (value == null || value is num || value is bool || value is String) {
      return value;
    }
    if (value is DateTime) return value.toIso8601String();
    if (value is Map) {
      return <String, dynamic>{
        for (final e in value.entries)
          if (!_secretKey.hasMatch('${e.key}'))
            '${e.key}': sanitize(e.value),
      };
    }
    if (value is Iterable) return [for (final v in value) sanitize(v)];
    return value.toString();
  }
}
