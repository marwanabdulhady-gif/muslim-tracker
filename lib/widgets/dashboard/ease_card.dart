import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart';
import '../../screens/reset_screen.dart' show ResetDoors;
import '../ui/cards.dart';
import 'light_day_view.dart' show LightDayDoor;

const easeColor = Color(0xFF4F7F95);

/// The room's seat, for a heavy day or a hot head: two ways to let go a little.
class EaseCard extends ConsumerWidget {
  final int index;
  const EaseCard({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) => SectionCard(
        index: index,
        title: AppLocalizations.of(context).get('easeTitle', her: ref.watch(speaksToHerProvider)),
        emoji: '☁️',
        color: easeColor,
        child: const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [LightDayDoor(), SizedBox(height: 18), ResetDoors()]),
        ),
      );
}
