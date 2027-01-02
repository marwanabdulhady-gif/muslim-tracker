import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider;
import 'ink.dart';

/// A drawing of the user's own, and whether it hangs in the room.
class Drawing {
  final String id;
  final List<InkStroke> strokes;
  final bool hung;

  /// A photo of one drawn on paper, by its name in the PhotoStore, instead of
  /// strokes.
  final String? photo;
  const Drawing({required this.id, required this.strokes, this.hung = false, this.photo});

  /// The sheet's height for a width of one.
  static const shape = 0.8;

  Drawing copyWith({List<InkStroke>? strokes, bool? hung}) => Drawing(id: id, strokes: strokes ?? this.strokes, hung: hung ?? this.hung, photo: photo);

  Map<String, dynamic> toJson() => {'id': id, 'ink': Strokes.write(strokes), if (hung) 'hung': true, if (photo != null) 'photo': photo};

  static Drawing? read(Object? j) => j is Map && j['id'] is String && j['ink'] is String ? Drawing(id: j['id'] as String, strokes: Strokes.read(j['ink'] as String), hung: j['hung'] == true, photo: j['photo'] as String?) : null;
}

/// How many drawings the wall takes.
const wallHolds = 4;

/// The user's drawings, the newest first. They stay on this phone, apart for
/// each account, and only the user takes one down.
class DoodlesNotifier extends StateNotifier<List<Drawing>> {
  static const key = 'localDoodles';
  final String user;
  DoodlesNotifier(this.user) : super(const []) {
    final raw = Hive.isBoxOpen('settings') ? Hive.box('settings').get('${key}_$user') : null;
    if (raw is! String) return;
    try {
      state = [
        for (final j in jsonDecode(raw) as List)
          if (Drawing.read(j) case final d?) d
      ];
    } catch (_) {
      state = const [];
    }
  }

  bool get full => state.where((d) => d.hung).length >= wallHolds;

  void _save(List<Drawing> to) {
    state = to;
    Hive.box('settings').put('${key}_$user', jsonEncode([for (final d in to) d.toJson()]));
  }

  /// Keeps [d], in its place if it was there. With no room left on the wall it's
  /// kept without being hung; the answer says whether it hangs.
  bool keep(Drawing d) {
    final others = state.where((x) => x.id != d.id), room = others.where((x) => x.hung).length < wallHolds;
    final kept = d.copyWith(hung: d.hung && room);
    _save(state.any((x) => x.id == d.id) ? [for (final x in state) x.id == d.id ? kept : x] : [kept, ...state]);
    return kept.hung;
  }

  /// What comes back undoes it.
  void Function() remove(String id) {
    final before = state;
    _save([for (final d in state) if (d.id != id) d]);
    return () => mounted ? _save(before) : null;
  }
}

final doodlesProvider = StateNotifierProvider<DoodlesNotifier, List<Drawing>>((ref) => DoodlesNotifier(ref.watch(authUserIdProvider).value ?? 'guest'));
