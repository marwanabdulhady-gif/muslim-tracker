import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'synced_doc.dart';

/// A teenager's own notebook: a page for each day, apart from the grown-ups'
/// journal in the same account.
class KidDiaryNotifier extends SyncedDocNotifier<Map<String, String>> {
  KidDiaryNotifier() : super('kidDiary', const {});

  @override
  Map<String, String> decode(Map<String, dynamic> json) => {for (final e in (json['pages'] as Map? ?? const {}).entries) '${e.key}': '${e.value}'};

  @override
  Map<String, dynamic> encode(Map<String, String> value) => {'pages': value};

  void write(String day, String text) {
    if ((state[day] ?? '') == text) return;
    save({...state, day: text}..removeWhere((_, t) => t.trim().isEmpty));
  }
}

final kidDiaryProvider = StateNotifierProvider<KidDiaryNotifier, Map<String, String>>((ref) {
  ref.watch(authUserIdProvider);
  return KidDiaryNotifier();
});
