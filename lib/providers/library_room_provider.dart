import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/house.dart';
import '../data/docs/library.dart';
import '../widgets/illustrations/room.dart' show LibPlaces, LibThing;

/// The thing that was touched in the library: its card comes up in the notebook.
final libraryPickProvider = StateProvider<String?>((ref) => null);

/// The room of the house that's in sight whole, by its name; empty over a page.
final hallOpenProvider = StateProvider<String>((ref) => '');

/// Everything in the library, where it stands. The room never grows smaller
/// again, whatever is taken off the shelves: see [HouseNotifier.grow].
final libraryPlacesProvider = Provider<LibPlaces>((ref) {
  final things = [for (final b in ref.watch(libraryProvider)) LibThing.of(b)];
  final now = LibPlaces.grownFor(things.length), before = ref.watch(houseProvider.select((h) => h.grown));
  return LibPlaces.of(things, now > before ? now : before);
});
