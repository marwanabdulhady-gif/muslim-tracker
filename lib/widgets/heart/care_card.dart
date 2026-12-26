import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/gentle_words.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../logic/self_care.dart';
import '../../providers/app_providers.dart';
import '../../providers/care_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/us_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../companion/coach_moment.dart';
import '../illustrations/base.dart';
import '../illustrations/care_icons.dart';
import '../illustrations/coach.dart' show CoachMood;
import '../illustrations/coach_scenes.dart';
import '../illustrations/habit_icons.dart';
import '../illustrations/pack_icons.dart' show creamPainter;
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import '../ui/quote_card.dart';
import '../ui/undo.dart';

const careColor = Color(0xFFA8558F);

/// What each thing looks like: its drawing and its own colour.
const _looks = <Enum, (IlloPainterFn, Color)>{
  CareTick.morning: (sunCreamPainter, Color(0xFFF0A23C)),
  CareTick.evening: (nightOilPainter, Color(0xFF6474BE)),
  CareTick.treat: (bathPainter, Color(0xFFE4779A)),
  CareTick.rest: (armchairPainter, Color(0xFF5FA08C)),
  CareRound.hands: (handCarePainter, Color(0xFFD95F86)),
  CareRound.feet: (footBathPainter, Color(0xFF4DA3BC)),
  CareRound.hair: (hairCarePainter, Color(0xFFC4873F)),
  CareRound.face: (faceMaskPainter, Color(0xFF7DA35F)),
  CareFor.me: (mirrorPainter, Color(0xFFD95F86)),
  CareFor.home: (homePainter, Color(0xFFCF6A5A)),
  CareFor.husband: (togetherPainter, Color(0xFFB4629E)),
  CareFor.kids: (teddyPainter, Color(0xFFE9A13B)),
  CareFor.work: (deskPainter, Color(0xFF5B86BD)),
};

/// A woman's own corner: small care for today, what comes round every few
/// weeks, and who had some of her day. Nothing in it is counted.
class CareCard extends ConsumerWidget {
  final int index;
  const CareCard({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final care = ref.watch(careProvider);
    CareNotifier n() => ref.read(careProvider.notifier); // read when tapped: signing in makes a new one
    final day = dayKey(ref.watch(currentDateProvider));
    final now = ref.watch(timeProvider);
    final skinHabit = ref.watch(habitsProvider).contains('habit:skin'); // already asked for, in the evening
    final married = ref.watch(usProvider.select((u) => u.on));

    final areas = [
      CareFor.me,
      CareFor.home,
      if (married) CareFor.husband,
      if (care.kids) CareFor.kids,
      if (care.work) CareFor.work,
    ];
    final given = areas.where((a) => care.has(day, a)).length;

    Widget heading(String key, String line) => Padding(
          padding: const EdgeInsets.only(top: 30, bottom: 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.get(key), style: bigTitle(context, size: 23)),
            Text(l10n.get(line), style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.4)),
          ]),
        );

    /// Cards two by two, each pair as tall as the taller one.
    Widget pairs(List<Widget> cards) => Column(children: [
          for (var i = 0; i < cards.length; i += 2)
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12),
              child: IntrinsicHeight(
                child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Expanded(child: cards[i]),
                  const SizedBox(width: 12),
                  Expanded(child: i + 1 < cards.length ? cards[i + 1] : const SizedBox()),
                ]),
              ),
            ),
        ]);

    Widget tick(Enum what, String label) => _Picture(
          what: what,
          label: l10n.get(label),
          on: care.has(day, what),
          onTap: () {
            if (!care.has(day, what)) PaperSounds.play(PaperSound.check);
            n().toggle(day, what);
          },
        );

    Widget round(CareRound r) {
      final days = daysSince(care.last[r], now), due = roundDue(r, care.last[r], now);
      void did() {
        PaperSounds.play(PaperSound.check);
        final back = n().did(r, now);
        offerUndo(ScaffoldMessenger.of(context), l10n, l10n.fmt('careWritten', {'what': l10n.get('care_${r.name}')}), back);
      }

      return _Picture(
        what: r,
        label: l10n.get('care_${r.name}'),
        line: days == null ? l10n.get('careNever') : l10n.fmt('careLast', {'ago': agoWords(days, lang)}),
        on: days == 0,
        onTap: days == 0 ? null : did,
        button: days == 0 ? null : l10n.get('careDid'),
        due: due,
      );
    }

    return SectionCard(
      index: index,
      title: l10n.get('careTitle'),
      illustration: const Illustration(painter: creamPainter, color: careColor, size: 64),
      color: careColor,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: CoachMoment(scene: CoachScene.hello, doing: CoachMood.flower, size: 200, title: l10n.get('careHello'), line: l10n.get('careTodayLine')),
        ),
        const SizedBox(height: 18),
        pairs([
          tick(CareTick.morning, 'careMorning'),
          if (!skinHabit) tick(CareTick.evening, 'careEvening'),
          tick(CareTick.treat, 'careTreat'),
          tick(CareTick.rest, 'careRest'),
        ]),
        const SizedBox(height: 22),
        QuoteCard(bodyRight, color: careColor, lang: lang),
        heading('careRounds', 'careRoundsLine'),
        pairs([for (final r in CareRound.values) round(r)]),
        heading('careWho', 'careWhoLine'),
        pairs([for (final a in areas) tick(a, 'careFor_${a.name}')]),
        const SizedBox(height: 14),
        Text(
          l10n.get(given == 0 ? 'careNone' : (given == 1 ? 'careOne' : 'careSome')),
          textAlign: TextAlign.center,
          style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.4),
        ),
        const SizedBox(height: 6),
        CheckRow(label: l10n.get('careHasKids'), color: careColor, checked: care.kids, onTap: () => n().kids(!care.kids)),
        CheckRow(label: l10n.get('careHasWork'), color: careColor, checked: care.work, onTap: () => n().work(!care.work)),
        const SizedBox(height: 16),
        Text(l10n.get('usPrivate'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
      ]),
    );
  }
}

/// One coloured card: a drawing, its name, and a tick once it's done.
class _Picture extends StatelessWidget {
  final Enum what;
  final String label;
  final String? line, button;
  final bool on, due;
  final VoidCallback? onTap;
  const _Picture({required this.what, required this.label, required this.on, required this.onTap, this.line, this.button, this.due = false});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (painter, color) = _looks[what]!;
    final card = SketchBorder(
      color: on || due ? color : color.withValues(alpha: 0.45),
      width: on || due ? 2.4 : 1.6,
      seed: label.length + what.index,
      fill: color.withValues(alpha: on ? 0.32 : 0.14),
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 12),
      child: Stack(children: [
        Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Illustration(painter: painter, color: color, size: 96, done: on, still: 0.3),
            const SizedBox(height: 8),
            Text(label, textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.25)),
            if (line != null) Text(line!, textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.35)),
            if (button != null) ...[const SizedBox(height: 8), ExcludeSemantics(child: PaperButton(label: button!, color: color, filled: due, onTap: onTap ?? () {}))],
          ]),
        ),
        if (on) PositionedDirectional(top: 0, end: 2, child: SketchCheckbox(checked: true, color: color, boxColor: color, size: 26)),
      ]),
    );
    return Semantics(
      button: onTap != null,
      checked: on,
      label: [label, if (line != null) line!].join('، '),
      excludeSemantics: true,
      onTap: onTap,
      child: onTap == null ? card : TapScale(onTap: onTap!, child: card),
    );
  }
}
