import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/hide_numbers_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';

/// «من غير أرقام» toggle — see hide_numbers_provider.dart.
class HideNumbersCard extends ConsumerWidget {
  const HideNumbersCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final on = ref.watch(hideNumbersProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(l10n.get('hideNumbersSwitch'),
                  style: context.text.titleMedium?.copyWith(color: p.ink)),
            ),
            Switch(
              value: on,
              activeThumbColor: p.accent,
              onChanged: (v) => ref.read(hideNumbersProvider.notifier).set(v),
            ),
          ],
        ),
        const SizedBox(height: AppSpace.sm),
        Text(l10n.get('hideNumbersNote'),
            style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
      ],
    );
  }
}
