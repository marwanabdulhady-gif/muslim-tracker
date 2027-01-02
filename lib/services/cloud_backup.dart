import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/docs/journal.dart' show SupabaseJournal;
import '../data/docs/synced_doc.dart' show userDocsBox;
import '../models/daily_entry.dart';
import '../models/gamification_stats.dart';
import 'tile_copy.dart' show tileDocKey;

/// `user_docs` key that holds the phone's settings. The offline-coach app
/// (branch local-coach) must use its own key, because both apps can be
/// installed with the same account.
const settingsDocKey = 'settings';

/// Days changed on this phone that haven't reached the cloud yet.
class UnsyncedDays {
  static const _key = 'unsyncedDays';
  static Box get _box => Hive.box('settings');

  static Set<String> get all => {...((_box.get(_key) as List?) ?? const []).cast<String>()};
  static bool contains(String id) => all.contains(id);

  static Future<void> add(String id) async {
    final ids = all;
    if (ids.add(id)) await _box.put(_key, ids.toList());
  }

  static Future<void> remove(String id) async {
    final ids = all;
    if (ids.remove(id)) await _box.put(_key, ids.toList());
  }
}

/// A `user_docs` row.
typedef CloudDoc = ({Map<String, dynamic> content, DateTime updatedAt});

/// The signed-in user's rows in the cloud. Supabase in the app, in memory in tests.
abstract class BackupRemote {
  Future<Set<String>> dayIds();
  Future<Map<String, Map<String, dynamic>>> days();
  Future<void> putDays(Map<String, Map<String, dynamic>> days);
  Future<Map<String, CloudDoc>> docs();

  /// When each document was last saved, without reading what is in it.
  Future<Map<String, DateTime>> docDates();
  Future<void> putDoc(String key, CloudDoc doc);
  Future<int?> totalXp();
  Future<void> putStats(Map<String, dynamic> stats);
}

class SupabaseBackupRemote implements BackupRemote {
  final SupabaseClient client;
  final String uid;
  SupabaseBackupRemote(this.client, this.uid);

  static const _page = 500; // the API returns at most 1000 rows at a time

  Future<List<Map<String, dynamic>>> _dayRows(String columns) async {
    final rows = <Map<String, dynamic>>[];
    while (true) {
      final page = await client
          .from('daily_entries')
          .select(columns)
          .eq('user_id', uid)
          .order('date')
          .range(rows.length, rows.length + _page - 1);
      rows.addAll(page);
      if (page.length < _page) return rows;
    }
  }

  @override
  Future<Set<String>> dayIds() async => {for (final r in await _dayRows('date')) r['date'] as String};

  @override
  Future<Map<String, Map<String, dynamic>>> days() async => {
        for (final r in await _dayRows('date, content'))
          r['date'] as String: Map<String, dynamic>.from(r['content'] as Map),
      };

  @override
  Future<void> putDays(Map<String, Map<String, dynamic>> days) async {
    final now = DateTime.now().toUtc().toIso8601String();
    final rows = [
      for (final e in days.entries) {'user_id': uid, 'date': e.key, 'content': e.value, 'updated_at': now},
    ];
    for (var i = 0; i < rows.length; i += 100) {
      await client.from('daily_entries').upsert(rows.skip(i).take(100).toList(), onConflict: 'user_id,date');
    }
  }

  @override
  Future<Map<String, CloudDoc>> docs() async => {
        // the journal has its own copy, only when the user asks for one
        for (final r in await client.from('user_docs').select().eq('user_id', uid).not('key', 'like', '${SupabaseJournal.prefix}%').neq('key', tileDocKey))
          r['key'] as String: (
            content: Map<String, dynamic>.from(r['content'] as Map),
            updatedAt: DateTime.tryParse(r['updated_at'] as String? ?? '') ?? DateTime(1970),
          ),
      };

  @override
  Future<Map<String, DateTime>> docDates() async => {
        for (final r in await client.from('user_docs').select('key, updated_at').eq('user_id', uid).not('key', 'like', '${SupabaseJournal.prefix}%').neq('key', tileDocKey))
          r['key'] as String: DateTime.tryParse(r['updated_at'] as String? ?? '') ?? DateTime(1970),
      };

