import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/dialect_profile.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart';
import '../illustrations/coach_scenes.dart';

/// The dialects in the order they are offered: Egyptian, the city's own, the rest.
List<Dialect> dialectsFor(Dialect ofCity) => {Dialect.egyptian, ofCity, ...Dialect.values}.toList();

/// Picking how the coach speaks, with the coach saying a line in it.
class CoachDialectPicker extends ConsumerWidget {
  const CoachDialectPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final current = ref.watch(coachDialectProvider);
    final her = ref.watch(speaksToHerProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          const CoachPicture(CoachScene.hello, size: 104),
          const SizedBox(width: 8),
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: p.highlighter,
                borderRadius: const BorderRadiusDirectional.only(
                  topStart: Radius.circular(18),
                  topEnd: Radius.circular(18),
                  bottomEnd: Radius.circular(18),
                  bottomStart: Radius.circular(4),
                ),
              ),
              child: Text(
                DialectProfile.of(current).moodAsk('ar', short: true, her: her),
                style: context.text.titleLarge?.copyWith(color: p.ink),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final d in dialectsFor(DialectProfile.fromCity(ref.watch(cityProvider)).dialect))
              ChoiceChip(
                label: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(DialectProfile.of(d).label('ar'))),
                selected: d == current,
                onSelected: (_) {
                  HapticFeedback.selectionClick();
                  ref.read(coachDialectProvider.notifier).set(d);
                },
                selectedColor: p.highlighter,
                labelStyle: context.text.labelMedium?.copyWith(
                  color: d == current ? p.pen : p.ink,
                  fontWeight: d == current ? FontWeight.w800 : FontWeight.w500,
                  fontSize: 15,
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Text(l10n.get('coachDialectNote'), style: context.text.bodySmall?.copyWith(color: p.muted)),
      ],
    );
  }
}
