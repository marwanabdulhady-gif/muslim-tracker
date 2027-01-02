import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../widgets/backup_gate.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/coach_scenes.dart';
import 'home_shell.dart';
import 'login_screen.dart';
import 'new_password_screen.dart';

/// Whether the user still has to choose a new password after [event].
/// Opening the reset link signs them in, so the journal must wait for it.
bool recoveringAfter(bool recovering, AuthChangeEvent event) => switch (event) {
      AuthChangeEvent.passwordRecovery => true,
      AuthChangeEvent.userUpdated || AuthChangeEvent.signedOut || AuthChangeEvent.signedIn => false,
      _ => recovering,
    };

/// Whether [error] means the reset link expired, was already used, or was asked
/// for on another phone, rather than, say, an old session that ended.
bool isBadResetLink(Object error) =>
    error is AuthException &&
    (error.statusCode == 'otp_expired' ||
        error.message.startsWith('Code verifier could not be found') ||
        const {'bad_code_verifier', 'flow_state_not_found', 'flow_state_expired'}.contains(error.code));

class AuthWrapper extends ConsumerStatefulWidget {
  const AuthWrapper({super.key});

  @override
  ConsumerState<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends ConsumerState<AuthWrapper> {
  late final StreamSubscription<AuthState> _sub;
  bool _loading = true;
  bool _recovering = false;
  Session? _session;

  @override
  void initState() {
    super.initState();
    // Every event counts here; a StreamBuilder only shows the latest one.
    _sub = ref.read(authServiceProvider).authStateChanges.listen(_onEvent, onError: _onError);
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  void _onEvent(AuthState state) {
    // The page that asked for the link is still open on top of this one.
    if (state.event == AuthChangeEvent.passwordRecovery) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    setState(() {
      _loading = false;
      _session = state.session;
      _recovering = recoveringAfter(_recovering, state.event);
    });
  }

  void _onError(Object error) {
    setState(() => _loading = false);
    if (_session == null && isBadResetLink(error)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).get('resetLinkBad'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        body: Center(child: const CoachPicture(CoachScene.desk).animate().fadeIn(delay: 300.ms)),
      );
    }
    final session = _session;
    if (session == null) return const LoginScreen();
    if (_recovering) return const NewPasswordScreen();
    return BackupGate(key: ValueKey(session.user.id), uid: session.user.id, child: const HomeShell());
  }
}
