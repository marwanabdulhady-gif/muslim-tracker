import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';
import 'home_shell.dart';
import '../widgets/backup_gate.dart';
import '../providers/app_providers.dart';
import '../providers/door_provider.dart';
import '../services/door_links.dart';
import 'door_sign_in.dart';


class AuthWrapper extends ConsumerStatefulWidget {
  const AuthWrapper({super.key});

  @override
  ConsumerState<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends ConsumerState<AuthWrapper> {
  @override
  void initState() {
    super.initState();
    // heard here, so an invite waits through signing in too
    WidgetsBinding.instance.addPostFrameCallback((_) => DoorLinks.listen(
          onInvite: (code) => mounted ? ref.read(waitingInviteProvider.notifier).keep(code) : null,
          onKnock: (kind, knock) => mounted ? ref.read(knockOpensProvider.notifier).state = (kind, knock) : null,
        ));
  }

  @override
  void dispose() {
    DoorLinks.stop();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authServiceProvider);
    return StreamBuilder<AuthState>(
      stream: auth.authStateChanges,
      builder: (context, snapshot) {
        // Before the first word, and when the sign-in couldn't be renewed for
        // want of a connection, whoever is signed in on this phone still is.
        // Signed out is a word of its own.
        final session = snapshot.hasData ? snapshot.data!.session : auth.currentSession;
        if (session != null) {
          return BackupGate(key: ValueKey(session.user.id), uid: session.user.id, child: const HomeShell());
        } else {
          return ref.watch(waitingInviteProvider) == null ? const LoginScreen() : const DoorSignIn();
        }
      },
    );
  }
}
