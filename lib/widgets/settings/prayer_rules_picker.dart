import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/prayer_settings.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../ui/inputs.dart';

/// The two things that differ between mosques in one city: when Asr begins,
/// and the method behind Fajr and Isha.
class PrayerRulesPicker extends ConsumerWidget {
  const PrayerRulesPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final rules = ref.watch(prayerRulesProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.get('asrAsk'), style: context.text.titleMedium),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          children: [
            for (final s in AsrSchool.values)
              ChoiceChip(
                label: Text(l10n.get(s == AsrSchool.hanafi ? 'asrHanafi' : 'asrMajority')),
                selected: rules.school == s,
                selectedColor: p.highlighter,
                onSelected: (_) => ref.read(prayerRulesProvider.notifier).setSchool(s),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          l10n.get('asrNote', her: ref.watch(speaksToHerProvider)),
          style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4),
        ),
        const SizedBox(height: 14),
        PickerField(
          label: l10n.get('timesMethod'),
          value: l10n.get('tm_${rules.method.name}'),
          icon: Icons.schedule_rounded,
          onTap: () => showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            builder: (_) => const _MethodSheet(),
          ),
        ),
      ],
    );
  }
}

class _MethodSheet extends ConsumerWidget {
  const _MethodSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final method = ref.watch(prayerRulesProvider).method;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.get('timesMethod'), style: context.text.titleLarge),
            const SizedBox(height: 8),
            for (final m in TimesMethod.values)
              Semantics(
                selected: m == method,
                button: true,
                child: InkWell(
                  onTap: () {
                    ref.read(prayerRulesProvider.notifier).setMethod(m);
                    Navigator.pop(context);
                  },
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: AlignmentDirectional.centerStart,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    color: m == method ? p.highlighter : null,
                    child: Text(l10n.get('tm_${m.name}'), style: context.text.titleMedium),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
