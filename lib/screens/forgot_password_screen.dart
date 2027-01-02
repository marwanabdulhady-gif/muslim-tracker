import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/ink_text.dart';

/// Asks for the account's email and sends the password reset link to it.
class ForgotPasswordScreen extends ConsumerStatefulWidget {
  final String email;
  const ForgotPasswordScreen({super.key, this.email = ''});

  @override
  ConsumerState<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    String? error;
    try {
      await ref.read(authServiceProvider).sendPasswordReset(_email.text.trim());
    } on AuthException catch (e) {
      error = e.statusCode == '429' ? 'resetTooMany' : 'resetFailed';
    } catch (_) {
      error = 'resetFailed';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _sent = error == null;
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
        onPressed: () => Navigator.pop(context),
      ),
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('forgotPassword'), style: context.text.headlineMedium),
            const SizedBox(height: 10),
            Text(l10n.get(_sent ? 'resetSent' : 'resetIntro'), style: context.text.bodyLarge),
            if (!_sent) ...[
              const SizedBox(height: 8),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                autofillHints: const [AutofillHints.email],
                style: context.text.titleMedium,
                onFieldSubmitted: (_) => _busy ? null : _send(),
                decoration: InputDecoration(label: InkText('✉ ${l10n.get('email')}')),
                validator: (v) => (v == null || v.trim().isEmpty) ? l10n.get('enterEmail') : null,
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(l10n.get(_error!), style: context.text.bodyMedium?.copyWith(color: p.margin)),
                ),
              const SizedBox(height: 24),
              InkButton(label: l10n.get('resetSend'), loading: _busy, onPressed: _send),
            ],
          ],
        ),
      ),
    );
  }
}
