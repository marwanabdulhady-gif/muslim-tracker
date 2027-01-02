import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/kid_room.dart';
import '../data/docs/relatives.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import 'prayer_schedule.dart' show timeProvider;

/// The four shapes a child's home takes as they grow. They go with the school
/// years, as نبع's do: kindergarten, grades 1 to 3, 4 to 6, and 7 on.
enum KidAge {
  little, // hears and sees: nothing to read
  small, // one short line and one big thing to press
  big, // their day as a list of their own
  teen; // a quiet place up on the roof

  static KidAge of(int years) => years <= 5 ? little : (years <= 8 ? small : (years <= 11 ? big : teen));
}

/// How old a child born in [born] is taken to be on [now]. It turns with the
/// school year, in September, so the home changes once a year, and with it.
int yearsOn(int born, DateTime now) => now.year - born - (now.month < 9 ? 1 : 0);

/// The years a parent may pick from: three years old to seventeen.
const youngest = 3, oldest = 17;
int bornFor(int years, DateTime now) => now.year - years - (now.month < 9 ? 1 : 0);

/// Null: a grown-up is using the app, or nobody has said the child's year yet,
/// and then the child's home is just as it always was.
final kidAgeProvider = Provider<KidAge?>((ref) {
  if (ref.watch(userRoleProvider) != UserRole.child) return null;
  final born = ref.watch(kidRoomProvider.select((r) => r.born));
  return born == null ? null : KidAge.of(yearsOn(born, ref.watch(timeProvider)));
});

/// What belongs to grown-ups and is closed in a child's hands whatever their
/// age: money, the square and its doors, what is between husband and wife.
bool grownOnly(UserRole role) => role == UserRole.child;

/// The grown-ups' own number, on this phone only. Without one, a small sum
/// stands at their door.
class GrownCode {
  static const _key = 'grownCode';
  static Box get _box => Hive.box('settings');
  static bool get on => _box.get(_key) is String;
  static bool opens(String typed) => _box.get(_key) == typed;
  static void set(String? code) => code == null ? _box.delete(_key) : _box.put(_key, code);
}

/// A sum for the door: easy for a grown-up, and another one each time.
(int, int) grownSum(int seed) => (6 + seed % 4, 7 + (seed ~/ 4) % 3);

/// The simple home, for a grandmother or a grandfather: faces, one thing to
/// press, and large words.
class SimpleLookNotifier extends StateNotifier<bool> {
  SimpleLookNotifier() : super(Hive.box('settings').get('simpleLook', defaultValue: false) == true);

  void set(bool on) {
    state = on;
    Hive.box('settings').put('simpleLook', on);
  }
}

final simpleLookProvider = StateNotifierProvider<SimpleLookNotifier, bool>((ref) => SimpleLookNotifier());

/// What the child is called: their own name in «أهلي» when the parent said who
/// they are, and the name on the notebook otherwise.
final kidNameProvider = Provider<String>((ref) {
  final who = ref.watch(kidRoomProvider.select((r) => r.born == null ? '' : r.who));
  final name = ref.watch(relativesProvider.select((d) => d.byId(who)?.name.trim())) ?? '';
  return name.isEmpty ? ref.watch(companionPrefsProvider.select((c) => c.name)) : name;
});
