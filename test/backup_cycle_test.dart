import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:muslim_leader/logic/data_export.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/gamification_stats.dart';
import 'package:muslim_leader/services/cloud_backup.dart';

/// Full backup cycle with synthetic data, using only existing logic:
/// seed the Hive boxes -> export with [DataExport] (the same gathering
/// DataExportCard does) -> wipe every box -> restore -> re-export and
/// compare. Two restore paths are covered: rebuilding from the exported
/// JSON via the models' fromJson, and the app's real restore,
/// [CloudBackup.sync] against an in-memory remote.
///
/// Note: the app has no user-facing "import this export" flow yet — the
/// first leg proves the export carries enough to rebuild the boxes, it
/// does not claim a restore button exists.

class _FakeRemote implements BackupRemote {
  final Map<String, Map<String, dynamic>> dayRows = {};
  final Map<String, CloudDoc> docRows = {};
  Map<String, dynamic>? stats;

  T _json<T>(T v) => jsonDecode(jsonEncode(v)) as T;

  @override
  Future<Set<String>> dayIds() async => dayRows.keys.toSet();
  @override
  Future<Map<String, Map<String, dynamic>>> days() async =>
      {for (final e in dayRows.entries) e.key: _json(e.value)};
  @override
  Future<void> putDays(Map<String, Map<String, dynamic>> days) async =>
      days.forEach((k, v) => dayRows[k] = _json(v));
  @override
  Future<Map<String, CloudDoc>> docs() async => {...docRows};
  @override
  Future<void> putDoc(String key, CloudDoc doc) async =>
      docRows[key] = (content: _json(doc.content), updatedAt: doc.updatedAt);
  @override
  Future<int?> totalXp() async => stats?['total_xp'] as int?;
  @override
  Future<void> putStats(Map<String, dynamic> s) async => stats = _json(s);
}

const _uid = 'cycle-user';
String _id(String day) => '${day}_adultMale_$_uid';
final _exportedAt = DateTime(2026, 12, 25, 18, 0);

Box get _settings => Hive.box('settings');
Box get _docs => Hive.box('user_docs');
Box<DailyEntry> get _days => Hive.box<DailyEntry>('daily_entries');
Box<GamificationStats> get _stats => Hive.box<GamificationStats>('gamification_stats');

Future<void> _wipe() async {
  await _settings.clear();
  await _docs.clear();
  await _days.clear();
  await _stats.clear();
}

Future<void> _seed() async {
  await _settings.putAll({
    'onboarded': true,
    'userRole': 1,
    'cityId': 'jeddah',
    'locale': 'ar',
    'habits': ['prayer', 'water'],
    'remindWater': true,
    'khatma': {'start': '2026-12-01T00:00:00.000', 'days': 30, 'startPage': 1},
    // Credential-shaped: must be stripped from the export and never restored.
    'authToken': 'should-not-leak',
  });
  final day1 = DailyEntry(
    id: _id('2026-12-24'),
    quranRead: true,
    quranPages: 5,
    waterIntake: 7,
    mainTask: 'مراجعة',
    mainTaskCompleted: true,
    salawatCount: 12,
    reflection: 'الحمد لله',
  );
  day1.prayerStatus['fajr'] = PrayerDetails(fard: true, onTime: true);
  await _days.put(day1.id, day1);
  await _days.put(
    _id('2026-12-25'),
    DailyEntry(id: _id('2026-12-25'), waterIntake: 3, childMood: 'calm'),
  );
  await _docs.put(
    '${_uid}_expenses',
    jsonEncode({
      'data': {
        'items': [
          {'id': 'e1', 'amount': 42.5, 'category': 'food', 'day': '2026-12-24'},
        ],
        'monthlyBudget': 1000,
      },
      'updatedAt': '2026-12-24T10:00:00.000',
    }),
  );
  await _docs.put(
    '${_uid}_heart',
    jsonEncode({
      'data': {'mood': 'calm'},
      'updatedAt': '2026-12-24T11:00:00.000',
    }),
  );
  await _stats.put(
    'user_stats',
    GamificationStats(
      totalXP: 90,
      currentStreak: 3,
      longestStreak: 5,
      badges: {'first': true},
      lastActiveDate: DateTime(2026, 12, 25, 9),
    ),
  );
}

