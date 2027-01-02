import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';
import 'home_shell.dart';
import '../widgets/backup_gate.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/coach_scenes.dart';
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
    return StreamBuilder<AuthState>(
      stream: ref.watch(authServiceProvider).authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(child: const CoachPicture(CoachScene.desk).animate().fadeIn(delay: 300.ms)),
          );
        }

        final session = snapshot.data?.session;
        if (session != null) {
          return BackupGate(key: ValueKey(session.user.id), uid: session.user.id, child: const HomeShell());
        } else {
          return ref.watch(waitingInviteProvider) == null ? const LoginScreen() : const DoorSignIn();
        }
      },
    );
  }
}
