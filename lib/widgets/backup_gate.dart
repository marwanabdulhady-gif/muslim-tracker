import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../data/docs/expenses.dart';
import '../data/docs/fitness.dart';
import '../data/docs/heart.dart';
import '../data/docs/library.dart';
import '../data/docs/relatives.dart';
import '../l10n/app_localizations.dart';
import '../logic/khatma.dart';
import '../providers/app_providers.dart';
import '../providers/gamification_provider.dart';
import '../providers/preferences_provider.dart';
import '../providers/theme_mode_provider.dart';
import '../screens/dashboard_screen.dart' show overviewModeProvider;
import '../services/ai_coach.dart' show aiDocProvider;
import '../services/cloud_backup.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import 'journal/cover.dart';
import 'periods/period_views.dart' show periodProvider;
import 'ui/cards.dart';

/// The signed-in user's backup.
final cloudBackupProvider = Provider.family<CloudBackup, String>((ref, uid) {
  final backup = CloudBackup(uid, SupabaseBackupRemote(Supabase.instance.client, uid));
  ref.onDispose(backup.dispose);
  return backup;
});

/// Reads everything again after saved data was brought back to this phone, so
/// no screen keeps (and later saves) the empty version it started with.
void reloadRestored(WidgetRef ref) {
  ref.invalidate(localeProvider);
  ref.invalidate(userRoleProvider);
  ref.invalidate(themeModeProvider);
  ref.invalidate(habitsProvider);
  ref.invalidate(cityProvider);
  ref.invalidate(remindersProvider);
  ref.invalidate(onboardedProvider);
  ref.invalidate(khatmaPlanProvider);
  ref.invalidate(periodProvider);
  ref.invalidate(overviewModeProvider);
  ref.invalidate(dailyEntryProvider);
  ref.invalidate(gamificationProvider);
  ref.invalidate(libraryProvider);
  ref.invalidate(fitnessProvider);
  ref.invalidate(relativesProvider);
  ref.invalidate(heartProvider);
  ref.invalidate(expensesProvider);
  ref.invalidate(aiDocProvider);
  // No cold OS prompt here: restoring a journal must not ambush the user
  // with a permission dialog they never asked for. Reminder prefs come
  // back as saved; Settings shows honest notification state with a
  // one-tap enable (see the "What's connected" card).
}

/// Runs the first full sync before the journal opens, so a new install starts
/// with all its days and settings. Afterwards it syncs quietly in the background.
class BackupGate extends ConsumerStatefulWidget {
  final String uid;
  final Widget child;
  final Duration timeout;
  const BackupGate({super.key, required this.uid, required this.child, this.timeout = const Duration(seconds: 25)});

  @override
  ConsumerState<BackupGate> createState() => _BackupGateState();
}

enum _Stage { working, failed, open }

class _BackupGateState extends ConsumerState<BackupGate> {
  late final CloudBackup _backup = ref.read(cloudBackupProvider(widget.uid));
  late _Stage _stage = _backup.ready ? _Stage.open : _Stage.working;

  @override
  void initState() {
    super.initState();
    _backup.ready ? _quietSync() : _firstSync();
  }

  Future<void> _quietSync() async {
    _backup.watchSettings();
    try {
      await _backup.sync();
    } catch (e) {
      debugPrint('backup: $e');
    }
  }

  Future<void> _firstSync() async {
    try {
      final restored = await _backup.sync().timeout(widget.timeout);
      if (!mounted) return;
      if (restored) reloadRestored(ref);
      _backup.watchSettings();
      setState(() => _stage = _Stage.open);
    } catch (e) {
      debugPrint('backup: $e');
      if (!mounted) return;
      // An existing journal opens as usual and tries again next time.
      setState(() => _stage = _backup.freshInstall ? _Stage.failed : _Stage.open);
    }
  }

  /// Opens the journal now and keeps trying to bring the saved data back.
  Future<void> _continueWithout() async {
    await _backup.skipRestore();
    if (!mounted) return;
    setState(() => _stage = _Stage.open);
    try {
      final restored = await _backup.sync();
      if (!mounted) return;
      if (restored) reloadRestored(ref);
      _backup.watchSettings();
    } catch (e) {
      debugPrint('backup: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_stage == _Stage.open) return widget.child;
    final l10n = AppLocalizations.of(context);
    final failed = _stage == _Stage.failed;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!failed) CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
                const SizedBox(height: 20),
                Text(
                  l10n.get(failed ? 'backupRestoreFailed' : 'backupRestoring'),
                  textAlign: TextAlign.center,
                  style: context.text.titleLarge,
                ),
                if (failed) ...[
                  const SizedBox(height: 24),
                  InkButton(
                    label: l10n.get('backupRetry'),
                    onPressed: () {
                      setState(() => _stage = _Stage.working);
                      _firstSync();
                    },
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: _continueWithout,
                    child: Text(l10n.get('backupSkip')),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Settings card: shows whether everything is saved online, and saves it now.
class BackupCard extends ConsumerStatefulWidget {
  final String uid;
  final int index;
  const BackupCard({super.key, required this.uid, required this.index});

  @override
  ConsumerState<BackupCard> createState() => _BackupCardState();
}

class _BackupCardState extends ConsumerState<BackupCard> {
  bool _busy = false;
  bool _failed = false;
  String? _verifyText;

  Future<void> _save() async {
    setState(() => _busy = true);
    var failed = false;
    try {
      final restored = await ref.read(cloudBackupProvider(widget.uid)).sync().timeout(const Duration(seconds: 40));
      if (restored && mounted) reloadRestored(ref);
    } catch (e) {
      debugPrint('backup: $e');
      failed = true;
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _failed = failed;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = ref.watch(localeProvider).languageCode;
    final last = ref.watch(cloudBackupProvider(widget.uid)).last;
    final status = _failed
        ? l10n.get('backupFailed')
        : last == null
            ? l10n.get('backupNever')
            : l10n.fmt('backupDone', {'n': last.days, 'at': DateFormat('d MMM, h:mm a', lang).format(last.at)});
    return SectionCard(
      index: widget.index,
      title: l10n.get('backupTitle'),
      subtitle: l10n.get('backupSub'),
      emoji: '☁️',
      color: CategoryColors.knowledge,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            status,
            style: context.text.titleMedium?.copyWith(color: _failed ? context.palette.margin : null),
          ),
          const SizedBox(height: 12),
          InkButton(label: l10n.get('backupNow'), loading: _busy, onPressed: _save),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: _busy
                ? null
                : () async {
                    setState(() => _busy = true);
                    try {
                      final r = await ref
                          .read(cloudBackupProvider(widget.uid))
                          .verify()
                          .timeout(const Duration(seconds: 40));
                      if (mounted) {
                        setState(() => _verifyText = r.complete
                            ? l10n.fmt('backupVerifyOk',
                                {'days': r.cloudDays, 'docs': r.cloudDocs})
                            : l10n.fmt('backupVerifyMissing',
                                {'n': r.missingDays + r.missingDocs}));
                      }
                    } catch (e) {
                      debugPrint('backup verify: $e');
                      if (mounted) setState(() => _verifyText = l10n.get('backupFailed'));
                    }
                    if (mounted) setState(() => _busy = false);
                  },
            child: Text(l10n.get('backupVerify')),
          ),
          if (_verifyText != null) ...[
            const SizedBox(height: 8),
            Text(_verifyText!, style: context.text.bodyMedium),
          ],
        ],
      ),
    );
  }
}