/// The exact gathering DataExportCard performs, with a fixed clock.
Map<String, dynamic> _export() => DataExport.build(
      dailyEntries: [for (final e in _days.values) e.toJson()],
      settings: _settings.toMap(),
      userDocs: _docs.toMap(),
      gamification: _stats.values.isEmpty ? null : _stats.values.first.toJson(),
      exportedAt: _exportedAt,
    );

void main() {
  setUpAll(() async {
    Hive.registerAdapter(PrayerDetailsAdapter());
    Hive.registerAdapter(DailyEntryAdapter());
    Hive.registerAdapter(GamificationStatsAdapter());
    await Hive.openBox('settings', bytes: Uint8List(0));
    await Hive.openBox('user_docs', bytes: Uint8List(0));
    await Hive.openBox<DailyEntry>('daily_entries', bytes: Uint8List(0));
    await Hive.openBox<GamificationStats>('gamification_stats', bytes: Uint8List(0));
  });
  setUp(() async {
    await _wipe();
    await _seed();
  });
  tearDownAll(Hive.close);

  test('export -> wipe -> restore from the exported JSON -> identical re-export', () async {
    final encoded = DataExport.encode(_export());
    expect(encoded, isNot(contains('should-not-leak')));

    await _wipe();
    expect(_settings.isEmpty && _docs.isEmpty && _days.isEmpty && _stats.isEmpty, isTrue);

    // Restore from the export alone, through the existing model parsers.
    final decoded = jsonDecode(encoded) as Map<String, dynamic>;
    expect(decoded['schemaVersion'], DataExport.schemaVersion);
    await _settings.putAll(Map<String, dynamic>.from(decoded['settings'] as Map));
    for (final e in decoded['dailyEntries'] as List) {
      final entry = DailyEntry.fromJson(Map<String, dynamic>.from(e as Map));
      await _days.put(entry.id, entry);
    }
    await _docs.putAll(Map<String, dynamic>.from(decoded['userDocs'] as Map));
    await _stats.put(
      'user_stats',
      GamificationStats.fromJson(Map<String, dynamic>.from(decoded['gamification'] as Map)),
    );

    // Spot-check the restored values, then the whole document.
    expect(_settings.get('cityId'), 'jeddah');
    expect(_settings.containsKey('authToken'), isFalse);
    expect(_days.get(_id('2026-12-24'))!.prayerStatus['fajr']!.fard, isTrue);
    expect(_days.get(_id('2026-12-24'))!.reflection, 'الحمد لله');
    expect(_stats.get('user_stats')!.totalXP, 90);
    expect(jsonDecode(DataExport.encode(_export())), decoded);
  });

  test('backup -> wipe -> CloudBackup restore -> export matches the original data', () async {
    final original = jsonDecode(DataExport.encode(_export())) as Map<String, dynamic>;
    final cloud = _FakeRemote();

    // Backup: first sync uploads days, docs, allow-listed settings, stats.
    expect(await CloudBackup(_uid, cloud).sync(), isFalse);
    expect(cloud.dayRows.keys.toSet(), {_id('2026-12-24'), _id('2026-12-25')});
    expect(cloud.docRows.keys, containsAll(['expenses', 'heart', 'settings']));
    expect(cloud.docRows['settings']!.content.containsKey('authToken'), isFalse);
    expect(cloud.stats!['total_xp'], 90);
    expect((await CloudBackup(_uid, cloud).verify()).complete, isTrue);

    await _wipe();
    expect(_days.isEmpty && _docs.isEmpty, isTrue);

    // Restore: a fresh install brings everything back.
    expect(await CloudBackup(_uid, cloud).sync(), isTrue);
    final restored = jsonDecode(DataExport.encode(_export())) as Map<String, dynamic>;
    expect(restored['dailyEntries'], original['dailyEntries']);
    expect(restored['userDocs'], original['userDocs']);
    // Settings come back through the backup allow-list; CloudBackup also
    // writes its own bookkeeping keys, so compare the original subset.
    final restoredSettings = restored['settings'] as Map;
    for (final e in (original['settings'] as Map).entries) {
      expect(restoredSettings[e.key], e.value, reason: 'setting ${e.key}');
    }
    expect(restoredSettings.containsKey('authToken'), isFalse);
    // Known split: CloudBackup only uploads stats; the gamification
    // provider fetches them separately, so they are not back yet here.
    expect(_stats.isEmpty, isTrue);
    expect(cloud.stats!['total_xp'], 90);
  });
}
