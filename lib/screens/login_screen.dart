import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../l10n/app_localizations.dart';
import '../logic/auth_validation.dart';
import '../providers/app_providers.dart';
import '../providers/guest_mode_provider.dart';
import '../providers/preferences_provider.dart';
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
  bool _obscure = true;
  String? _errorKey;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      _isLoading = true;
      _errorKey = null;
    });
    try {
      await ref.read(authServiceProvider).signIn(
            email: _emailController.text.trim(),
            password: _passwordController.text,
          );
    } on AuthException catch (e) {
      // Translated, persistent, next to the fields — not raw server English
      // in a SnackBar that vanishes mid-read.
      if (mounted) setState(() => _errorKey = authErrorKey(e.message));
    } catch (_) {
      if (mounted) setState(() => _errorKey = 'unexpectedError');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _forgotPassword() async {
    final l10n = AppLocalizations.of(context);
    final emailController =
        TextEditingController(text: _emailController.text.trim());
    final formKey = GlobalKey<FormState>();
    var sending = false;
    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(l10n.get('forgotPassword')),
          content: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.get('forgotPasswordBody')),
                const SizedBox(height: 12),
                TextFormField(
                  controller: emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.done,
                  autocorrect: false,
                  enableSuggestions: false,
                  textCapitalization: TextCapitalization.none,
                  decoration: InputDecoration(labelText: '✉ ${l10n.get('email')}'),
                  validator: (v) {
                    final key = emailErrorKey(v);
                    return key == null ? null : l10n.get(key);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: sending ? null : () => Navigator.pop(dialogContext, false),
              child: Text(l10n.get('cancel')),
            ),
            TextButton(
              onPressed: sending
                  ? null
                  : () async {
                      if (!formKey.currentState!.validate()) return;
                      setDialogState(() => sending = true);
                      try {
                        await ref
                            .read(authServiceProvider)
                            .resetPassword(email: emailController.text.trim());
                      } catch (_) {
                        // Same confirmation either way: never reveal whether
                        // the address is registered.
                      }
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext, true);
                      }
                    },
              child: Text(l10n.get('sendResetLink')),
            ),
          ],
        ),
      ),
    );
    emailController.dispose();
    if (sent == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(l10n.get('resetLinkSent')),
          duration: const Duration(seconds: 6),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    // First run or coming back? The app knows, because `onboarded` is stored
    // on the phone. It used to say «أهلاً بعودتك» — *welcome back* — to somebody
    // who had never been here before, and then ask them for a password.
    final firstRun = !ref.watch(onboardedProvider);
    return JournalCover(
      title: l10n.get('appTitle'),
      subtitle: firstRun ? l10n.get('guestStartWhy') : l10n.get('signInSub'),
      form: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // The way in that needs nothing, offered first and largest. This is
            // the whole point: the app works completely without an account and
            // always did, so asking for one before showing anything was a
            // toll booth on an open road.
            InkButton(
              label: l10n.get('guestStart'),
              onPressed: () {
                ref.read(guestModeProvider.notifier).continueAsGuest();
                // Reached from Settings, this screen was pushed on top of the
                // app rather than being the app's first screen — so go back
                // instead of sitting there having apparently done nothing.
                if (Navigator.of(context).canPop()) Navigator.of(context).maybePop();
              },
            ),
            const SizedBox(height: 10),
            Text(
              l10n.get('guestStartNote'),
              textAlign: TextAlign.center,
              style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.45),
            ),
            const SizedBox(height: 22),
            Text(firstRun ? l10n.get('firstRunWelcome') : l10n.get('welcomeBack'),
                style: context.text.headlineMedium),
            const SizedBox(height: 6),
            Text(l10n.get('guestSignIn'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
            const SizedBox(height: 14),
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
              autofillHints: const [AutofillHints.password],
              textInputAction: TextInputAction.done,
              autocorrect: false,
              enableSuggestions: false,
              textCapitalization: TextCapitalization.none,
              style: context.text.titleMedium,
              onFieldSubmitted: (_) => _login(),
              decoration: InputDecoration(
                labelText: '🔒 ${l10n.get('password')}',
                suffixIcon: IconButton(
                  tooltip: l10n.get(_obscure ? 'showPassword' : 'hidePassword'),
                  icon: Doodle(_obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, color: p.muted),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
              validator: (v) => (v == null || v.isEmpty) ? l10n.get('enterPassword') : null,
            ),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: _isLoading ? null : _forgotPassword,
                child: Text(l10n.get('forgotPassword')),
              ),
            ),
            if (_errorKey != null) ...[
              AuthErrorNote(message: l10n.get(_errorKey!)),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 12),
            InkButton(label: l10n.get('signIn'), loading: _isLoading, onPressed: _login),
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
