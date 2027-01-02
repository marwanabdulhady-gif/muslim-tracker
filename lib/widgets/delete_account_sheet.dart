import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, PostgrestException;

import '../l10n/app_localizations.dart';
import '../logic/hifz.dart' show hifzProvider;
import '../data/docs/tile.dart' show tileProvider;
import '../logic/khatma.dart';
import '../providers/app_providers.dart';
import '../providers/my_habits_provider.dart';
import '../providers/preferences_provider.dart';
import '../providers/care_provider.dart';
import '../providers/garden_provider.dart' show restPlantProvider, smallStepsProvider;
import '../providers/us_provider.dart';
import '../services/ai_coach.dart';
import '../services/home_widget_sync.dart';
import '../providers/adhan_provider.dart';
import '../services/adhan.dart';
import '../services/notification_service.dart';
import '../theme/app_palette.dart';
import 'journal/doodle_icons.dart';
import '../logic/prayer_settings.dart';

Future<void> showDeleteAccountSheet(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => const DeleteAccountSheet(),
    );

/// The text to show when deleting failed.
String deleteAccountErrorKey(Object error) {
  if (error is AuthException) {
    final m = error.message.toLowerCase();
    if (m.contains('invalid') && m.contains('credential')) return 'pwWrongCurrent';
  }
  // PGRST202: the server doesn't have the delete function yet, so trying again won't help.
  if (error is PostgrestException && error.code == 'PGRST202') return 'deleteAccountNotYet';
  return 'deleteAccountFailed';
}

/// Explains what is deleted, asks for the password, then deletes the account.
class DeleteAccountSheet extends ConsumerStatefulWidget {
  const DeleteAccountSheet({super.key});

  @override
  ConsumerState<DeleteAccountSheet> createState() => _DeleteAccountSheetState();
}

class _DeleteAccountSheetState extends ConsumerState<DeleteAccountSheet> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context);
    final byGoogle = ref.read(authServiceProvider).googleOnly;
    if (!byGoogle && _password.text.isEmpty) {
      setState(() => _error = l10n.get('pwWrongCurrent'));
      return;
    }
    // Signing out replaces the whole page, so keep what is needed afterwards.
    final container = ProviderScope.containerOf(context, listen: false);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(authServiceProvider).deleteAccount(password: byGoogle ? null : _password.text);
    } on AuthException catch (e) {
      if (e.message == 'cancelled') {
        _fail(null);
        return;
      }
      debugPrint('delete account: $e');
      _fail(l10n.get(e.message == 'a different Google account' ? 'deleteOtherGoogle' : deleteAccountErrorKey(e)));
      return;
    } catch (e) {
      debugPrint('delete account: $e');
      _fail(l10n.get(deleteAccountErrorKey(e)));
      return;
    }
    if (navigator.mounted) navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text(l10n.get('deleteAccountDone'))));
    await NotificationService.cancelAll();
    await Adhan.clear();
    await HomeWidgetSync.clear();
    // Forget what is still in memory, so the next account starts empty.
    container.invalidate(userRoleProvider);
    container.invalidate(habitsProvider);
    container.invalidate(habitPrefsProvider);
    container.invalidate(usProvider);
    container.invalidate(careProvider);
    container.invalidate(cityProvider);
    container.invalidate(prayerRulesProvider);
    container.invalidate(remindersProvider);
    container.invalidate(adhanPrefsProvider);
    container.invalidate(onboardedProvider);
    container.invalidate(khatmaPlanProvider);
    container.invalidate(hifzProvider);
    container.invalidate(smallStepsProvider);
    container.invalidate(restPlantProvider);
    container.invalidate(tileProvider);
    container.invalidate(aiEnabledProvider);
    container.invalidate(aiAccessProvider);
  }

  void _fail(String? message) {
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.get('deleteAccount'), style: context.text.headlineSmall?.copyWith(color: p.margin)),
              const SizedBox(height: 10),
              Text(l10n.get('deleteAccountWarning'), style: context.text.bodyLarge),
              const SizedBox(height: 12),
              if (ref.read(authServiceProvider).googleOnly)
                Text(l10n.get('deleteByGoogle'), style: context.text.bodyMedium?.copyWith(color: p.muted))
              else
                TextField(
                  controller: _password,
                  obscureText: true,
                  enabled: !_busy,
                  autofillHints: const [AutofillHints.password],
                  decoration: InputDecoration(labelText: l10n.get('currentPassword'), prefixIcon: const Doodle(Icons.lock_outline)),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: context.text.bodyMedium?.copyWith(color: p.margin)),
                ),
              const SizedBox(height: 16),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: p.margin, padding: const EdgeInsets.symmetric(vertical: 14)),
                onPressed: _busy ? null : _delete,
                child: _busy
                    ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : Text(l10n.get('deleteAccountConfirm')),
              ),
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: Text(l10n.get('cancel'))),
            ],
          ),
        ),
      ),
    );
  }
}
