import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../widgets/auth/google_sign_in_button.dart';
import '../widgets/journal/cover.dart';
import 'forgot_password_screen.dart';
import 'signup_screen.dart';
import '../widgets/journal/doodle_icons.dart';
import '../widgets/journal/ink_text.dart';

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
  bool _googleLoading = false;
  bool _obscure = true;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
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

  Future<void> _googleLogin() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _googleLoading = true);
    try {
      final launched = await ref.read(authServiceProvider).signInWithGoogle();
      if (!launched && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('googleSignInFailed'))));
      }
    } on AuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('googleSignInFailed'))));
      }
    } finally {
      if (mounted) setState(() => _googleLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return JournalCover(
      subtitle: l10n.get('signInSub'),
      form: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('welcomeBack'), style: context.text.headlineMedium),
            const SizedBox(height: 10),
            TextFormField(
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              autofillHints: const [AutofillHints.email],
              style: context.text.titleMedium,
              decoration: InputDecoration(label: InkText('✉ ${l10n.get('email')}')),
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
                label: InkText('🔒 ${l10n.get('password')}'),
                suffixIcon: IconButton(
                  icon: Doodle(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.muted),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty) ? l10n.get('enterPassword') : null,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => ForgotPasswordScreen(email: _emailController.text.trim())),
                ),
                child: Text(l10n.get('forgotPassword')),
              ),
            ),
            const SizedBox(height: 12),
            InkButton(label: l10n.get('signIn'), loading: _isLoading, onPressed: _googleLoading ? null : _login),
            const SizedBox(height: 16),
            AuthDivider(text: l10n.get('orBetween')),
            const SizedBox(height: 12),
            GoogleSignInButton(
              label: l10n.get('continueWithGoogle'),
              loading: _googleLoading,
              onPressed: _isLoading ? null : _googleLogin,
            ),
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
