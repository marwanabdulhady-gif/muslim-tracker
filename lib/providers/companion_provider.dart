import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show dayKey;
import '../logic/companion.dart';
import '../logic/prayer_schedule.dart';
import '../models/user_role.dart';
import 'app_providers.dart';
import 'preferences_provider.dart';

/// How the coach keeps the user company.
class CompanionPrefs {
  final String name; // what to call the user; empty = no name
  final bool aloud; // says its words, not only writes them
  const CompanionPrefs({this.name = '', this.aloud = false});

  CompanionPrefs copyWith({String? name, bool? aloud}) => CompanionPrefs(name: name ?? this.name, aloud: aloud ?? this.aloud);
}

class CompanionPrefsNotifier extends StateNotifier<CompanionPrefs> {
  CompanionPrefsNotifier()
      : super(CompanionPrefs(
          name: Hive.box('settings').get('companionName', defaultValue: '') as String,
          aloud: Hive.box('settings').get('companionAloud', defaultValue: false) as bool,
        ));

  void set(CompanionPrefs prefs) {
    state = prefs;
    Hive.box('settings').putAll({'companionName': prefs.name.trim(), 'companionAloud': prefs.aloud});
  }
}

final companionPrefsProvider = StateNotifierProvider<CompanionPrefsNotifier, CompanionPrefs>((ref) => CompanionPrefsNotifier());

/// Today's visits that were answered or waved away. Kept on this phone.
class VisitsNotifier extends StateNotifier<Set<String>> {
  static const _key = 'companionVisits';

  VisitsNotifier() : super(((Hive.box('settings').get(_key) as List?) ?? const []).cast<String>().toSet());

  static String _id(Visit v, DateTime now) => '${dayKey(now)} ${v.name}';

  bool met(Visit v, DateTime now) => state.contains(_id(v, now));

  void close(Visit v, DateTime now) {
    final today = dayKey(now);
    state = {...state.where((s) => s.startsWith(today)), _id(v, now)};
    Hive.box('settings').put(_key, state.toList());
  }
}

final visitsProvider = StateNotifierProvider<VisitsNotifier, Set<String>>((ref) => VisitsNotifier());

/// The visit waiting for the user now, if any. Adults only.
final visitProvider = Provider<Visit?>((ref) {
  if (ref.watch(userRoleProvider) == UserRole.child) return null;
  final now = ref.watch(nowProvider).value ?? DateTime.now();
  ref.watch(visitsProvider);
  final visit = visitAt(PrayerSchedule.of(ref.watch(cityProvider), now), now);
  return visit == null || ref.read(visitsProvider.notifier).met(visit, now) ? null : visit;
});
