import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../logic/auth_validation.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/doodle_icons.dart';

class SignUpScreen extends ConsumerStatefulWidget {
  const SignUpScreen({super.key});

  @override
  ConsumerState<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends ConsumerState<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();
  bool _isLoading = false;
  bool _obscure = true;
  bool _obscureConfirm = true;
  String? _errorKey;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _signUp() async {
    if (!_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() {
      _isLoading = true;
      _errorKey = null;
    });
    try {
      await ref.read(authServiceProvider).signUp(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('✅'),
            content: Text(l10n.get('accountCreated')),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context); // close dialog
                  Navigator.pop(context); // back to sign-in
                },
                child: Text(l10n.get('ok')),
              ),
            ],
          ),
        );
      }
    } on AuthException catch (e) {
      if (mounted) setState(() => _errorKey = authErrorKey(e.message));
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'unexpectedError');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return JournalCover(
      title: l10n.get('appTitle'),
      subtitle: l10n.get('signUpSub'),
      leading: IconButton(
        tooltip: l10n.get('back'),
        icon: const BackButtonIcon(),
        color: Colors.white,
        onPressed: () => Navigator.pop(context),
      ),
      form: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('createAccount'), style: context.text.headlineMedium),
            const SizedBox(height: 10),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              style: context.text.titleMedium,
              decoration: InputDecoration(labelText: '✉ ${l10n.get('email')}'),
              validator: (v) {
                final key = emailErrorKey(v);
                return key == null ? null : l10n.get(key);
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.next,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              style: context.text.titleMedium,
              decoration: InputDecoration(
                labelText: '🔒 ${l10n.get('password')}',
                // The rule is visible before typing, not only as an error
                // after submitting.
                helperText: l10n.get('passwordShort'),
                suffixIcon: IconButton(
                  tooltip: l10n.get(_obscure ? 'showPassword' : 'hidePassword'),
                  icon: Doodle(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.muted),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) {
                final key = newPasswordErrorKey(v);
                return key == null ? null : l10n.get(key);
              },
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _confirmPasswordController,
              obscureText: _obscureConfirm,
              autofillHints: const [AutofillHints.newPassword],
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              onFieldSubmitted: (_) => _signUp(),
              style: context.text.titleMedium,
              decoration: InputDecoration(
                labelText: '🔒 ${l10n.get('confirmPassword')}',
                suffixIcon: IconButton(
                  tooltip: l10n.get(_obscureConfirm ? 'showPassword' : 'hidePassword'),
                  icon: Doodle(_obscureConfirm ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.muted),
                  onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
                ),
              ),
              validator: (v) => v != _passwordController.text ? l10n.get('passwordsDontMatch') : null,
            ),
            if (_errorKey != null) ...[
              const SizedBox(height: 12),
              AuthErrorNote(message: l10n.get(_errorKey!)),
            ],
            const SizedBox(height: 24),
            InkButton(label: l10n.get('signUp'), loading: _isLoading, onPressed: _signUp),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l10n.get('haveAccount'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
                TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.get('signIn'))),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
