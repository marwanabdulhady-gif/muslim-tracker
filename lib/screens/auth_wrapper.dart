import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';
import 'home_shell.dart';
import '../providers/guest_mode_provider.dart';
import '../widgets/backup_gate.dart';
import '../providers/app_providers.dart';

/// Where the app decides what to show first.
///
/// It used to decide one thing: no session, therefore sign in. That made the
/// first screen of a private, offline-first habit tracker an email field and a
/// password field — shown to somebody who had not yet been told what the app
/// does, and before the three short steps that would have told them.
///
/// The app has never actually needed the account. Every provider already falls
/// back to a local `'guest'` id, the backup card is already hidden without a
/// user, and settings already says «زائر» where the email would be. Only this
/// file was insisting.
///
/// So the order is now: signed in → their pages; chose to carry on without an
/// account → their pages; neither → one screen that offers both, with the
/// no-account way first.
class AuthWrapper extends ConsumerWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return StreamBuilder<AuthState>(
      stream: ref.watch(authServiceProvider).authStateChanges,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Scaffold(
            body: Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary)),
          );
        }

        final session = snapshot.data?.session;
        if (session != null) {
          // A real account arrived, so the guest choice is spent — otherwise
          // signing out later would silently drop back into guest mode rather
          // than offering the way back in.
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (ref.read(guestModeProvider)) ref.read(guestModeProvider.notifier).clear();
          });
          return BackupGate(key: ValueKey(session.user.id), uid: session.user.id, child: const HomeShell());
        }

        if (ref.watch(guestModeProvider)) return const HomeShell();
        return const LoginScreen();
      },
    );
  }
}
