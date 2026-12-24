import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/rukhsah_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/sketch.dart';

/// Private rukhsah toggle — women's tone guide + purification doc:
/// never a red streak screen; one elegant tap; local-only storage.
class RukhsahCard extends ConsumerWidget {
  const RukhsahCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final active = ref.watch(rukhsahProvider);
    return SketchBorder(
      color: active ? p.accent : p.border,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Text('🌙', style: TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.get('rukhsahTitle'), style: context.text.titleMedium),
                      Text(l10n.get('rukhsahSub'),
                          style: context.text.labelSmall?.copyWith(color: p.muted)),
                    ],
                  ),
                ),
                Switch(
                  value: active,
                  activeColor: p.accent,
                  onChanged: (_) => ref.read(rukhsahProvider.notifier).toggle(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              active ? l10n.get('rukhsahOn') : l10n.get('rukhsahOff'),
              style: context.text.labelMedium?.copyWith(color: active ? p.accent : p.muted),
            ),
            const SizedBox(height: 4),
            Text(l10n.get('rukhsahNote'),
                style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.3)),
          ],
        ),
      ),
    );
  }
}
