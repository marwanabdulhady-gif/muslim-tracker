import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../providers/door_provider.dart';
import '../services/door_links.dart';
import '../widgets/backup_gate.dart';
import 'door_sign_in.dart';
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
  bool _recovering = false;
  Session? _session;

  @override
  void initState() {
    super.initState();
    final auth = ref.read(authServiceProvider);
    // Before the first word, whoever is signed in on this phone still is.
    _session = auth.currentSession;
    // Every event counts here; a StreamBuilder only shows the latest one.
    _sub = auth.authStateChanges.listen(_onEvent, onError: _onError);
    // heard here, so an invite waits through signing in too
    WidgetsBinding.instance.addPostFrameCallback((_) => DoorLinks.listen(
          onInvite: (code) => mounted ? ref.read(waitingInviteProvider.notifier).keep(code) : null,
          onKnock: (kind, knock) => mounted ? ref.read(knockOpensProvider.notifier).state = (kind, knock) : null,
        ));
  }

  @override
  void dispose() {
    _sub.cancel();
    DoorLinks.stop();
    super.dispose();
  }

  void _onEvent(AuthState state) {
    // The page that asked for the link is still open on top of this one.
    if (state.event == AuthChangeEvent.passwordRecovery) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
    setState(() {
      _session = state.session;
      _recovering = recoveringAfter(_recovering, state.event);
    });
  }

  void _onError(Object error) {
    // When the sign-in couldn't be renewed for want of a connection, they are
    // still signed in. Signed out is a word of its own.
    setState(() => _session = ref.read(authServiceProvider).currentSession);
    if (_session == null && isBadResetLink(error)) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(AppLocalizations.of(context).get('resetLinkBad'))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    if (session == null) {
      return ref.watch(waitingInviteProvider) == null ? const LoginScreen() : const DoorSignIn();
    }
    if (_recovering) return const NewPasswordScreen();
    return BackupGate(key: ValueKey(session.user.id), uid: session.user.id, child: const HomeShell());
  }
}
