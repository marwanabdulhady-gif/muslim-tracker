import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/expenses.dart';
import '../../logic/calendar_ics.dart';
import '../../logic/connectivity_flow.dart';
import '../../logic/health_source.dart';
import '../../l10n/app_localizations.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/health_source_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../services/notification_service.dart';
import '../../services/sms_reader.dart';
import '../money/money_widgets.dart' show showBankSheet;
import '../../theme/app_palette.dart';

/// "What's connected" — one honest place that says what is linked to the
/// app (account, notifications, location, bank messages), what is not, and
/// how to undo each. Granting access should feel as easy as it does in the
/// tools people already trust: one permission at a time, value explained
/// first, and the current state always visible afterwards.
class ConnectedCard extends ConsumerStatefulWidget {
  /// Injectable for tests; defaults to the real OS checks.
  final Future<bool> Function()? notificationsAllowed;
  final Future<bool> Function()? smsAllowed;

  /// Health-store state and the one-time permission ask, injectable for
  /// tests; default to the app's [HealthSource]. Checking availability
  /// never prompts and never reads data — the ask happens only on the
  /// row's own button, and reading still needs a tap in the vitality card
  /// plus human confirmation of whatever is proposed.
  final Future<HealthAvailability> Function()? healthAvailability;
  final Future<bool> Function()? healthRequestPermission;

  const ConnectedCard({
    super.key,
    this.notificationsAllowed,
    this.smsAllowed,
    this.healthAvailability,
    this.healthRequestPermission,
  });

  @override
  ConsumerState<ConnectedCard> createState() => _ConnectedCardState();
}

class _ConnectedCardState extends ConsumerState<ConnectedCard> {
  bool? _notif;
  bool? _sms;
  HealthAvailability? _health;

  /// True only after the person granted health permission from this card
  /// in this session. Availability alone does not prove a grant (iOS hides
  /// read denial), so the row never claims "on" from availability alone.
  bool _healthGranted = false;
  bool _healthAsking = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Each check lands on its own: one slow or hanging platform check
  /// (a health channel that never answers) must not freeze the state of
  /// every other row behind it.
  Future<void> _load() async {
    await Future.wait([
      () async {
        final n = await (widget.notificationsAllowed ?? NotificationService.hasPermission)();
        if (mounted) setState(() => _notif = n);
      }(),
      () async {
        final s = SmsReader.supported ? await (widget.smsAllowed ?? SmsReader.hasPermission)() : false;
        if (mounted) setState(() => _sms = s);
      }(),
      () async {
        HealthAvailability h;
        try {
          // No timeout timer here: the HealthSource contract is
          // never-throw, and a pending check only leaves this row at
          // '…' — it cannot block the other rows (see above).
          h = await (widget.healthAvailability ?? ref.read(healthSourceProvider).availability)();
        } catch (_) {
          h = HealthAvailability.unknown;
        }
        if (mounted) setState(() => _health = h);
      }(),
    ]);
  }