  @override
  Future<void> putDoc(String key, CloudDoc doc) => client.from('user_docs').upsert({
        'user_id': uid,
        'key': key,
        'content': doc.content,
        'updated_at': doc.updatedAt.toUtc().toIso8601String(),
      }, onConflict: 'user_id,key');

  @override
  Future<int?> totalXp() async {
    final row = await client.from('gamification_stats').select('total_xp').eq('user_id', uid).maybeSingle();
    return row?['total_xp'] as int?;
  }

  @override
  Future<void> putStats(Map<String, dynamic> stats) => client.from('gamification_stats').upsert({
        ...stats,
        'user_id': uid,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      });
}

/// What the last complete backup covered.
class BackupInfo {
  final DateTime at;
  final int days;
  const BackupInfo(this.at, this.days);
}

/// Keeps everything the user wrote both on the phone and in the cloud, so
/// reinstalling the app brings it all back.
///
/// The first [sync] on a phone reads every saved day: it uploads what the
/// cloud is missing, downloads what the phone is missing, and combines days
/// that differ so nothing recorded is lost. On a fresh install it also puts
/// the settings back. Later syncs only send what changed.
class CloudBackup {
  final String uid;
  final BackupRemote remote;
  CloudBackup(this.uid, this.remote);

  static Box get _settings => Hive.box('settings');
  static Box<DailyEntry> get _days => Hive.box<DailyEntry>('daily_entries');
  static Box get _docs => Hive.box(userDocsBox);

  String get _readyKey => 'backupReady_$uid';
  String get _sentKey => 'backupSettingsSent_$uid';
  String get _atKey => 'backupAt_$uid';
  String get _countKey => 'backupDays_$uid';
  static const _skippedKey = 'backupRestoreSkipped';

  /// Whether the first full sync has finished on this phone.
  bool get ready => _settings.get(_readyKey, defaultValue: false) as bool;

  /// A new install, where cloud settings should replace the defaults.
  bool get freshInstall =>
      _settings.get('onboarded', defaultValue: false) != true || _settings.get(_skippedKey, defaultValue: false) == true;

  BackupInfo? get last {
    final at = DateTime.tryParse(_settings.get(_atKey, defaultValue: '') as String);
    return at == null ? null : BackupInfo(at, _settings.get(_countKey, defaultValue: 0) as int);
  }

  /// The user carried on without their cloud data (no connection). Remember
  /// it, so the next sync restores the settings instead of overwriting them.
  Future<void> skipRestore() async {
    if (!ready) await _settings.put(_skippedKey, true);
  }

  /// The journal is open but the saved data hasn't been brought back yet.
  /// Until [sync] has combined the two, nothing may be sent to the cloud: this
  /// phone's nearly empty copy would replace what is saved there.
  static bool get restorePending => _settings.get(_skippedKey, defaultValue: false) == true;

  Future<bool>? _running;

  /// Brings phone and cloud in line. Throws if anything could not be saved.
  /// Returns true if this was a new install, so saved data was brought back and
  /// anything already on screen has to be read again.
  Future<bool> sync() => _running ??= _sync().whenComplete(() => _running = null);

  Future<bool> _sync() async {
    final first = !ready;
    await _adoptOldIds();
    // Once the phone has everything, only the dates are needed to see what to
    // send: reading every document again on each start would waste the data plan.
    // Read beside the days: somebody may be waiting for both on a new phone.
    final every = first || restorePending ? remote.docs() : null;
    every?.ignore(); // its failure is heard where it is waited for
    final count = await _syncDays(full: first, combine: restorePending);
    final cloudDocs = every != null
        ? await every
        : {for (final e in (await remote.docDates()).entries) e.key: (content: const <String, dynamic>{}, updatedAt: e.value)};
    await _syncDocs(cloudDocs, download: first, combine: restorePending);
    await _syncStats();
    final restored = first && freshInstall;
    if (restored) await _restoreSettings(cloudDocs[settingsDocKey]);
    await _settings.put(_readyKey, true);
    await _settings.delete(_skippedKey);
    await pushSettings();
    await _settings.putAll({_atKey: DateTime.now().toIso8601String(), _countKey: count});
    return restored;
  }

