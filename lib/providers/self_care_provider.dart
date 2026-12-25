import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/self_care.dart';

const _kContext = 'careContext';
const _kRhythm = 'careRhythm';

CareContext loadCareContext() {
  try {
    final raw = Hive.box('settings').get(_kContext);
    if (raw is Map) return CareContext.fromJson(Map<String, dynamic>.from(raw));
  } catch (_) {}
  return const CareContext();
}

TreatmentRhythm loadCareRhythm() {
  try {
    final raw = Hive.box('settings').get(_kRhythm);
    if (raw is Map) return TreatmentRhythm.fromJson(Map<String, dynamic>.from(raw));
  } catch (_) {}
  return TreatmentRhythm.empty;
}

/// Who she is balancing (married / kids / work) — private, local.
final careContextProvider = StateNotifierProvider<CareContextNotifier, CareContext>((ref) {
  return CareContextNotifier();
});

class CareContextNotifier extends StateNotifier<CareContext> {
  CareContextNotifier() : super(loadCareContext());

  Future<void> set(CareContext next) async {
    state = next;
    await Hive.box('settings').put(_kContext, next.toJson());
  }

  Future<void> toggle({bool? married, bool? engaged, bool? hasKids, bool? hasWork}) => set(state.copyWith(
        married: married ?? state.married,
        engaged: engaged ?? state.engaged,
        hasKids: hasKids ?? state.hasKids,
        hasWork: hasWork ?? state.hasWork,
      ));
}

/// Last-done dates for manicure / pedicure / hair mask / face mask.
final careRhythmProvider = StateNotifierProvider<CareRhythmNotifier, TreatmentRhythm>((ref) {
  return CareRhythmNotifier();
});

class CareRhythmNotifier extends StateNotifier<TreatmentRhythm> {
  CareRhythmNotifier() : super(loadCareRhythm());

  Future<void> markDone(TreatmentKind kind, {DateTime? when}) async {
    state = state.markDone(kind, when ?? DateTime.now());
    await Hive.box('settings').put(_kRhythm, state.toJson());
  }

  /// Undo a tap (grandmother test: destructive-looking actions are reversible).
  Future<void> clearLast(TreatmentKind kind) async {
    final next = Map<TreatmentKind, DateTime>.from(state.lastDone)..remove(kind);
    state = TreatmentRhythm(lastDone: next);
    await Hive.box('settings').put(_kRhythm, state.toJson());
  }
}
