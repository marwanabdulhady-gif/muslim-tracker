import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../widgets/journal/cover.dart';
import 'signup_screen.dart';
import '../widgets/journal/doodle_icons.dart';

export '../providers/app_providers.dart' show authServiceProvider;

class LoginScreen extends ConsumerStatefulWidget {
  const LoginScreen({super.key});

  @override
  ConsumerState<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends ConsumerState<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isLoading = false;
  bool _isGoogleLoading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_isGoogleLoading || !_formKey.currentState!.validate()) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isLoading = true);
    try {
      await ref.read(authServiceProvider).signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('unexpectedError'))));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _loginWithGoogle() async {
    if (_isLoading || _isGoogleLoading) return;
    final l10n = AppLocalizations.of(context);
    setState(() => _isGoogleLoading = true);
    try {
      final didOpenBrowser = await ref.read(authServiceProvider).signInWithGoogle();
      if (!didOpenBrowser && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('googleSignInCouldntStart'))));
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('googleSignInCouldntStart'))));
      }
    } finally {
      if (mounted) setState(() => _isGoogleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return JournalCover(
      title: l10n.get('appTitle'),
      subtitle: l10n.get('signInSub'),
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('welcomeBack'), style: context.text.headlineMedium),
            const SizedBox(height: 18),
            _GoogleSignInButton(
              label: l10n.get('signInWithGoogle'),
              loading: _isGoogleLoading,
              onPressed: _isLoading ? null : _loginWithGoogle,
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(l10n.get('or'), style: context.text.labelMedium?.copyWith(color: p.muted)),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              style: context.text.titleMedium,
              decoration: InputDecoration(labelText: '✉ ${l10n.get('email')}'),
              validator: (v) => (v == null || v.isEmpty) ? l10n.get('enterEmail') : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _passwordController,
              obscureText: _obscure,
              autofillHints: const [AutofillHints.password],
              style: context.text.titleMedium,
              onFieldSubmitted: (_) => _login(),
              decoration: InputDecoration(
                labelText: '🔒 ${l10n.get('password')}',
                suffixIcon: IconButton(
                  icon: Doodle(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.muted),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty) ? l10n.get('enterPassword') : null,
            ),
            const SizedBox(height: 24),
            InkButton(label: l10n.get('signIn'), loading: _isLoading, onPressed: _isGoogleLoading ? null : _login),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(l10n.get('noAccount'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
                TextButton(
                  onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const SignUpScreen())),
                  child: Text(l10n.get('signUp')),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A clear, full-width entry point for the browser-based Google OAuth flow.
/// Kept separate from the ink-filled email button so both choices are easy to
/// distinguish on the notebook page.
class _GoogleSignInButton extends StatelessWidget {
  final String label;
  final bool loading;
  final VoidCallback? onPressed;

  const _GoogleSignInButton({
    required this.label,
    required this.loading,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      enabled: !loading && onPressed != null,
      label: label,
      child: SizedBox(
        height: 52,
        child: OutlinedButton(
          key: const Key('google-sign-in-button'),
          onPressed: loading ? null : onPressed,
          style: OutlinedButton.styleFrom(
            foregroundColor: p.ink,
            backgroundColor: p.paper,
            disabledForegroundColor: p.muted,
            side: BorderSide(color: p.border, width: 1.5),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
          ),
          child: loading
              ? SizedBox(
                  width: 22,
                  height: 22,
                  child: CircularProgressIndicator(strokeWidth: 2, color: p.pen),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'G',
                      textDirection: TextDirection.ltr,
                      style: TextStyle(
                        color: Color(0xFF4285F4),
                        fontFamily: 'sans-serif',
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(label, style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
                  ],
                ),
        ),
      ),
    );
  }
}