  // ---------------------------------------------------------------- days

  Map<String, DailyEntry> get _myDays => {
        for (final k in _days.keys)
          if (k is String && k.endsWith('_$uid')) k: _days.get(k)!,
      };

  /// Days saved before accounts existed ("date_role") or as a guest are only
  /// moved to the account when that day is opened. Do it for all of them.
  Future<void> _adoptOldIds() async {
    for (final k in _days.keys.whereType<String>().toList()) {
      final parts = k.split('_');
      final old = parts.length == 2 || (parts.length == 3 && parts[2] == 'guest');
      if (!old) continue;
      final id = '${parts[0]}_${parts[1]}_$uid';
      if (!_days.containsKey(id)) await _days.put(id, _days.get(k)!.copyWith(id: id));
    }
  }

  Future<int> _syncDays({required bool full, required bool combine}) async {
    // every day is read below anyway: no need to ask for their names first
    final all = full ? await remote.days() : null;
    final ids = all?.keys.toSet() ?? await remote.dayIds();
    final mine = _myDays;
    final changed = UnsyncedDays.all;
    final upload = <String, DailyEntry>{
      for (final e in mine.entries)
        if (!ids.contains(e.key) || changed.contains(e.key)) e.key: e.value,
    };

    if (full || ids.any((id) => !mine.containsKey(id))) {
      final cloud = all ?? await remote.days();
      final write = <String, DailyEntry>{};
      for (final e in cloud.entries) {
        final theirs = DailyEntry.fromJson(e.value)..id = e.key;
        final ours = mine[e.key];
        if (ours == null) {
          // Opened while we were downloading? Then leave it alone.
          if (!_days.containsKey(e.key)) write[e.key] = theirs;
        } else if (full && (combine || !changed.contains(e.key))) {
          var both = mergeDays(ours, theirs);
          final json = jsonEncode(both.toJson());
          if (json == jsonEncode(ours.toJson())) {
            both = ours;
          } else {
            write[e.key] = both;
          }
          if (json != jsonEncode(theirs.toJson())) upload[e.key] = both;
        }
      }
      // all at once: one by one, a year of days takes most of a second
      await _days.putAll(write);
    }

    if (upload.isNotEmpty) {
      await remote.putDays({for (final e in upload.entries) e.key: e.value.toJson()});
      for (final e in upload.entries) {
        // Edited while uploading? Keep it marked, it goes with the next sync.
        if (identical(_days.get(e.key), e.value)) await UnsyncedDays.remove(e.key);
      }
    }
    return {...ids, ...mine.keys}.length;
  }

  // ---------------------------------------------------------------- documents

  /// Never sent or brought back with the rest: what is under the tile goes up
  /// only when its owner asks, by itself (`TileNotifier.keepCopy`).
  static const apart = {tileDocKey};

  Future<void> _syncDocs(Map<String, CloudDoc> every, {required bool download, required bool combine}) async {
    final prefix = '${uid}_', cloud = {for (final e in every.entries) if (!apart.contains(e.key)) e.key: e.value};
    final local = <String, CloudDoc>{};
    for (final k in _docs.keys.whereType<String>().where((k) => k.startsWith(prefix) && !apart.contains(k.substring(prefix.length)))) {
      try {
        final m = jsonDecode(_docs.get(k) as String) as Map<String, dynamic>;
        local[k.substring(prefix.length)] = (
          content: Map<String, dynamic>.from(m['data'] as Map),
          updatedAt: DateTime.parse(m['updatedAt'] as String),
        );
      } catch (e) {
        debugPrint('backup: unreadable document $k: $e');
      }
    }
    for (final e in local.entries.toList()) {
      final theirs = cloud[e.key];
      if (combine && theirs != null) {
        final oursIsNewer = e.value.updatedAt.isAfter(theirs.updatedAt);
        final both = (
          content: oursIsNewer
              ? mergeDocs(e.value.content, theirs.content)
              : mergeDocs(theirs.content, e.value.content),
          updatedAt: DateTime.now(),
        );
        await remote.putDoc(e.key, both);
        await _docs.put('$prefix${e.key}',
            jsonEncode({'data': both.content, 'updatedAt': both.updatedAt.toIso8601String()}));
        local[e.key] = both;
      } else if (theirs == null || e.value.updatedAt.isAfter(theirs.updatedAt)) await remote.putDoc(e.key, e.value);
    }
    if (!download) return;
    for (final e in cloud.entries) {
      if (e.key == settingsDocKey) continue;
      final ours = local[e.key];
      if (ours == null || e.value.updatedAt.isAfter(ours.updatedAt)) {
        await _docs.put('$prefix${e.key}',
            jsonEncode({'data': e.value.content, 'updatedAt': e.value.updatedAt.toIso8601String()}));
      }
    }
  }

