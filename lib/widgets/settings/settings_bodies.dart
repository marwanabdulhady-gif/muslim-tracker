import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/seasonal_resolver.dart';
import '../../providers/reward_term_provider.dart';
import '../../providers/seasonal_provider.dart';
import '../../providers/text_scale_provider.dart';
import '../../theme/app_palette.dart';
import '../../widgets/onboarding/persona_picker.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';
import '../ui/motion.dart';

/// Settings section bodies, split out of settings_screen.dart
/// (mattpocock_engineering: deep modules, smaller surfaces to break).
class SettingsTitle extends StatelessWidget {
  final String text;
  const SettingsTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutter, 24, AppSpace.page, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(title: text, bottomGap: 0),
        ],
      ),
    );
  }
}

/// Option drawn as a box on paper; the chosen one is circled and highlighted.
class SettingsChoice extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final int seed;
  final VoidCallback onTap;

  const SettingsChoice({
    super.key,
    required this.emoji,
    required this.label,
    required this.selected,
    required this.seed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: TapScale(
        onTap: onTap,
        child: AnimatedRotation(
          turns: selected ? -0.008 : 0,
          duration: AppMotion.medium,
          child: SketchBorder(
            color: selected ? p.pen : p.border,
            width: selected ? 2.4 : 1.3,
            seed: seed,
            fill: selected ? p.highlighter : null,
            padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
            child: Column(
              children: [
                AnimatedScale(
                  scale: selected ? 1.2 : 1,
                  duration: AppMotion.slow,
                  curve: Curves.elasticOut,
                  child: ExcludeSemantics(child: EmojiGlyph(emoji, size: (28) * 1.1)),
                ),
                const SizedBox(height: 4),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: context.text.titleSmall?.copyWith(
                    color: selected ? p.pen : p.ink,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SeasonalSettingsBody extends ConsumerWidget {
  const SeasonalSettingsBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final mode = ref.watch(seasonalModeProvider);
    final pinned = ref.watch(seasonalPinnedProvider);
    final offset = ref.watch(hijriOffsetProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            for (final m in SeasonalMode.values) ...[
              Expanded(
                child: SettingsChoice(
                  emoji: switch (m) {
                    SeasonalMode.automatic => '☾',
                    SeasonalMode.pinned => '📌',
                    SeasonalMode.off => '○',
                  },
                  label: l10n.get(switch (m) {
                    SeasonalMode.automatic => 'seasonAuto',
                    SeasonalMode.pinned => 'seasonPinned',
                    SeasonalMode.off => 'seasonOff',
                  }),
                  selected: mode == m,
                  seed: 30 + m.index,
                  onTap: () => ref.read(seasonalModeProvider.notifier).set(m),
                ),
              ),
              if (m != SeasonalMode.values.last) const SizedBox(width: 8),
            ],
          ],
        ),
        if (mode == SeasonalMode.pinned) ...[
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final e in SeasonalEvent.values.where((x) => x != SeasonalEvent.none))
                ChoiceChip(
                  label: Text(l10n.get(switch (e) {
                    SeasonalEvent.ramadan => 'seasonRamadan',
                    SeasonalEvent.lastTenNights => 'seasonLastTen',
                    SeasonalEvent.eidFitr => 'seasonEidFitr',
                    SeasonalEvent.dhulHijjah => 'seasonDhulHijjah',
                    SeasonalEvent.eidAdha => 'seasonEidAdha',
                    SeasonalEvent.muharram => 'seasonMuharram',
                    SeasonalEvent.israMiraj => 'seasonIsraMiraj',
                    SeasonalEvent.none => 'seasonAuto',
                  })),
                  selected: pinned == e,
                  onSelected: (_) => ref.read(seasonalPinnedProvider.notifier).set(e),
                  selectedColor: p.highlighter,
                  labelStyle: context.text.labelMedium?.copyWith(
                    color: pinned == e ? p.pen : p.ink,
                    fontWeight: pinned == e ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
            ],
          ),
        ],
        if (mode == SeasonalMode.automatic) ...[
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  l10n.get('hijriOffset'),
                  style: context.text.titleSmall?.copyWith(color: p.ink),
                ),
              ),
              IconButton(
                tooltip: l10n.get('hijriLess'),
                onPressed: offset > -2 ? () => ref.read(hijriOffsetProvider.notifier).set(offset - 1) : null,
                icon: const Doodle(Icons.remove_circle_outline),
                color: p.pen,
              ),
              Text(
                offset > 0 ? '+$offset' : '$offset',
                style: context.text.titleMedium?.copyWith(color: p.pen, fontWeight: FontWeight.w800),
              ),
              IconButton(
                tooltip: l10n.get('hijriMore'),
                onPressed: offset < 2 ? () => ref.read(hijriOffsetProvider.notifier).set(offset + 1) : null,
                icon: const Doodle(Icons.add_circle_outline),
                color: p.pen,
              ),
            ],
          ),
        ],
      ],
    );
  }
}

