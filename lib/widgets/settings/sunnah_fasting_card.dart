import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/sunnah_fasting.dart';
import '../../theme/app_palette.dart';

/// «صيام الاثنين والخميس» — one gentle line, like the white-days card.
/// No streak, no guilt: a missed Monday is just a Monday.
class SunnahFastingCard extends StatelessWidget {
  const SunnahFastingCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final now = DateTime.now();
    final days = SunnahFasting.daysUntil(now);
    return Row(
      children: [
        const Text('🌙', style: TextStyle(fontSize: 28)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.get('sunnahFastingTitle'),
                  style: context.text.titleMedium?.copyWith(color: p.ink)),
              const SizedBox(height: 2),
              Text(
                days == 0
                    ? l10n.get('sunnahFastingToday')
                    : l10n.fmt('sunnahFastingIn', {
                        'day': l10n.get(SunnahFasting.nextDayNameKey(now)),
                        'days': '$days',
                      }),
                style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
