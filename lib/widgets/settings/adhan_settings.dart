import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/adhan_plan.dart';
import '../../providers/adhan_provider.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../services/adhan.dart';
import '../../services/notification_service.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ui/cards.dart';

/// The adhan's switch and, once on, its file, prayers and volume. Nothing is
/// shown on a phone that can't do it.
class AdhanSettings extends ConsumerStatefulWidget {
  const AdhanSettings({super.key});

  @override
  ConsumerState<AdhanSettings> createState() => _AdhanSettingsState();
}

class _AdhanSettingsState extends ConsumerState<AdhanSettings> {
  late final AppLifecycleListener _life;
  bool _onTime = true;
  String _maker = '';

  @override
  void initState() {
    super.initState();
    _life = AppLifecycleListener(onResume: _look, onPause: Adhan.endListen);
    _look();
  }

  /// The permission is given on the phone's own page, so look again on return.
  Future<void> _look() async {
    final onTime = await Adhan.canBeOnTime(), maker = await Adhan.maker();
    if (mounted) setState(() {
        _onTime = onTime;
        _maker = maker;
      });
  }

  @override
  void dispose() {
    _life.dispose();
    Adhan.endListen();
    super.dispose();
  }

  void _set(AdhanPrefs next) {
    Adhan.endListen();
    ref.read(adhanPrefsProvider.notifier).set(next);
  }

  void _say(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _toggle() async {
    final prefs = ref.read(adhanPrefsProvider);
    if (!prefs.ready && !await NotificationService.requestPermission()) {
      if (mounted) _say(AppLocalizations.of(context).get('notifDenied'));
      return;
    }
    if (!mounted) return;
    // Nothing to call with yet: the file comes first, and turns it on.
    if (prefs.file == null) {
      _say(AppLocalizations.of(context).get('adhanFileAsk', her: ref.read(speaksToHerProvider)));
      return _pick(fajr: false);
    }
    _set(prefs.copyWith(on: !prefs.on));
  }

  Future<void> _pick({required bool fajr}) async {
    await Adhan.endListen();
    try {
      final name = await Adhan.pick(fajr: fajr);
      if (name == null || !mounted) return;
      final prefs = ref.read(adhanPrefsProvider);
      _set(fajr ? prefs.copyWith(fajrFile: name) : prefs.copyWith(on: true, file: name));
    } on PlatformException {
      if (mounted) _say(AppLocalizations.of(context).get('adhanOwnBad', her: ref.read(speaksToHerProvider)));
    }
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: Adhan.works,
        builder: (context, works, _) => works ? _body(context) : const SizedBox.shrink(),
      );

  Widget _body(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final her = ref.watch(speaksToHerProvider), lang = ref.watch(localeProvider).languageCode;
    final prefs = ref.watch(adhanPrefsProvider);
    String say(String key) => l10n.get(key, her: her);
    final small = context.text.labelMedium?.copyWith(color: p.muted, height: 1.4);

    Widget chips(String title, List<Widget> children) => Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [Text(title, style: context.text.titleMedium), const SizedBox(height: 4), Wrap(spacing: 8, children: children)],
          ),
        );

    Widget listen(String prayer, String label) {
      final file = prefs.slotFor(prayer);
      return ValueListenableBuilder(
        valueListenable: Adhan.listening,
        builder: (context, now, _) => TextButton.icon(
          onPressed: () => now == file ? Adhan.endListen() : Adhan.listen(file, prefs.volume),
          icon: Icon(now == file ? Icons.stop_rounded : Icons.play_arrow_rounded),
          label: Text('${say(now == file ? 'adhanEndListen' : 'adhanListen')} · $label'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CheckRow(
          emoji: '🔔',
          label: l10n.get('adhan'),
          subtitle: l10n.get('adhanSub'),
          color: CategoryColors.prayer,
          checked: prefs.ready,
          onTap: _toggle,
        ),
        if (prefs.ready)
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!_onTime) ...[
                  Text(say('adhanOnTimeAsk'), style: context.text.bodyMedium),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: FilledButton(onPressed: Adhan.askOnTime, child: Text(say('adhanOnTimeGo'))),
                  ),
                ],
                chips(l10n.get('adhanWhich'), [
                  for (final k in adhanPrayers)
                    FilterChip(
                      label: Text(l10n.get(k)),
                      selected: prefs.prayers.contains(k),
                      selectedColor: p.highlighter,
                      onSelected: (on) => _set(prefs.copyWith(prayers: on ? {...prefs.prayers, k} : ({...prefs.prayers}..remove(k)))),
                    ),
                ]),
                const SizedBox(height: 6),
                _FileRow(label: l10n.get('adhanFile'), value: prefs.file!, onTap: () => _pick(fajr: false)),
                _FileRow(label: l10n.get('adhanOwnFajr'), value: prefs.fajrFile ?? l10n.get('adhanOwnFajrSub'), onTap: () => _pick(fajr: true)),
                Wrap(children: [listen('dhuhr', l10n.get('adhanFile')), if (prefs.fajrFile != null) listen('fajr', l10n.get('fajr'))]),
                chips(l10n.get('adhanVolume'), [
                  for (final v in AdhanVolume.values)
                    ChoiceChip(
                      label: Text(l10n.get('adhanVolume_${v.name}')),
                      selected: prefs.volume == v,
                      selectedColor: p.highlighter,
                      onSelected: (_) => _set(prefs.copyWith(volume: v)),
                    ),
                ]),
                CheckRow(
                  label: l10n.get('adhanEvenSilent'),
                  subtitle: l10n.get('adhanEvenSilentSub'),
                  color: CategoryColors.prayer,
                  checked: prefs.evenSilent,
                  onTap: () => _set(prefs.copyWith(evenSilent: !prefs.evenSilent)),
                ),
                const SizedBox(height: 4),
                Text(say('adhanHow'), style: context.text.bodyMedium),
                const SizedBox(height: 8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await Adhan.tryInAMinute(prefs, lang);
                      if (mounted) _say(say('adhanTried'));
                    },
                    icon: const Icon(Icons.alarm_rounded),
                    label: Text(say('adhanTry')),
                  ),
                ),
                Text(say('adhanTrySub'), style: small),
                if (_maker == 'honor' || _maker == 'huawei') ...[const SizedBox(height: 8), Text(say('adhanHonor'), style: context.text.bodyMedium)],
              ],
            ),
          ),
      ],
    );
  }
}

class _FileRow extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  const _FileRow({required this.label, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) => ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.audio_file_outlined),
        title: Text(label),
        subtitle: Text(value, maxLines: 3, overflow: TextOverflow.ellipsis),
        onTap: onTap,
      );
}