  /// The health row's single next step: ask once, in context, after the
  /// row text has explained what reading does and does not do. Granting
  /// here only permits a later explicit read; nothing is read or saved by
  /// this tap. A double tap cannot fire the OS prompt twice.
  Future<void> _askHealth() async {
    if (_healthAsking) return;
    setState(() => _healthAsking = true);
    final granted = await (widget.healthRequestPermission ?? ref.read(healthSourceProvider).requestPermission)();
    if (!mounted) return;
    setState(() {
      _healthAsking = false;
      _healthGranted = granted;
      if (!granted) _health = HealthAvailability.permissionDenied;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final user = ref.watch(authServiceProvider).currentUser;
    final city = ref.watch(cityProvider);
    final role = ref.watch(userRoleProvider);
    final smsOn = ref.watch(expensesProvider).smsOn;
    final reminders = ref.watch(remindersProvider);
    final paused = reminders.pausedUntil != null && reminders.pausedUntil!.isAfter(DateTime.now());

    Widget row(String emoji, String label, String state, {bool on = false, Widget? action}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(width: 10),
            Expanded(
              child: Semantics(
                // State in words for screen readers; the dot is a visual
                // echo of `on`, never the only carrier of on/off.
                label: '$label: $state',
                child: ExcludeSemantics(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            key: ValueKey('conn-dot-$label-${on ? 'on' : 'off'}'),
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: on ? p.success : p.border,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Flexible(child: Text(label, style: context.text.titleSmall)),
                        ],
                      ),
                      Text(state, style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4)),
                    ],
                  ),
                ),
              ),
            ),
            if (action != null) action,
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row('👤', l10n.get('connAccount'), user == null ? l10n.get('connGuest') : l10n.get('connSignedIn'),
            on: user != null),
        row(
          '🔔',
          l10n.get('connNotifications'),
          _notif == null
              ? '…'
              : paused
                  ? l10n.get('connPaused')
                  : l10n.get(_notif! ? 'connOn' : 'connOff'),
          on: (_notif ?? false) && !paused,
          action: _notif == false
              ? TextButton(
                  onPressed: () async {
                    final granted = await NotificationService.requestPermission();
                    await _load();
                    // Denial must not be a silent dead end: one next step.
                    if (!granted && context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text(l10n.get('connNotifDeniedNext'))),
                      );
                    }
                  },
                  child: Text(l10n.get('connEnable')),
                )
              : reminders.any
                  ? TextButton(
                      onPressed: () {
                        final now = DateTime.now();
                        ref.read(remindersProvider.notifier).set(reminders.copyWith(
                              pausedUntil: paused ? null : DateTime(now.year, now.month, now.day + 1),
                              clearPaused: paused,
                            ));
                      },
                      child: Text(l10n.get(paused ? 'connResume' : 'connPauseToday')),
                    )
                  : null,
        ),
        row('📍', l10n.get('connLocation'),
            city.isCustom ? l10n.get('connLocationMine') : l10n.get('connLocationManual'),
            on: city.isCustom),
        if (SmsReader.supported && role != UserRole.child)
          // Honest state, one next step: "on in the app but the phone
          // permission is off" is its own state (not "Off"), and the
          // off state explains the benefit here so the Enable tap is
          // informed and can go straight to the OS prompt.
          row('🏦', l10n.get('connBankSms'),
              switch (bankLinkState(smsOn: smsOn, permission: _sms)) {
                BankLinkState.unknown => '…',
                BankLinkState.on => l10n.get('connBankAuto'),
                BankLinkState.needsPermission => l10n.get('connBankNeedsPermission'),
                BankLinkState.off => l10n.get('connBankOffHint'),
              },
              on: bankLinkState(smsOn: smsOn, permission: _sms) == BankLinkState.on,
              action: bankLinkState(smsOn: smsOn, permission: _sms) == BankLinkState.on
                  ? TextButton(
                      onPressed: () {
                        ref.read(expensesProvider.notifier).setSms(false);
                      },
                      child: Text(l10n.get('connDisable')),
                    )
                  : TextButton(
                      onPressed: () async {
                        await showBankSheet(context, ref, explained: true);
                        await _load();
                      },
                      child: Text(l10n.get('connEnable')),
                    )),
        if (!SmsReader.supported && role != UserRole.child)
          row('🏦', l10n.get('connBankSms'), l10n.get('connIosShortcuts')),
        row('🗓️', l10n.get('connCalendar'), l10n.get('connCalendarHint'),
            action: TextButton(
              onPressed: () async {
                final ics = prayerCalendarIcs(
                  city: city,
                  lang: Localizations.localeOf(context).languageCode,
                  from: DateTime.now(),
                );
                await Clipboard.setData(ClipboardData(text: ics));
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(l10n.get('connCalendarDone'))));
                }
              },
              child: Text(l10n.get('connCalendarCopy')),
            )),
        if (role != UserRole.child) _healthRow(l10n, row),
        row('💬', l10n.get('connWhatsApp'), l10n.get('connWhatsAppHint')),
        row('↗️', l10n.get('connShare'), l10n.get('connShareHint'), on: true),
        row('🤖', l10n.get('connAssistant'),
            '${l10n.get('connAssistantHint')}\n${l10n.get('connAssistantScopes')}',
            on: user != null),
        const SizedBox(height: 8),
        Text(l10n.get('connRevokeHint'),
            style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
      ],
    );
  }

  /// Health row: honest state per availability, exactly one next step.
  /// - not wired / no provider / unsupported / unknown: say so and point
  ///   at the working alternative (add-health link, manual entry) — no
  ///   dead "Turn on" button for a reader that does not exist yet.
  /// - available, not yet granted here: explain first (nothing read
  ///   without a tap, nothing saved without confirmation), one button.
  /// - granted here: "On" plus the same explanation; undo is the revoke
  ///   hint at the bottom of the card / OS permissions.
  /// - denied: say nothing was read, keep the same one button as the way
  ///   back (the OS may route it to Settings).
  Widget _healthRow(
    AppLocalizations l10n,
    Widget Function(String, String, String, {bool on, Widget? action}) row,
  ) {
    final label = l10n.get('connHealth');
    switch (_health) {
      case null:
        return row('❤️', label, '…');
      case HealthAvailability.available:
        return row(
          '❤️',
          label,
          _healthGranted
              ? '${l10n.get('connOn')} — ${l10n.get('vitalityLocalNote')}'
              : l10n.get('vitalityLocalNote'),
          on: _healthGranted,
          action: _healthGranted
              ? null
              : TextButton(
                  onPressed: _healthAsking ? null : _askHealth,
                  child: Text(l10n.get('connEnable')),
                ),
        );
      case HealthAvailability.permissionDenied:
        return row(
          '❤️',
          label,
          l10n.get('vitalityHealthDenied'),
          action: TextButton(
            onPressed: _healthAsking ? null : _askHealth,
            child: Text(l10n.get('connEnable')),
          ),
        );
      case HealthAvailability.notWired:
      case HealthAvailability.providerMissing:
      case HealthAvailability.notSupported:
      case HealthAvailability.unknown:
        return row('❤️', label, l10n.get('connHealthHint'));
    }
  }
}
