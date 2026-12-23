import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart';
import '../../services/floating_coach.dart';
import '../../theme/app_palette.dart';
import '../ui/cards.dart';
import '../ui/paper_button.dart';
import 'floating_pictures.dart';

/// Settings: the coach over other apps. Off until turned on here and allowed
/// in the phone's settings.
class FloatingCoachRow extends ConsumerStatefulWidget {
  const FloatingCoachRow({super.key});

  @override
  ConsumerState<FloatingCoachRow> createState() => _FloatingCoachRowState();
}

class _FloatingCoachRowState extends ConsumerState<FloatingCoachRow> with WidgetsBindingObserver {
  bool _on = false;
  bool _asked = false; // sent to the phone's settings, not back yet
  bool _resting = false; // no prayer questions for some days
  bool _refused = false; // came back without it being allowed

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _look();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _look();
  }

  /// It can be hidden from outside the app, so ask the phone each time.
  Future<void> _look() async {
    if (_asked) {
      _asked = false;
      if (await FloatingCoach.allowed()) return _turnOn();
      if (mounted) setState(() => _refused = true);
    }
    final on = await FloatingCoach.isOn();
    final resting = on && await FloatingCoach.restUntil() != null;
    if (mounted && (on != _on || resting != _resting)) {
      setState(() {
        _on = on;
        _resting = resting;
      });
    }
  }

  Future<void> _turnOn() async {
    await updateFloatingCoach(ref, force: true);
    final on = await FloatingCoach.turnOn();
    if (!mounted) return;
    setState(() {
      _on = on;
      _refused = false;
    });
    ref.read(floatingTurnedProvider.notifier).state++;
    if (on) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('floatReady'))));
  }

  Future<void> _tap() async {
    if (_on) {
      await FloatingCoach.turnOff();
      if (!mounted) return;
      setState(() => _on = false);
      ref.read(floatingTurnedProvider.notifier).state++;
      return;
    }
    if (await FloatingCoach.allowed()) return _turnOn();
    if (!mounted) return;
    final l10n = AppLocalizations.of(context);
    final go = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.get('floatOn')),
        content: Text(l10n.get('floatAsk')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text(l10n.get('cancel'))),
          PaperButton(label: l10n.get('floatAskGo'), filled: true, onTap: () => Navigator.pop(context, true)),
        ],
      ),
    );
    if (go != true) return;
    _asked = true;
    await FloatingCoach.askPermission();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckRow(label: l10n.get('floatOn'), subtitle: l10n.get('floatOnSub'), color: p.pen, checked: _on, onTap: _tap),
        if (_on)
          CheckRow(
            label: l10n.get('floatAsksOn'),
            subtitle: l10n.get('floatAsksOnSub'),
            color: p.pen,
            checked: ref.watch(companionPrefsProvider).asks,
            onTap: () {
              final prefs = ref.read(companionPrefsProvider);
              ref.read(companionPrefsProvider.notifier).set(prefs.copyWith(asks: !prefs.asks));
            },
          ),
        if (_on && _resting)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaperButton(
              label: l10n.get('restEnd'),
              onTap: () async {
                await FloatingCoach.endRest();
                if (mounted) setState(() => _resting = false);
              },
            ),
          ),
        if (_refused && !_on)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.get('floatBlocked'), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
              const SizedBox(height: 8),
              PaperButton(
                label: l10n.get('floatAppInfo'),
                onTap: () {
                  _asked = true;
                  FloatingCoach.openAppInfo();
                },
              ),
            ]),
          ),
      ],
    );
  }
}
