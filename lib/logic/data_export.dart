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
/// How much of the user's data an export carries. Sharing with an AI
/// assistant should not mean handing over everything: money questions
/// need the money doc, "how was today" needs one day.
enum ExportScope { all, moneyOnly, todayOnly }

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
    ExportScope scope = ExportScope.all,
    String todayId = '',
  }) {
    var entries = [...dailyEntries]
      ..sort((a, b) => '${a['id']}'.compareTo('${b['id']}'));
    var docs = userDocs;
    var includeSettings = true;
    var includeGamification = gamification != null;
    switch (scope) {
      case ExportScope.all:
        break;
      case ExportScope.moneyOnly:
        entries = const [];
        docs = {
          for (final e in userDocs.entries)
            if (e.key == 'expenses') e.key: e.value,
        };
        includeSettings = false;
        includeGamification = false;
      case ExportScope.todayOnly:
        entries = entries.where((e) => '${e['id']}' == todayId).toList();
        docs = const {};
        includeSettings = false;
        includeGamification = false;
    }
    return {
      'app': 'korrasti',
      'schemaVersion': schemaVersion,
      'exportedAt': exportedAt.toIso8601String(),
      'scope': scope.name,
      'dailyEntries': sanitize(entries),
      if (includeSettings) 'settings': sanitize(settings),
      'userDocs': sanitize(docs),
      if (includeGamification) 'gamification': sanitize(gamification),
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
