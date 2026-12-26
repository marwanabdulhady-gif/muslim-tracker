import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/recovery_engine.dart';

/// Local-only storage key. `CloudBackup.isBackedUp` has an explicit allowlist,
/// and this key is deliberately absent from it: a recovery is not synced merely
/// because the rest of the journal is.
const recoveryStorageKey = 'recoveryLog';

final recoveryLogProvider = StateNotifierProvider<RecoveryLogNotifier, RecoveryLog>((ref) {
  return RecoveryLogNotifier();
});

class RecoveryLogNotifier extends StateNotifier<RecoveryLog> {
  RecoveryLogNotifier() : super(_read());

  static RecoveryLog _read() {
    try {
      return RecoveryLog.fromMap(Hive.box('settings').get(recoveryStorageKey));
    } catch (_) {
      // A missing or corrupt local box must not turn into a cloud request or a
      // recovery prompt. The in-memory log simply starts empty.
      return const RecoveryLog();
    }
  }

  void add(RecoveryEvent event) {
    final next = state.add(event);
    if (identical(next, state)) return;
    state = next;
    _save();
  }

  void remove(String id) {
    state = state.remove(id);
    _save();
  }

  void clear() {
    state = state.clear();
    _save();
  }

  void _save() {
    try {
      Hive.box('settings').put(recoveryStorageKey, state.toMap());
    } catch (_) {
      // The state is still useful for this session. Never fall back to a remote
      // store when local storage is unavailable.
    }
  }
}

/// The draft is intentionally ephemeral. Closing the sheet starts a fresh,
/// non-judgmental flow next time; only the explicit completed event is kept.
final recoveryDraftProvider = StateNotifierProvider<RecoveryDraftNotifier, RecoveryDraft>((ref) {
  return RecoveryDraftNotifier();
});

class RecoveryDraftNotifier extends StateNotifier<RecoveryDraft> {
  RecoveryDraftNotifier() : super(const RecoveryDraft());

  void reset() => state = const RecoveryDraft();
  void openCause() => state = state.openCause();
  void chooseCause(RecoveryCause cause) => state = state.chooseCause(cause);
  void toggleObstacle(String tag) => state = state.toggleObstacle(tag);
  void toggleHalt(HaltState value) => state = state.toggleHalt(value);
  void clearInterpretation() => state = state.clearInterpretation();
  void showAction() => state = state.showAction();
  void back() => state = state.back();
  void complete() => state = state.complete();
}