  // ---------------------------------------------------------------- points

  Future<void> _syncStats() async {
    final stats = Hive.box<GamificationStats>('gamification_stats').get('user_stats');
    if (stats == null) return;
    if (stats.totalXP > (await remote.totalXp() ?? 0)) await remote.putStats(stats.toJson());
  }

  // ---------------------------------------------------------------- settings

  static const _settingKeys = {
    'khatma', 'mushafPage', 'mushafRibbons', 'hifz', 'userRole', 'locale', 'themeMode', 'habits', 'habitsSeenMoney', 'habitsSeenCare', 'onboarded', //
    'cityId', 'customLat', 'customLng', 'period', 'overviewMode', 'companionName', 'companionAloud', 'companionMet', 'coachLook', 'kidCoachLook', 'myLook', 'roomLook', 'coachDialect', 'smallSteps', 'journalCopy', 'myHabits', 'asrMadhab', 'calculationMethod',
    'restLeaves', // the plant of rest
    'tabLayout', // the top row's order, what is put away, and the pins
    'simpleLook', // the grandparents' home; the grown-ups' number stays on its phone
  };

  /// Where this account stands in al-Baqarah in «بيتي». The phone keeps one
  /// for each account that uses it (`BaytiNotifier.keyFor`); only this
  /// account's own goes up, under one name, so it never reaches another.
  static const baytiName = 'bayti';
  String get _baytiKey => 'baytiCorner_$uid';

  static bool isBackedUp(Object? key) =>
      key is String && (_settingKeys.contains(key) || key.startsWith('remind') || key.startsWith('carry_'));

  Map<String, dynamic> _currentSettings() {
    final keys = _settings.keys.where(isBackedUp).cast<String>().toList()..sort();
    final bayti = _settings.get(_baytiKey);
    return {for (final k in keys) k: _settings.get(k), if (bayti is Map) baytiName: bayti};
  }

  Future<void> _restoreSettings(CloudDoc? doc) async {
    if (doc == null) return;
    final bayti = doc.content[baytiName];
    await _settings.putAll({
      for (final e in doc.content.entries)
        if (isBackedUp(e.key)) e.key: e.value,
      if (bayti is Map) _baytiKey: bayti,
    });
  }

  /// Sends the settings if they changed. Does nothing before the first full
  /// sync, so a new install can't replace the saved settings with defaults.
  Future<void> pushSettings() async {
    if (!ready) return;
    final json = jsonEncode(_currentSettings());
    if (json == _settings.get(_sentKey)) return;
    await remote.putDoc(settingsDocKey, (content: jsonDecode(json) as Map<String, dynamic>, updatedAt: DateTime.now()));
    await _settings.put(_sentKey, json);
  }

  StreamSubscription<BoxEvent>? _changes;
  Timer? _debounce;

  /// Sends settings a few seconds after they change.
  void watchSettings() {
    _changes ??= _settings.watch().where((e) => isBackedUp(e.key) || e.key == _baytiKey).listen((_) {
      _debounce?.cancel();
      _debounce = Timer(const Duration(seconds: 3), () {
        pushSettings().catchError((Object e) => debugPrint('backup: settings not sent: $e'));
      });
    });
  }

  void dispose() {
    _debounce?.cancel();
    _changes?.cancel();
  }
}

