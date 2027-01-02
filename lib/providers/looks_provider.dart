import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/kid_room.dart';
import '../data/docs/relatives.dart';
import '../logic/coach_look.dart';
import '../logic/family_look.dart';
import '../logic/kid_age.dart';
import '../logic/prayer_schedule.dart' show timeProvider;
import '../widgets/kid/kid_room_art.dart' show kidOwn;

/// How the grown-up who uses the app dressed themselves. Null until they do,
/// and then they're drawn as a father or a mother is.
class MyLookNotifier extends StateNotifier<CoachLook?> {
  MyLookNotifier() : super(switch (Hive.box('settings').get('myLook')) { final String saved => CoachLook.decode(saved), _ => null });

  void set(CoachLook look) {
    state = look;
    Hive.box('settings').put('myLook', look.encode());
  }
}

final myLookProvider = StateNotifierProvider<MyLookNotifier, CoachLook?>((ref) => MyLookNotifier());

CoachLook grownLook(CoachLook? mine, {required bool her}) => mine ?? lookOf(Relative(id: '', name: '', relation: her ? 'mother' : 'father'));

/// The child as they dressed themselves, at their age.
final kidWearsProvider = Provider<CoachLook>((ref) {
  final room = ref.watch(kidRoomProvider);
  return kidOwn(room, teen: room.born != null && KidAge.of(yearsOn(room.born!, ref.watch(timeProvider))) == KidAge.teen);
});

/// Who wears what on the family's pages: the one who uses the app and the
/// child as they dressed themselves, and everyone else as in «أهلي».
typedef Worn = ({CoachLook? mine, CoachLook kid, String kidIs});

final wornProvider = Provider<Worn>((ref) {
  final room = ref.watch(kidRoomProvider);
  // until the child changes something, they're as their parent dressed them
  return (mine: ref.watch(myLookProvider), kid: ref.watch(kidWearsProvider), kidIs: room.look.isEmpty || room.born == null ? '' : room.who);
});

extension Wears on Worn {
  CoachLook of(Relative r) => kidIs.isNotEmpty && r.id == kidIs ? kid : lookOf(r);
}
