import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/expenses.dart';
import '../../logic/calendar_ics.dart';
import '../../l10n/app_localizations.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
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

  const ConnectedCard({super.key, this.notificationsAllowed, this.smsAllowed});

  @override
  ConsumerState<ConnectedCard> createState() => _ConnectedCardState();
}

class _ConnectedCardState extends ConsumerState<ConnectedCard> {
  bool? _notif;
  bool? _sms;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final n = await (widget.notificationsAllowed ?? NotificationService.hasPermission)();
    final s = SmsReader.supported ? await (widget.smsAllowed ?? SmsReader.hasPermission)() : false;
    if (mounted) {
      setState(() {
        _notif = n;
        _sms = s;
      });
    }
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: context.text.titleSmall),
                  Text(state, style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4)),
                ],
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
                    await NotificationService.requestPermission();
                    await _load();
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
          row('🏦', l10n.get('connBankSms'),
              smsOn && (_sms ?? false)
                  ? l10n.get('connBankAuto')
                  : l10n.get('connOff'),
              on: smsOn && (_sms ?? false),
              action: smsOn && (_sms ?? false)
                  ? TextButton(
                      onPressed: () {
                        ref.read(expensesProvider.notifier).setSms(false);
                      },
                      child: Text(l10n.get('connDisable')),
                    )
                  : TextButton(
                      onPressed: () async {
                        await showBankSheet(context, ref);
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
        if (role != UserRole.child)
          row('❤️', l10n.get('connHealth'), l10n.get('connHealthHint')),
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
}
