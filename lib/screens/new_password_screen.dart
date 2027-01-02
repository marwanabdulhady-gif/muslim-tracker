import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../widgets/change_password_sheet.dart' show passwordProblem;
import '../widgets/journal/cover.dart';
import '../widgets/journal/ink_text.dart';

/// Shown after the reset link opens the app. Saving the password makes
/// AuthWrapper open the journal; the back button signs out.
class NewPasswordScreen extends ConsumerStatefulWidget {
  const NewPasswordScreen({super.key});

  @override
  ConsumerState<NewPasswordScreen> createState() => _NewPasswordScreenState();
}

class _NewPasswordScreenState extends ConsumerState<NewPasswordScreen> {
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final problem = passwordProblem('', _next.text, _confirm.text);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await ref.read(authServiceProvider).setNewPassword(_next.text);
    } on AuthException catch (e) {
      error = switch (e.code) {
        'same_password' => 'pwSameAsOld',
        'weak_password' => 'pwTooShort',
        _ => 'pwFailed',
      };
    } catch (_) {
      error = 'pwFailed';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return JournalCover(
      title: l10n.get('appTitle'),
      subtitle: l10n.get('resetTitle'),
      leading: IconButton(
        icon: const BackButtonIcon(),
        color: Colors.white,
        onPressed: () => ref.read(authServiceProvider).signOut(),
      ),
      form: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.get('resetChoose'), style: context.text.headlineMedium),
          const SizedBox(height: 10),
          TextFormField(
            controller: _next,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            style: context.text.titleMedium,
            decoration: InputDecoration(label: InkText('🔒 ${l10n.get('newPassword')}')),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _confirm,
            obscureText: true,
            style: context.text.titleMedium,
            onFieldSubmitted: (_) => _busy ? null : _save(),
            decoration: InputDecoration(label: InkText('🔒 ${l10n.get('confirmNewPassword')}')),
          ),
          const SizedBox(height: 6),
          Text(l10n.get('pwTooShort'), style: context.text.labelMedium?.copyWith(color: p.muted)),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(l10n.get(_error!), style: context.text.bodyMedium?.copyWith(color: p.margin)),
            ),
          const SizedBox(height: 24),
          InkButton(label: l10n.get('pwSave'), loading: _busy, onPressed: _save),
        ],
      ),
    );
  }
}
