import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/prayer_settings.dart';
import '../../providers/preferences_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/doodle_icons.dart';

/// The Asr school, in two taps, in plain words.
///
/// Asr is the only prayer whose time the four Sunni schools genuinely disagree
/// about, and this app had the answer hard-coded to `Madhab.shafi`. The Hanafi
/// time is **later** — by roughly 25 to 40 minutes on a summer afternoon — so
/// every Hanafi user was being told Asr had begun while, by their own school,
/// it had not. In an app whose entire purpose is prayer, that is the most
/// consequential thing that was wrong with it.
///
/// Three decisions this card is built on:
///
/// 1. **Nothing changes until she chooses.** The default is still `shafi`, the
///    times she already had are the times she keeps, and somebody who never
///    opens Settings is unaffected. The brief forbids discarding what works.
/// 2. **It is not guessed from her city.** The brief says a person's location
///    must never be taken to determine their identity, and it is right: there
///    are Hanafis in Casablanca and Shafi'is in Karachi.
/// 3. **It says what each choice does**, in one line, instead of assuming she
///    already knows what the words mean — and tells her to ask somebody she
///    trusts rather than guess from a screen, because this is a matter of
///    worship and this card is not a scholar.
class MadhabCard extends ConsumerWidget {
  const MadhabCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final current = ref.watch(madhabProvider);
    final city = ref.watch(cityProvider);
    final highLat = ref.watch(highLatitudeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final m in AsrMadhab.values) ...[
          _Choice(
            label: l10n.get(m.l10nKey),
            hint: l10n.get(m == AsrMadhab.hanafi ? 'madhabHanafiHint' : 'madhabShafiHint'),
            selected: current == m,
            onTap: () => ref.read(madhabProvider.notifier).set(m),
          ),
          const SizedBox(height: AppSpace.sm),
        ],
        const SizedBox(height: AppSpace.xs),
        Text(l10n.get('madhabNote'), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),

        // Shown only to people it can actually affect. A woman in Jeddah should
        // never be asked about high latitudes — for her it changes nothing, and
        // a setting that does nothing is one more thing to be confused by.
        if (highLatitudeMatters(city.lat)) ...[
          const SizedBox(height: AppSpace.xl),
          Text(l10n.get('highLatTitle'), style: context.text.titleMedium),
          const SizedBox(height: AppSpace.sm),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final h in HighLatitudeChoice.values)
                ChoiceChip(
                  label: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(l10n.get(h.l10nKey)),
                  ),
                  selected: highLat == h,
                  onSelected: (_) => ref.read(highLatitudeProvider.notifier).set(h),
                  selectedColor: p.highlighter,
                  labelStyle: context.text.labelMedium?.copyWith(
                    color: highLat == h ? p.pen : p.ink,
                    fontWeight: highLat == h ? FontWeight.w800 : FontWeight.w500,
                    fontSize: 15,
                  ),
                ),
            ],
          ),
          const SizedBox(height: AppSpace.sm),
          Text(l10n.get('highLatNote'), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.5)),
        ],
      ],
    );
  }
}

class _Choice extends StatelessWidget {
  final String label;
  final String hint;
  final bool selected;
  final VoidCallback onTap;

  const _Choice({required this.label, required this.hint, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final surface = selected ? p.highlighter : p.cardAlt;
    final ink = AppInk.on(surface);
    return Material(
      color: surface,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: Container(
          // ≥48dp: this is a decision, and the hand making it may not be steady.
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.md),
          child: Row(
            children: [
              Doodle(selected ? Icons.radio_button_checked : Icons.radio_button_unchecked, color: ink, size: 22),
              const SizedBox(width: AppSpace.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(label, style: context.text.titleMedium?.copyWith(color: ink)),
                    const SizedBox(height: 2),
                    Text(hint, style: context.text.bodySmall?.copyWith(color: ink.withValues(alpha: 0.85), height: 1.4)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
