import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart';
import '../../services/floating_coach.dart';
import '../../theme/app_palette.dart';
import '../ui/cards.dart';
import '../ui/paper_button.dart';
import 'companion_card.dart' show AnswerChip;
import 'floating_life.dart';
import 'floating_pictures.dart';
import 'floating_questions.dart' show updateFloatingAsks;

/// Settings: the coach over other apps. Off until turned on here and allowed
/// in the phone's settings.
class FloatingCoachRow extends ConsumerStatefulWidget {
  const FloatingCoachRow({super.key});

  @override
  ConsumerState<FloatingCoachRow> createState() => _FloatingCoachRowState();
}

class _FloatingCoachRowState extends ConsumerState<FloatingCoachRow> with WidgetsBindingObserver {
  bool _on = false;
  bool _refused = false; // came back without it being allowed

  /// Sent to the phone's settings and not allowed yet. Kept, as the phone may
  /// close the app while the user is there.
  static bool get _asked => Hive.box('settings').get('floatingAsked') == true;
  static set _asked(bool v) => v ? Hive.box('settings').put('floatingAsked', true) : Hive.box('settings').delete('floatingAsked');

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
      if (await FloatingCoach.allowed()) return _turnOn();
      if (mounted) setState(() => _refused = true);
    }
    final on = await FloatingCoach.isOn();
    if (mounted && on != _on) setState(() => _on = on);
  }

  Future<void> _turnOn() async {
    _asked = false;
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
    await _askPhone();
  }

  /// What it does by itself: how much of it, and after how long on the phone it says so.
  List<Widget> _life(AppLocalizations l10n, AppPalette p) {
    final life = FloatingLifePrefs.load();
    void put(FloatingLifePrefs next) {
      next.save();
      setState(() {});
      updateFloatingCoach(ref);
    }

    Widget line(String key) => Padding(padding: const EdgeInsets.only(top: 6), child: Text(l10n.get(key), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.45)));
    return [
      const SizedBox(height: 12),
      Text(l10n.get('lifeHow'), style: context.text.titleSmall),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 8, children: [
        for (final lives in Liveliness.values)
          AnswerChip(
            emoji: switch (lives) { Liveliness.lively => '🌳', Liveliness.calm => '🌿', Liveliness.still => '🌱' },
            label: l10n.get('life_${lives.name}'),
            selected: life.lives == lives,
            ink: p.ink,
            onTap: () => put(FloatingLifePrefs(lives: lives, after: life.after)),
          ),
      ]),
      line('life_${life.lives.name}_line'),
      if (life.lives != Liveliness.still) ...[
        const SizedBox(height: 14),
        Text(l10n.get('lifeAfter'), style: context.text.titleSmall),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final after in const [...phoneTimes, 0])
            AnswerChip(
              emoji: after == 0 ? '🌙' : '⏰',
              label: after == 0 ? l10n.get('lifeNever') : '$after',
              selected: life.after == after,
              ink: p.ink,
              onTap: () => put(FloatingLifePrefs(lives: life.lives, after: after)),
            ),
        ]),
        line('lifeAfterLine'),
      ],
      const SizedBox(height: 12),
    ];
  }

  Future<void> _askPhone() {
    _asked = true;
    return FloatingCoach.askPermission();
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
        if (_on && ref.watch(companionPrefsProvider).asks)
          CheckRow(
            label: l10n.get('floatWordless'),
            subtitle: l10n.get('floatWordlessSub'),
            color: p.pen,
            checked: Hive.box('settings').get('floatingWordless') == true,
            onTap: () {
              final box = Hive.box('settings');
              box.put('floatingWordless', box.get('floatingWordless') != true);
              setState(() {});
              updateFloatingAsks(ref);
            },
          ),
        if (_on) ..._life(l10n, p),
        if (_on && (ref.watch(prayerRestProvider)?.covers(DateTime.now()) ?? false))
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaperButton(
              label: l10n.get('restEnd'),
              onTap: () async {
                await FloatingCoach.endRest();
                await ref.read(prayerRestProvider.notifier).look();
              },
            ),
          ),
        if (_refused && !_on)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.get('floatBlocked'), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
              for (var i = 1; i <= 4; i++)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text('$i. ${l10n.get('floatStep$i')}', style: context.text.bodyMedium?.copyWith(height: 1.5)),
                ),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                PaperButton(label: l10n.get('floatAppInfo'), filled: true, onTap: FloatingCoach.openAppInfo),
                PaperButton(label: l10n.get('floatRetry'), onTap: _askPhone),
              ]),
              const SizedBox(height: 8),
              Text(l10n.get('floatNoMenu'), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
            ]),
          ),
      ],
    );
  }
}