/// Combines two versions of a document so that nothing in either is lost.
/// Where both have a different value for the same thing, [newer] wins.
Map<String, dynamic> mergeDocs(Map<String, dynamic> newer, Map<String, dynamic> older) =>
    Map<String, dynamic>.from(_mergeJson(newer, older) as Map);

Object? _mergeJson(Object? newer, Object? older) {
  if (newer == null) return older;
  if (newer is Map && older is Map) {
    return {for (final k in {...older.keys, ...newer.keys}) k: _mergeJson(newer[k], older[k])};
  }
  if (newer is List && older is List) {
    // List items are the same item if they share an id, or are equal.
    Object key(Object? v) => v is Map && v['id'] != null ? 'id:${v['id']}' : jsonEncode(v);
    final items = {for (final v in older) key(v): v};
    for (final v in newer) {
      items[key(v)] = _mergeJson(v, items[key(v)]);
    }
    return items.values.toList();
  }
  return newer;
}

/// Combines two versions of one day without dropping anything recorded:
/// ticks from either side count, the larger number wins, and text from the
/// phone fills what is empty in the cloud.
DailyEntry mergeDays(DailyEntry phone, DailyEntry cloud) {
  Map<String, bool> either(Map<String, bool> a, Map<String, bool> b) =>
      {for (final k in {...b.keys, ...a.keys}) k: (a[k] ?? false) || (b[k] ?? false)};
  int larger(int a, int b) => a > b ? a : b;
  String text(String a, String b) => b.trim().isEmpty ? a : b;
  final prayers = <String, PrayerDetails>{};
  for (final k in {...cloud.prayerStatus.keys, ...phone.prayerStatus.keys}) {
    final a = phone.prayerStatus[k] ?? PrayerDetails(), b = cloud.prayerStatus[k] ?? PrayerDetails();
    prayers[k] = PrayerDetails(
      sunnahBefore: a.sunnahBefore || b.sunnahBefore,
      fard: a.fard || b.fard,
      sunnahAfter: a.sunnahAfter || b.sunnahAfter,
      onTime: a.onTime || b.onTime,
    );
  }
  final sameTask = phone.mainTask.trim() == cloud.mainTask.trim();
  final phoneTask = cloud.mainTask.trim().isEmpty;
  final a = phone.reflection.trim(), b = cloud.reflection.trim();
  return cloud.copyWith(
    quranRead: phone.quranRead || cloud.quranRead,
    quranPages: larger(phone.quranPages, cloud.quranPages),
    prayerStatus: prayers,
    azkar: either(phone.azkar, cloud.azkar),
    knowledgeTask: text(phone.knowledgeTask, cloud.knowledgeTask),
    knowledgeCompleted: phone.knowledgeCompleted || cloud.knowledgeCompleted,
    fitnessDuration: larger(phone.fitnessDuration, cloud.fitnessDuration),
    selfCareProgress: larger(phone.selfCareProgress, cloud.selfCareProgress),
    mainTask: text(phone.mainTask, cloud.mainTask),
    mainTaskCompleted: sameTask
        ? phone.mainTaskCompleted || cloud.mainTaskCompleted
        : (phoneTask ? phone.mainTaskCompleted : cloud.mainTaskCompleted),
    silatRahim: phone.silatRahim || cloud.silatRahim,
    roleSpecificTasks: {
      ...either(phone.roleSpecificTasks, cloud.roleSpecificTasks),
      if (!sameTask && !phoneTask && phone.mainTask.trim().isNotEmpty) phone.mainTask: phone.mainTaskCompleted,
    },
    waterIntake: larger(phone.waterIntake, cloud.waterIntake),
    childMood: cloud.childMood == 'happy' ? phone.childMood : cloud.childMood,
    quranSurah: text(phone.quranSurah, cloud.quranSurah),
    quranJuz: larger(phone.quranJuz, cloud.quranJuz),
    familyTiesName: text(phone.familyTiesName, cloud.familyTiesName),
    fitnessActivity: text(phone.fitnessActivity, cloud.fitnessActivity),
    salawatCount: larger(phone.salawatCount, cloud.salawatCount),
    reflection: b.contains(a) ? cloud.reflection : (a.contains(b) ? phone.reflection : '$b\n$a'),
  );
}
