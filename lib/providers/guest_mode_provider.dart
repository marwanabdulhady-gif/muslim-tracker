import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Whether this phone is being used without an account.
///
/// The app has always worked perfectly well signed out — every provider falls
/// back to `'guest'` when `currentUser` is null, `BackupCard` is already hidden
/// when there is no user, the settings screen already shows «زائر» where an
/// email would go, and the offline coach never needed an account at all.
///
/// None of that was reachable. `AuthWrapper` showed the sign-in screen to
/// anybody without a session, so the very first thing a person saw on opening
/// a private, offline-first habit tracker was **two text fields asking for an
/// email address and a password** — before they had seen a single thing the
/// app does, and before the three-step introduction that explains what it is.
///
/// For an app whose brief is that somebody with almost no experience of
/// technology should be able to use it, that is the whole product failing on
/// its first screen. So: the account is now optional, and it is optional from
/// the first second. Everything stays on the phone; an account is offered
/// later, in settings, as a way to keep a copy — which is what it always was.
const _kGuestMode = 'guestMode';

final guestModeProvider = StateNotifierProvider<GuestModeNotifier, bool>((ref) => GuestModeNotifier());

class GuestModeNotifier extends StateNotifier<bool> {
  GuestModeNotifier() : super(_read());

  static bool _read() {
    try {
      return Hive.box('settings').get(_kGuestMode, defaultValue: false) as bool;
    } catch (_) {
      // The box can be shut during teardown and absent in a bare unit test;
      // neither is a reason to refuse to start.
      return false;
    }
  }

  /// Carry on without an account. Nothing is sent anywhere.
  void continueAsGuest() {
    state = true;
    _write(true);
  }

  /// A real account was signed into — the guest flag is spent.
  void clear() {
    if (!state) return;
    state = false;
    _write(false);
  }

  void _write(bool v) {
    try {
      Hive.box('settings').put(_kGuestMode, v);
    } catch (_) {
      // Keeping the choice for next time is a convenience, not a requirement.
    }
  }
}

/// True when this run of the app has no account behind it, either because the
/// person chose to carry on without one or because there is no session and
/// they have not been asked yet.
bool isGuestRun({required bool hasSession, required bool guestChosen}) => !hasSession && guestChosen;
