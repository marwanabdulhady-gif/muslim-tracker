import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../logic/coach_persona.dart';
import '../logic/dialect_profile.dart';
import '../models/user_role.dart';
import 'app_providers.dart';
import 'preferences_provider.dart';

/// Her choice of who the coach is to her and how they look.
///
/// Stored in the `settings` box under three plain keys. All local, none of it
/// in the cloud backup's allow-list — who she wants to be spoken to like is
/// nobody's business but hers.
///
/// Every field has a working default, so somebody who taps straight through
/// onboarding gets the app exactly as it was before this existed. The
/// onboarding research is clear that a personalisation question must be
/// skippable without breaking anything, and this is how that is honoured here:
/// the default is preselected, not empty.

const _kPerson = 'coachPerson';
const _kLook = 'coachLook';
const _kKunya = 'coachKunya';
const _kPersonaAsked = 'coachPersonaAsked';

class CoachPersona {
  final CoachPerson person;
  final String? lookId;
  final String? kunya;

  /// Whether she has ever been shown the choice. Used only so the dashboard can
  /// offer it once, gently, to someone who skipped it — never as a nag.
  final bool asked;

  const CoachPersona({
    required this.person,
    required this.lookId,
    required this.kunya,
    required this.asked,
  });

  CoachPersona copyWith({CoachPerson? person, String? lookId, String? kunya, bool? asked, bool clearKunya = false}) =>
      CoachPersona(
        person: person ?? this.person,
        lookId: lookId ?? this.lookId,
        kunya: clearKunya ? null : (kunya ?? this.kunya),
        asked: asked ?? this.asked,
      );
}

final coachPersonaProvider =
    StateNotifierProvider<CoachPersonaNotifier, CoachPersona>((ref) => CoachPersonaNotifier());

class CoachPersonaNotifier extends StateNotifier<CoachPersona> {
  CoachPersonaNotifier()
      : super(const CoachPersona(person: CoachPerson.olderSibling, lookId: null, kunya: null, asked: false)) {
    try {
      final box = Hive.box('settings');
      state = CoachPersona(
        person: CoachPersonX.fromId(box.get(_kPerson) as String?),
        lookId: box.get(_kLook) as String?,
        kunya: box.get(_kKunya) as String?,
        asked: box.get(_kPersonaAsked, defaultValue: false) as bool,
      );
    } catch (_) {
      // Settings box not open yet — the defaults are correct for this session.
    }
  }

  void _save() {
    try {
      final box = Hive.box('settings');
      box.put(_kPerson, state.person.id);
      if (state.lookId != null) box.put(_kLook, state.lookId);
      if (state.kunya != null) {
        box.put(_kKunya, state.kunya);
      } else {
        box.delete(_kKunya);
      }
      box.put(_kPersonaAsked, state.asked);
    } catch (_) {
      // Not persisted, but state is still right for this session.
    }
  }

  void setPerson(CoachPerson p) {
    state = state.copyWith(person: p, asked: true);
    _save();
  }

  void setLook(String id) {
    state = state.copyWith(lookId: id, asked: true);
    _save();
  }

  void setKunya(String? kunya) {
    final k = kunya?.trim();
    state = (k == null || k.isEmpty) ? state.copyWith(clearKunya: true, asked: true) : state.copyWith(kunya: k, asked: true);
    _save();
  }

  void markAsked() {
    if (state.asked) return;
    state = state.copyWith(asked: true);
    _save();
  }
}

/// The dialect the app has already worked out from her city or GPS. Read in one
/// place so the persona choices and the greetings can never disagree.
final dialectProvider = Provider<Dialect>((ref) {
  return DialectProfile.fromCity(ref.watch(cityProvider)).dialect;
});

/// Whether the coach speaking to her is a woman. Derived from the relationship
/// she picked and her own role — never asked twice.
final coachIsFemaleProvider = Provider<bool>((ref) {
  final role = ref.watch(userRoleProvider);
  return ref.watch(coachPersonaProvider).person.isFemaleFor(role);
});

/// The look actually shown: her saved choice if it still exists and still fits
/// her region and the coach's gender, otherwise the local default. A saved look
/// from another region is dropped rather than shown, because the dialect can
/// change when she changes city.
final coachLookProvider = Provider<CoachLook>((ref) {
  final female = ref.watch(coachIsFemaleProvider);
  final dialect = ref.watch(dialectProvider);
  final saved = lookById(ref.watch(coachPersonaProvider).lookId);
  final allowed = coachLooksFor(female: female, dialect: dialect);
  if (saved != null && allowed.any((l) => l.id == saved.id)) return saved;
  return defaultLookFor(female: female, dialect: dialect);
});

/// The line the coach would open with, in her dialect and in the chosen
/// register. This is what the onboarding preview shows live as she taps.
final coachPreviewProvider = Provider<String>((ref) {
  final role = ref.watch(userRoleProvider);
  final persona = ref.watch(coachPersonaProvider);
  final dialect = ref.watch(dialectProvider);
  return previewLine(
    person: persona.person,
    user: role,
    userIsFemale: role == UserRole.adultFemale,
    dialect: dialect,
    kunya: persona.kunya,
  );
});