class RewardTermSettingsBody extends ConsumerWidget {
  const RewardTermSettingsBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final current = ref.watch(rewardTermProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final term in RewardTerm.values)
              // Big enough for older / non-technical thumbs (≥48dp height).
              ChoiceChip(
                label: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(l10n.get(term.l10nKey)),
                ),
                selected: current == term,
                onSelected: (_) => ref.read(rewardTermProvider.notifier).set(term),
                // Say which words name a reward from Allah, so choosing one is
                // an informed choice rather than a guess. The note below already
                // says reward is with Allah alone; this puts it next to the word.
                tooltip: term.namesARewardFromAllah ? l10n.get('termRewardWarn') : null,
                selectedColor: p.highlighter,
                labelStyle: context.text.labelMedium?.copyWith(
                  color: current == term ? p.pen : p.ink,
                  fontWeight: current == term ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 15,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          l10n.get('rewardTermNote'),
          style: context.text.bodySmall?.copyWith(color: p.muted),
        ),
      ],
    );
  }
}

/// Grandmother test: four big tap targets for text size — no slider, no jargon.
class TextSizeSettingsBody extends ConsumerWidget {
  const TextSizeSettingsBody({super.key});

  static const _steps = <(double, String)>[
    (1.0, 'textSizeNormal'),
    (1.15, 'textSizeLarger'),
    (1.3, 'textSizeLargest'),
    (1.5, 'textSizeHuge'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final current = ref.watch(textScaleProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (scale, key) in _steps)
              ChoiceChip(
                label: Padding(
                  // ≥48dp tall with label — older thumbs, gloves, shaky hands.
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  child: Text(
                    l10n.get(key),
                    style: TextStyle(fontSize: 14 + (scale - 1.0) * 20),
                  ),
                ),
                selected: (current - scale).abs() < 0.01,
                onSelected: (_) => ref.read(textScaleProvider.notifier).set(scale),
                selectedColor: p.highlighter,
                labelStyle: context.text.labelMedium?.copyWith(
                  color: current == scale ? p.pen : p.ink,
                  fontWeight: current == scale ? FontWeight.w800 : FontWeight.w500,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          l10n.get('textSizeNote'),
          style: context.text.bodySmall?.copyWith(color: p.muted),
        ),
      ],
    );
  }
}



/// The coach-persona settings: the same two questions she saw on the first run,
/// plus the kunya, which lives here rather than in onboarding because it is the
/// only part that needs a keyboard.
class CoachPersonaSettingsBody extends ConsumerWidget {
  const CoachPersonaSettingsBody({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        CoachPersonaPicker(inSettings: true),
        SizedBox(height: 22),
        KunyaField(),
      ],
    );
  }
}


/// Marks a settings entry that is not a [SectionCard] with search keywords
/// (both languages) so Settings search can find it too.
