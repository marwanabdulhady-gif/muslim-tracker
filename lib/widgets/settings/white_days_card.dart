import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/white_days.dart';
import '../../theme/app_palette.dart';

/// «الأيام البيض» — when the next 13-15 Hijri falls, in one gentle line.
/// No streak, no guilt: a missed white day is just a day.
class WhiteDaysCard extends StatelessWidget {
  const WhiteDaysCard({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final days = WhiteDays.daysUntil(DateTime.now());
    return Row(
      children: [
        const Text('🌕', style: TextStyle(fontSize: 28)),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.get('whiteDaysTitle'),
                  style: context.text.titleMedium?.copyWith(color: p.ink)),
              const SizedBox(height: 2),
              Text(
                days == 0
                    ? l10n.get('whiteDaysToday')
                    : l10n.fmt('whiteDaysIn', {'days': '$days'}),
                style: context.text.bodyMedium
                    ?.copyWith(color: p.muted, height: 1.4),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
