import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Saved verses from «الإجابة القرآنية» — local only, ids only, so the
/// verse text itself always comes from the curated in-app library.
const quranAnswerSavedKey = 'quranAnswerSavedVerses';

List<String> readSavedVerses() {
  try {
    final raw = Hive.box('settings').get(quranAnswerSavedKey);
    if (raw is List) return raw.whereType<String>().toList();
  } catch (_) {}
  return const [];
}

final savedVersesProvider =
    StateNotifierProvider<SavedVersesNotifier, List<String>>(
        (ref) => SavedVersesNotifier());

class SavedVersesNotifier extends StateNotifier<List<String>> {
  SavedVersesNotifier() : super(readSavedVerses());

  bool isSaved(String id) => state.contains(id);

  /// Remove one saved verse (آياتي المحفوظة delete action).
  void remove(String id) {
    if (!state.contains(id)) return;
    state = state.where((e) => e != id).toList();
    try {
      Hive.box('settings').put(quranAnswerSavedKey, state);
    } catch (_) {}
  }

  /// Returns true when the verse ends up saved, false when unsaved.
  bool toggle(String id) {
    final next = state.contains(id)
        ? state.where((e) => e != id).toList()
        : [...state, id];
    state = next;
    try {
      Hive.box('settings').put(quranAnswerSavedKey, next);
    } catch (_) {}
    return next.contains(id);
  }
}
