import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'login_screen.dart';
import 'home_shell.dart';
import '../widgets/backup_gate.dart';
import '../providers/app_providers.dart';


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
          return BackupGate(key: ValueKey(session.user.id), uid: session.user.id, child: const HomeShell());
        } else {
          return const LoginScreen();
        }
      },
    );
  }
}
