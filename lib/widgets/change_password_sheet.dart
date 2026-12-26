import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import 'ui/motion.dart';
import 'journal/doodle_icons.dart';

/// Returns an l10n key for the first problem with the new password, or null.
String? passwordProblem(String current, String next, String confirm) {
  if (next.length < 8) return 'pwTooShort';
  if (next != confirm) return 'pwMismatch';
  if (next == current) return 'pwSameAsOld';
  return null;
}

Future<void> showChangePasswordSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => const ChangePasswordSheet(),
  );
}

class ChangePasswordSheet extends ConsumerStatefulWidget {
  const ChangePasswordSheet({super.key});

  @override
  ConsumerState<ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends ConsumerState<ChangePasswordSheet> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _show = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context);
    final problem = _current.text.isEmpty ? 'pwWrongCurrent' : passwordProblem(_current.text, _next.text, _confirm.text);
    if (problem != null) {
      setState(() => _error = l10n.get(problem));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).changePassword(current: _current.text, next: _next.text);
      if (!mounted) return;
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      Celebration.burst(context, count: 40);
      messenger.showSnackBar(SnackBar(content: Text(l10n.get('pwChanged'))));
    } on AuthException catch (e) {
      final m = e.message.toLowerCase();
      setState(() {
        _busy = false;
        _error = l10n.get(m.contains('invalid') && m.contains('credential')
            ? 'pwWrongCurrent'
            : m.contains('different') || m.contains('same')
                ? 'pwSameAsOld'
                : m.contains('weak') || m.contains('least')
                    ? 'pwTooShort'
                    : 'pwFailed');
      });
    } catch (_) {
      setState(() {
        _busy = false;
        _error = l10n.get('pwFailed');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    InputDecoration deco(String key) => InputDecoration(
          labelText: l10n.get(key),
          suffixIcon: IconButton(
            tooltip: l10n.get(_show ? 'hidePassword' : 'showPassword'),
            icon: Doodle(_show ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => setState(() => _show = !_show),
          ),
        );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('🔑 ${l10n.get('changePassword')}', style: context.text.headlineSmall),
              const SizedBox(height: 8),
              TextField(controller: _current, obscureText: !_show, autofillHints: const [AutofillHints.password], textInputAction: TextInputAction.next, autocorrect: false, enableSuggestions: false, decoration: deco('currentPassword')),
              TextField(controller: _next, obscureText: !_show, autofillHints: const [AutofillHints.newPassword], textInputAction: TextInputAction.next, autocorrect: false, enableSuggestions: false, decoration: deco('newPassword')),
              TextField(
                controller: _confirm,
                obscureText: !_show,
                textInputAction: TextInputAction.done,
                autocorrect: false,
                enableSuggestions: false,
                decoration: deco('confirmNewPassword'),
                onSubmitted: (_) => _busy ? null : _save(),
              ),
              const SizedBox(height: 6),
              Text(l10n.get('pwTooShort'), style: context.text.labelMedium?.copyWith(color: p.muted)),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Semantics(liveRegion: true, child: Text(_error!, style: context.text.bodyMedium?.copyWith(color: p.margin))),
                ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: p.pen, padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const ButtonSpinner(color: Colors.white)
                    : Text(l10n.get('pwSave')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
