import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart';
import '../../providers/rukhsah_provider.dart';
import '../../theme/app_palette.dart';
import '../rest/rest_corner.dart';

/// Days of rest from prayer, for women: the switch, a guess at the next ones
/// if she wants it, and the fasts to make up. All of it stays on this phone.
class RukhsahCard extends ConsumerWidget {
  const RukhsahCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), p = context.palette, lang = l10n.locale.languageCode;
    final active = ref.watch(rukhsahProvider), rest = ref.watch(restDaysProvider), now = ref.watch(timeProvider);
    final keep = ref.read(restDaysProvider.notifier);
    final next = rest.next(now), small = context.text.labelMedium?.copyWith(color: p.muted, height: 1.35);
    String date(DateTime d) => DateFormat('d MMMM', lang).format(d);

    Future<void> tellStart() async {
      final day = await showDatePicker(context: context, initialDate: now, firstDate: DateTime(now.year, now.month, now.day - 60), lastDate: now);
      if (day != null) keep.put(ref.read(restDaysProvider).knowStart(day));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: p.accent,
        value: active,
        title: Text(l10n.get('rukhsahTitle'), style: context.text.titleMedium),
        subtitle: active && rest.open != null ? Text(l10n.fmt('restDay', {'n': rest.dayNumber(now)}), style: small) : null,
        onChanged: (v) => v ? startRest(context, ref) : endRest(context, ref),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeThumbColor: p.accent,
        value: rest.foresees,
        title: Text(l10n.get('restForesee'), style: context.text.titleMedium),
        subtitle: Text(l10n.get('restForeseeSub'), style: small),
        onChanged: (v) => keep.put(rest.foresee(v)),
      ),
      if (rest.foresees && !active)
        if (next == null)
          Align(alignment: AlignmentDirectional.centerStart, child: TextButton(onPressed: tellStart, child: Text(l10n.get('restForeseeNeeds'), style: context.text.titleSmall?.copyWith(color: p.pen))))
        else ...[
          Text(rest.daysToNext(now) == 0 ? l10n.get('restForeseeAny') : l10n.fmt('restForeseeAt', {'d': date(next)}), style: context.text.titleMedium?.copyWith(color: p.pen)),
          Text(l10n.get('restForeseeGuess'), style: small),
        ],
      const MakeUp(always: true),
      const SizedBox(height: 10),
      Text(l10n.get('rukhsahNote'), style: small),
    ]);
  }
}
