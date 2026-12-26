import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/prayer_settings.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';

/// Calculation-method override (roadmap 14), next to the madhab card.
///
/// The default is [CalculationMethodChoice.automatic] — the city's own
/// method, exactly as before this setting existed — so nobody's times move
/// until they choose. Chips mirror the high-latitude picker in
/// [MadhabCard] so the two prayer settings read as one family.
class CalculationMethodCard extends ConsumerWidget {
  const CalculationMethodCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final current = ref.watch(calculationMethodProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final c in CalculationMethodChoice.values)
              ChoiceChip(
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(l10n.get(c.l10nKey)),
                ),
                selected: current == c,
                onSelected: (_) => ref.read(calculationMethodProvider.notifier).set(c),
                selectedColor: p.highlighter,
                labelStyle: context.text.labelMedium?.copyWith(
                  color: current == c ? p.pen : p.ink,
                  fontWeight: current == c ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 15,
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        Text(l10n.get('calcMethodNote'),
            style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
      ],
    );
  }
}
