import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/coach_look.dart';
import '../../logic/dialect_profile.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart';
import '../illustrations/base.dart';
import '../illustrations/coach.dart';
import '../illustrations/coach_scenes.dart';
import '../illustrations/figures.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// The dialects in the order they are offered: Egyptian, the city's own, the rest.
List<Dialect> dialectsFor(Dialect ofCity) => {Dialect.egyptian, ofCity, ...Dialect.values}.toList();

/// Picking how the coach speaks, with the coach saying a line in it.
class CoachDialectPicker extends ConsumerWidget {
  /// The coach large, above its words: for a page of its own.
  final bool big;
  const CoachDialectPicker({super.key, this.big = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final current = ref.watch(coachDialectProvider);
    final her = ref.watch(speaksToHerProvider);

    final said = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: p.highlighter,
        borderRadius: BorderRadiusDirectional.only(
          topStart: Radius.circular(big ? 18 : 4),
          topEnd: const Radius.circular(18),
          bottomEnd: const Radius.circular(18),
          bottomStart: const Radius.circular(18),
        ),
      ),
      child: Text(
        DialectProfile.of(current).moodAsk('ar', short: true, her: her),
        style: context.text.titleLarge?.copyWith(color: p.ink),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (big) ...[
          const Center(child: CoachPicture(CoachScene.hello, size: 180)),
          const SizedBox(height: 8),
          Center(child: said),
        ] else
          Row(children: [const CoachPicture(CoachScene.hello, size: 104), const SizedBox(width: 8), Expanded(child: said)]),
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

/// The five people the coach can be, each in clothes from home.
class CoachPeoplePicker extends ConsumerWidget {
  const CoachPeoplePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final her = ref.watch(speaksToHerProvider);
    final look = ref.watch(coachLookProvider);

    return LayoutBuilder(
      builder: (context, box) => Wrap(
        spacing: 10,
        runSpacing: 10,
        children: [
          for (var i = 0; i < CoachLook.people; i++)
            SizedBox(
              width: (box.maxWidth - 20) / 3 - 0.01,
              child: Semantics(
                button: true,
                selected: i == look.person,
                label: l10n.get('lookPerson$i', her: her),
                child: TapScale(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(coachLookProvider.notifier).set(look.copyWith(person: i, head: -1, headColor: -1, clothes: -1, skin: -1));
                  },
                  child: SketchBorder(
                    color: i == look.person ? p.pen : p.border,
                    width: i == look.person ? 2.4 : 1.2,
                    seed: 30 + i,
                    fill: i == look.person ? p.highlighter : p.card,
                    padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                    child: ExcludeSemantics(
                      child: Column(children: [
                        // still, so that only the coach above moves
                        TickerMode(
                          enabled: false,
                          child: Illustration(
                            painter: coachPainter(her ? FigureStyle.woman : FigureStyle.man,
                                look: look.copyWith(person: i, head: -1, headColor: -1, clothes: -1, skin: -1), close: true),
                            color: p.pen,
                            size: 76,
                          ),
                        ),
                        Text(l10n.get('lookPerson$i', her: her),
                            textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.ink)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
