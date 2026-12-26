import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/prayer_anchors.dart';
import '../../providers/prayer_anchor_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';

/// A gentle, optional routine anchored to each obligatory prayer.
///
/// This card records a preference only. It does not infer prayer times, score
/// a person's devotion, or claim that a routine changes biology or emotion.
class PrayerAnchorCard extends ConsumerWidget {
  const PrayerAnchorCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final selected = ref.watch(prayerAnchorProvider);
    final choose = ref.read(prayerAnchorProvider.notifier);

    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(horizontal: AppSpace.gutter),
      child: SectionCard(
        title: l10n.get('prayerAnchorTitle'),
        subtitle: l10n.get('prayerAnchorHint'),
        emoji: '🤲',
        color: p.pen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final spec in prayerAnchorSpecs) ...[
              // JournalNote paints a DecoratedBox behind this card. Give each
              // ListTile its own transparent Material so Flutter can paint the
              // tile's ink splash instead of reporting a hidden-background
              // assertion on newer Flutter versions.
              Material(
                type: MaterialType.transparency,
                child: ExpansionTile(
                  key: ValueKey('prayer_anchor_${spec.prayerKey}'),
                  tilePadding: EdgeInsets.zero,
                  childrenPadding: const EdgeInsetsDirectional.only(bottom: 12),
                  title: Text(
                    l10n.get(spec.prayerKey),
                    style: context.text.titleMedium?.copyWith(color: p.ink),
                  ),
                  subtitle: Text(
                    l10n.get(prayerRoutineFor(spec.prayerKey, selected[spec.prayerKey])!.labelKey),
                    style: context.text.bodySmall?.copyWith(color: p.muted),
                  ),
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final routine in spec.routines)
                            _AnchorOption(
                              label: l10n.get(routine.labelKey),
                              selected: selected[spec.prayerKey] == routine.id,
                              seed: spec.routines.indexOf(routine) + spec.prayerKey.length,
                              onTap: () => choose.selectRoutine(spec.prayerKey, routine.id),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      l10n.get(prayerRoutineFor(spec.prayerKey, selected[spec.prayerKey])!.actionKey),
                      style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35),
                    ),
                  ],
                ),
              ),
              if (spec != prayerAnchorSpecs.last) Divider(color: p.ruled, height: 1),
            ],
          ],
        ),
      ),
    );
  }
}

class _AnchorOption extends StatelessWidget {
  final String label;
  final bool selected;
  final int seed;
  final VoidCallback onTap;

  const _AnchorOption({
    required this.label,
    required this.selected,
    required this.seed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = selected ? p.pen : p.muted;
    return TapScale(
      onTap: onTap,
      child: SketchBorder(
        color: color,
        width: selected ? 2 : 1.3,
        seed: seed,
        fill: selected ? p.highlighter : Colors.transparent,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        child: Text(
          label,
          style: context.text.labelLarge?.copyWith(color: color, fontWeight: selected ? FontWeight.w800 : FontWeight.w500),
        ),
      ),
    );
  }
}
