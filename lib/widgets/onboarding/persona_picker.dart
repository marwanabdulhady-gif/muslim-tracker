import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/coach_persona.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/coach_persona_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';

/// «تحب أكلمك إزاي؟» — who the coach is to her, and how they look.
///
/// Built to the letter of what the onboarding research says, because the
/// obvious way to add this would have been the wrong one:
///
///  * **Not a new screen.** Every extra screen before the first useful moment
///    costs roughly 10–15% of completions, and the healthy ceiling is two to
///    four screens in total. This lives inside the welcome step that already
///    exists — same number of screens, more meaning in the first one.
///  * **Tap, never type.** No keyboard between her and the app.
///  * **The answer does something, right there.** The preview card rewrites
///    itself in her own dialect and in the register she just picked, the
///    instant she taps. A personalisation question whose answer vanishes into
///    a database reads as a survey, and surveys get abandoned — this one shows
///    its work before she has committed to anything.
///  * **Skipping breaks nothing.** A default is already selected and correct,
///    and there is a plain way past it.
///  * **The options are in her words** — «زي صاحبك», «زي جدّتك» — not the
///    product's words like "tone" or "persona".
class CoachPersonaPicker extends ConsumerWidget {
  /// Shown as a compact card in settings, full width in onboarding.
  final bool inSettings;
  const CoachPersonaPicker({super.key, this.inSettings = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final role = ref.watch(userRoleProvider);
    final persona = ref.watch(coachPersonaProvider);
    final dialect = ref.watch(dialectProvider);
    final female = ref.watch(coachIsFemaleProvider);
    final look = ref.watch(coachLookProvider);
    final preview = ref.watch(coachPreviewProvider);
    final ink = context.isDark ? CategoryColors.fridayInkDark : CategoryColors.fridayInk;

    final people = coachPeopleFor(role);
    final looks = coachLooksFor(female: female, dialect: dialect);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!inSettings) ...[
          Text(l10n.get('coachAskTitle'), style: context.text.headlineSmall),
          const SizedBox(height: 4),
          Text(
            l10n.get('coachAskSub'),
            style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.45),
          ),
          const SizedBox(height: 14),
        ],

        // ---- the live preview. This is the whole reason the questions are
        // allowed to exist: she can see the words change as she taps. ----
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: CategoryColors.friday.withValues(alpha: context.isDark ? 0.18 : 0.10),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: CategoryColors.friday.withValues(alpha: 0.4), width: 1.2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(look.emoji, style: const TextStyle(fontSize: 26)),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      l10n.get('coachPreviewLabel'),
                      style: context.text.labelLarge?.copyWith(color: ink, fontWeight: FontWeight.w800),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              // Animated so the change is felt, not just noticed.
              AnimatedSwitcher(
                duration: AppMotion.medium,
                child: Text(
                  preview,
                  key: ValueKey(preview),
                  style: context.text.titleMedium?.copyWith(
                    color: p.ink,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // ---- who ----
        _ChipWrap(
          children: [
            for (final person in people)
              _Chip(
                emoji: person.emoji,
                label: l10n.get(person.labelKey),
                selected: persona.person == person,
                seed: person.index + 11,
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(coachPersonaProvider.notifier).setPerson(person);
                },
              ),
          ],
        ),
        const SizedBox(height: 18),

        // ---- how they look ----
        Text(l10n.get('coachLookTitle'), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(
          l10n.get('coachLookSub'),
          style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.4),
        ),
        const SizedBox(height: 10),
        _ChipWrap(
          children: [
            for (final option in looks)
              _Chip(
                emoji: option.emoji,
                label: l10n.get(option.labelKey),
                selected: look.id == option.id,
                seed: option.id.length + 3,
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(coachPersonaProvider.notifier).setLook(option.id);
                },
              ),
          ],
        ),

        const SizedBox(height: 14),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline_rounded, size: 15, color: p.muted),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                l10n.get('coachPrivacyNote'),
                style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.4),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// A plain wrap of tappable chips — big targets, few words.
class _ChipWrap extends StatelessWidget {
  final List<Widget> children;
  const _ChipWrap({required this.children});

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 8, runSpacing: 8, children: children);
  }
}

class _Chip extends StatelessWidget {
  final String emoji;
  final String label;
  final bool selected;
  final int seed;
  final VoidCallback onTap;

  const _Chip({
    required this.emoji,
    required this.label,
    required this.selected,
    required this.seed,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    // ≥48dp tall, and the label is inside the target, not next to it.
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          child: SketchBorder(
            color: selected ? p.pen : p.border,
            width: selected ? 2.2 : 1.2,
            seed: seed,
            fill: selected ? p.highlighter : null,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(emoji, style: const TextStyle(fontSize: 20)),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    label,
                    style: context.text.titleSmall?.copyWith(
                      color: selected ? p.pen : p.ink,
                      fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The small "leave it for now" line. Its own widget because it is the piece
/// the research insists on: an obvious, judgement-free way past the question.
class CoachPersonaSkip extends ConsumerWidget {
  const CoachPersonaSkip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: TextButton(
        onPressed: () {
          HapticFeedback.selectionClick();
          ref.read(coachPersonaProvider.notifier).markAsked();
        },
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: const EdgeInsets.symmetric(horizontal: 8),
        ),
        child: Text(
          l10n.get('coachSkipAsk'),
          style: context.text.labelLarge?.copyWith(color: p.muted),
        ),
      ),
    );
  }
}

/// A tiny "how long will this take" line. The research found that simply saying
/// the length up front measurably lifts completion — no fewer questions needed,
/// just no unknown.
class OnboardTimeNote extends StatelessWidget {
  const OnboardTimeNote({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.schedule_rounded, size: 15, color: p.muted),
        const SizedBox(width: 5),
        Flexible(
          child: Text(
            l10n.get('onboardTimeNote'),
            style: context.text.labelSmall?.copyWith(color: p.muted),
          ),
        ),
      ],
    );
  }
}

/// The kunya field — «أناديك بإيه؟».
///
/// Deliberately **not** in onboarding: it is the one part of this that needs a
/// keyboard, and the research is unanimous that every typing field is a toll
/// booth in a first run. So it lives in settings, which is exactly the "ask
/// for more once they are deeper in" pattern the research recommends.
class KunyaField extends ConsumerStatefulWidget {
  const KunyaField({super.key});

  @override
  ConsumerState<KunyaField> createState() => _KunyaFieldState();
}

class _KunyaFieldState extends ConsumerState<KunyaField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: ref.read(coachPersonaProvider).kunya ?? '');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(l10n.get('kunyaTitle'), style: context.text.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(l10n.get('kunyaSub'), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.45)),
        const SizedBox(height: 10),
        TextField(
          controller: _controller,
          textInputAction: TextInputAction.done,
          decoration: InputDecoration(
            hintText: l10n.get('kunyaHint'),
            helperText: l10n.get('kunyaNone'),
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon: IconButton(
              tooltip: MaterialLocalizations.of(context).deleteButtonTooltip,
              icon: const Icon(Icons.close_rounded),
              onPressed: () {
                _controller.clear();
                ref.read(coachPersonaProvider.notifier).setKunya(null);
              },
            ),
          ),
          onChanged: (v) => ref.read(coachPersonaProvider.notifier).setKunya(v),
        ),
        const SizedBox(height: 8),
        // Said once, plainly: her own name is not rude, and this is extra
        // warmth rather than a correction of how she already is.
        Text(
          l10n.get('kunyaWarmthNote'),
          style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.4),
        ),
      ],
    );
  }
}
