import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../logic/ambience.dart';
import '../providers/app_providers.dart' show authServiceProvider;
import '../providers/door_provider.dart';
import '../widgets/family/door_parts.dart';
import '../widgets/family/door_slips.dart' show sayBelow;
import '../widgets/illustrations/room.dart';
import 'login_screen.dart';

/// Whoever installed the app from an invite, at the door already: signing in
/// is all that's left. The way in with an email is one touch further.
class DoorSignIn extends ConsumerStatefulWidget {
  const DoorSignIn({super.key});
  @override
  ConsumerState<DoorSignIn> createState() => _DoorSignInState();
}

class _DoorSignInState extends ConsumerState<DoorSignIn> {
  bool _busy = false, _email = false;

  Future<void> _google() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(authServiceProvider).signInWithGoogle();
    } catch (_) {
      if (mounted) sayBelow(context, DoorWords.read(context, ref)('googleSignInFailed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // in place, so that signing in there leaves nothing over the app
    if (_email) return PopScope(canPop: false, onPopInvokedWithResult: (_, __) => setState(() => _email = false), child: const LoginScreen());
    final w = DoorWords.of(context, ref), night = ref.watch(ambienceProvider).light.stars;
    return SceneOver(
      needs: 622,
      least: 760,
      painter: (_) => FrontDoorPainter(night: night),
      things: (_) => [Positioned(left: 40, right: 40, top: 214, height: 72, child: Center(child: WallSign(w('doorSign'))))],
      slip: Slip(
        head: w('doorSaved'),
        says: w('doorSavedLine'),
        onClose: ref.read(waitingInviteProvider.notifier).drop,
        doing: [
          _busy
              ? const SizedBox(height: 46, width: 46, child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: slipGreen))))
              : slipWord(w('continueWithGoogle'), _google, main: true),
          slipWord(w('doorByEmail'), () => setState(() => _email = true), small: true),
        ],
      ),
    );
  }
}
