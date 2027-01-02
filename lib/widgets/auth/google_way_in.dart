import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../journal/cover.dart';

/// «أو» and the way in with a Google account, under the email form. The
/// phone's own account picker opens; closing it changes nothing.
class GoogleWayIn extends ConsumerStatefulWidget {
  /// False while the email form is already sending.
  final bool enabled;
  const GoogleWayIn({super.key, this.enabled = true});

  @override
  ConsumerState<GoogleWayIn> createState() => _GoogleWayInState();
}

class _GoogleWayInState extends ConsumerState<GoogleWayIn> {
  bool _loading = false;

  Future<void> _go() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _loading = true);
    try {
      await ref.read(authServiceProvider).signInWithGoogle();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('googleSignInFailed'))));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 14),
        OrLine(l10n.get('orWord')),
        const SizedBox(height: 14),
        InkButton(label: l10n.get('continueWithGoogle'), quiet: true, loading: _loading, onPressed: widget.enabled ? _go : null),
      ],
    );
  }
}
