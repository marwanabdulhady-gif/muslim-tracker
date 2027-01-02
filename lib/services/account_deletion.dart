import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/journal.dart' show journalBox;
import '../data/docs/synced_doc.dart' show userDocsBox;
import '../models/daily_entry.dart';
import '../models/gamification_stats.dart';
import 'cloud_backup.dart';

/// Removes everything a deleted account left on this phone.
///
/// Days and documents of other accounts that used this phone stay. Language and
/// colors stay too: they say nothing about the person.
Future<void> wipePhoneData(String uid) async {
  final days = Hive.box<DailyEntry>('daily_entries');
  await days.deleteAll([
    for (final k in days.keys.whereType<String>())
      // "date_role_uid", plus older ids without an account, which would
      // otherwise be handed to the next account that signs in.
      if (k.endsWith('_$uid') || k.endsWith('_guest') || k.split('_').length == 2) k,
  ]);

  final docs = Hive.box(userDocsBox);
  await docs.deleteAll([
    for (final k in docs.keys.whereType<String>())
      if (k.startsWith('${uid}_') || k.startsWith('guest_')) k,
  ]);
  final journal = Hive.box(journalBox);
  await journal.deleteAll([
    for (final k in journal.keys.whereType<String>())
      if (k.startsWith('${uid}_') || k.startsWith('guest_')) k,
  ]);

  await Hive.box<GamificationStats>('gamification_stats').clear();

  final settings = Hive.box('settings');
  final othersUnsynced = UnsyncedDays.all.where(days.containsKey).toList();
  await settings.deleteAll([
    for (final k in settings.keys)
      if (!_keeps(k, uid)) k,
  ]);
  if (othersUnsynced.isNotEmpty) await settings.put('unsyncedDays', othersUnsynced);
}

bool _keeps(Object? key, String uid) =>
    key == 'locale' || key == 'themeMode' || (key is String && (key.startsWith('backup') || key.startsWith('usCorner') || key.startsWith('careCorner') || key.startsWith('heldBack') || key.startsWith('makeUp') || key.startsWith('swap') || key.startsWith('nightDone') || key.startsWith('baytiCorner') || key.startsWith('athar') || key.startsWith('tile_') && key != 'tile_guest') && key.contains('_') && !key.endsWith('_$uid'));
