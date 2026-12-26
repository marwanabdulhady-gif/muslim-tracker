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
import '../illustrations/base.dart';
import '../illustrations/pack_icons.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/paper_button.dart';
import '../ui/quote_card.dart';
import '../ui/undo.dart';

const careColor = Color(0xFFA8558F);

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
          padding: const EdgeInsets.only(top: 22, bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(l10n.get(key), style: context.text.titleLarge?.copyWith(color: careColor, fontWeight: FontWeight.w700)),
            Text(l10n.get(line), style: context.text.titleSmall?.copyWith(color: p.muted, height: 1.4)),
          ]),
        );

    Widget tiles(Iterable<(Enum, String, String)> items) => LayoutBuilder(builder: (context, box) {
          final w = (box.maxWidth - 10) / 2;
          return Wrap(spacing: 10, runSpacing: 10, children: [
            for (final (i, (what, emoji, label)) in items.indexed)
              SizedBox(
                width: w,
                child: CheckTile(
                  label: l10n.get(label),
                  emoji: emoji,
                  color: careColor,
                  seed: i + 3,
                  checked: care.has(day, what),
                  onTap: () => n().toggle(day, what),
                ),
              ),
          ]);
        });

    return SectionCard(
      index: index,
      title: l10n.get('careTitle'),
      illustration: Illustration(painter: creamPainter, color: careColor, size: 92, done: care.has(day, CareFor.me)),
      color: careColor,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        QuoteCard(bodyRight, color: careColor, lang: lang),
        heading('careToday', 'careTodayLine'),
        tiles([
          (CareTick.morning, '☀', 'careMorning'),
          if (!skinHabit) (CareTick.evening, '🌙', 'careEvening'),
          (CareTick.treat, '💞', 'careTreat'),
          (CareTick.rest, '😴', 'careRest'),
        ]),
        heading('careRounds', 'careRoundsLine'),
        for (final r in CareRound.values)
          _Round(
            label: l10n.get('care_${r.name}'),
            line: switch (daysSince(care.last[r], now)) {
              null => l10n.get('careNever'),
              final d when roundDue(r, care.last[r], now) => l10n.fmt('careDue', {'ago': agoWords(d, lang)}),
              final d => l10n.fmt('careLast', {'ago': agoWords(d, lang)}),
            },
            due: roundDue(r, care.last[r], now),
            today: daysSince(care.last[r], now) == 0,
            button: l10n.get('careDid'),
            onDid: () {
              PaperSounds.play(PaperSound.check);
              final back = n().did(r, now);
              offerUndo(ScaffoldMessenger.of(context), l10n, l10n.fmt('careWritten', {'what': l10n.get('care_${r.name}')}), back);
            },
          ),
        heading('careWho', 'careWhoLine'),
        tiles([
          for (final a in areas)
            (
              a,
              switch (a) { CareFor.me => '🤍', CareFor.home => '🏡', CareFor.husband => '💞', CareFor.kids => '🎨', CareFor.work => '💼' },
              'careFor_${a.name}'
            ),
        ]),
        const SizedBox(height: 10),
        Text(
          l10n.get(given == 0 ? 'careNone' : (given == 1 ? 'careOne' : 'careSome')),
          textAlign: TextAlign.center,
          style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.4),
        ),
        const SizedBox(height: 6),
        CheckRow(label: l10n.get('careHasKids'), color: careColor, checked: care.kids, onTap: () => n().kids(!care.kids)),
        CheckRow(label: l10n.get('careHasWork'), color: careColor, checked: care.work, onTap: () => n().work(!care.work)),
        const SizedBox(height: 16),
        Text('🔒 ${l10n.get('usPrivate')}', textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
      ]),
    );
  }
}

/// One treatment: what it is, when it was last done, and a button for today.
class _Round extends StatelessWidget {
  final String label, line, button;
  final bool due, today;
  final VoidCallback onDid;
  const _Round({required this.label, required this.line, required this.button, required this.due, required this.today, required this.onDid});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: p.ruled))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: context.text.titleMedium?.copyWith(color: p.ink)),
            Text(line, style: context.text.titleSmall?.copyWith(color: due ? careColor : p.muted)),
          ]),
        ),
        const SizedBox(width: 8),
        if (today)
          const Padding(padding: EdgeInsetsDirectional.only(end: 18), child: SketchCheckbox(checked: true, color: careColor, boxColor: careColor, size: 26))
        else
          PaperButton(label: button, color: careColor, filled: due, onTap: onDid),
      ]),
    );
  }
}
