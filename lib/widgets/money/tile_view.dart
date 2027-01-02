import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/tile.dart';
import '../../providers/app_providers.dart' show currentUserIdProvider;

/// Which leaf of «تحت البلاطة» is open: the two tins to choose from, one tin,
/// everything of one kind, what is being written, the prices, the copy, or
/// what is written on the lid.
enum TileLeaf { which, tin, kind, put, prices, copy, lid }

/// What is open now, for the page and for the floor above it. Nothing of it is
/// kept: leaving the page shuts it all.
@immutable
class TileView {
  final bool open; // the phone's lock said yes
  final bool noLock; // the phone has none
  final Whose whose;
  final TileLeaf leaf, from; // and the leaf to go back to
  final TinKind kind;
  final String? item; // the one being changed
  final bool peek; // a finger rests on it, and the amounts show
  final int puts; // how many were put in, so the last is seen falling
  const TileView({this.open = false, this.noLock = false, this.whose = Whose.mine, this.leaf = TileLeaf.which, this.from = TileLeaf.tin, this.kind = TinKind.cash, this.item, this.peek = false, this.puts = 0});

  TileView to(TileLeaf leaf, {Whose? whose, TinKind? kind, String? item, TileLeaf? from}) =>
      TileView(open: open, noLock: noLock, whose: whose ?? this.whose, leaf: leaf, from: from ?? TileLeaf.tin, kind: kind ?? this.kind, item: item, puts: puts);
  TileView opened({required bool noLock}) => TileView(open: true, noLock: noLock, whose: whose, leaf: leaf, from: from, kind: kind, item: item, puts: puts);

  /// Locked again; what was being written waits behind the lock.
  TileView get shut => TileView(whose: whose, leaf: leaf, from: from, kind: kind, item: item);
  TileView peeks(bool on) => TileView(open: open, noLock: noLock, whose: whose, leaf: leaf, from: from, kind: kind, item: item, peek: on && open, puts: puts);
  TileView put(TinKind kind) => TileView(open: open, noLock: noLock, whose: whose, leaf: TileLeaf.tin, kind: kind, puts: puts + 1);
}

final tileViewProvider = StateProvider<TileView>((ref) {
  ref.watch(currentUserIdProvider);
  return const TileView();
});

/// One step back inside the page; false when it's on its first leaf.
bool tileBack(WidgetRef ref) {
  final v = ref.read(tileViewProvider);
  if (!v.open || v.leaf == TileLeaf.tin || v.leaf == TileLeaf.which) return false;
  HapticFeedback.selectionClick();
  ref.read(tileViewProvider.notifier).state = v.to(v.leaf == TileLeaf.put ? v.from : TileLeaf.tin);
  return true;
}
