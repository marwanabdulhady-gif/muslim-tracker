import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/gentle_words.dart' show heldBackDua;
import '../../l10n/app_localizations.dart';
import '../../logic/held_back.dart';
import '../../logic/prayer_schedule.dart' show currentTime;
import '../../logic/together.dart' show Deed;
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../screens/section_screen.dart';
import '../../screens/together_screen.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../companion/coach_moment.dart';
import '../dashboard/light_day_view.dart' show showLightDaySheet;
import '../illustrations/base.dart';
import '../illustrations/coach.dart' show CoachMood;
import '../illustrations/coach_scenes.dart';
import '../illustrations/held_icons.dart';
import '../illustrations/pack_icons.dart' show phoneAwayPainter;
import '../illustrations/care_icons.dart' show armchairPainter;
import '../ui/paper_button.dart';
import '../ui/picture_card.dart';
import '../ui/quote_card.dart';

const _looks = <HeldBack, (IlloPainterFn, Color)>{
  HeldBack.tired: (pillowPainter, Color(0xFF6C82BE)),
  HeldBack.busy: (papersPainter, Color(0xFFD9822F)),
  HeldBack.lazy: (armchairPainter, Color(0xFF5FA08C)),
  HeldBack.phone: (phoneAwayPainter, Color(0xFF5B86BD)),
  HeldBack.worried: (worryPainter, Color(0xFF6F87A8)),
  HeldBack.sad: (mendedHeartPainter, Color(0xFFD95F6F)),
  HeldBack.alone: (benchPainter, Color(0xFF7DA35F)),
  HeldBack.afraid: (crumpledPainter, Color(0xFF9A77B8)),
};

/// «إيه اللي عطّلك؟»: one tap on what got in the way, one kind line, and one
/// small thing to do about it.
Future<void> showHeldBack(BuildContext context, WidgetRef ref) => showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.palette.card,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => HeldBackSheet(page: context, on: ref),
    );

class HeldBackSheet extends ConsumerStatefulWidget {
  final BuildContext page; // where the step opens, once the sheet is gone
  final WidgetRef on;
  const HeldBackSheet({super.key, required this.page, required this.on});

  @override
  ConsumerState<HeldBackSheet> createState() => _HeldBackSheetState();
}

class _HeldBackSheetState extends ConsumerState<HeldBackSheet> {
  HeldEntry? _said;

  void _pick(HeldBack why) {
    HapticFeedback.selectionClick();
    final now = currentTime(ref);
    ref.read(heldBackProvider.notifier).add(why, now);
    setState(() => _said = (at: now, why: why));
  }

  void _go(HeldStep step) {
    Navigator.of(context).pop();
    final page = widget.page;
    if (!page.mounted) return;
    void open(String section) => Navigator.of(page).push(MaterialPageRoute<void>(builder: (_) => SectionScreen(initialId: section)));
    switch (step) {
      case HeldStep.lightDay:
        showLightDaySheet(page);
      case HeldStep.tasks:
        open('tasks');
      case HeldStep.write:
        open('reflection');
      case HeldStep.family:
        open('parents');
      case HeldStep.sport:
        TogetherScreen.open(page, widget.on, Deed.sport);
      case HeldStep.agree:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final log = ref.watch(heldBackProvider);
    final why = _said?.why;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 20),
        child: AnimatedSwitcher(
          duration: AppMotion.medium,
          child: why == null
              ? Column(key: const ValueKey('ask'), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  const Center(child: CoachPicture(CoachScene.hello, size: 130, doing: CoachMood.care)),
                  const SizedBox(height: 6),
                  Text(l10n.get('heldTitle'), textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: p.ink)),
                  const SizedBox(height: 4),
                  Text(l10n.get('heldLine', her: her), textAlign: TextAlign.center, style: context.text.bodyLarge?.copyWith(color: p.muted, height: 1.4)),
                  const SizedBox(height: 16),
                  PicturePairs([
                    for (final h in HeldBack.values)
                      PictureCard(look: _looks[h]!, seed: h.index, size: 84, label: h.label.of(lang, her: her), onTap: () => _pick(h)),
                  ]),
                  const SizedBox(height: 14),
                  Text(l10n.get('heldPrivate'), textAlign: TextAlign.center, style: context.text.labelMedium?.copyWith(color: p.muted)),
                  if (log.isNotEmpty)
                    Center(
                      child: TextButton(
                        onPressed: () => ref.read(heldBackProvider.notifier).clear(),
                        child: Text(l10n.get('heldClear'), style: context.text.labelLarge?.copyWith(color: p.muted)),
                      ),
                    ),
                ])
              : Column(key: ValueKey(why), crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Center(child: Illustration(painter: _looks[why]!.$1, color: _looks[why]!.$2, size: 150)),
                  const SizedBox(height: 10),
                  Text(why.line.of(lang, her: her), textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: p.ink, height: 1.45)),
                  if (comesBack(log, currentTime(ref)) == why) ...[
                    const SizedBox(height: 8),
                    Text(l10n.get('heldAgain', her: her), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4)),
                  ],
                  const SizedBox(height: 16),
                  Center(child: PaperButton(label: why.button.of(lang, her: her), color: _looks[why]!.$2, filled: true, onTap: () => _go(why.step))),
                  const SizedBox(height: 18),
                  QuoteCard(heldBackDua, color: _looks[why]!.$2, lang: lang),
                  Center(
                    child: TextButton(
                      onPressed: () => setState(() {
                        ref.read(heldBackProvider.notifier).drop(_said!);
                        _said = null;
                      }),
                      child: Text(l10n.get('heldOther'), style: context.text.titleSmall?.copyWith(color: p.muted)),
                    ),
                  ),
                ]),
        ),
      ),
    );
  }
}
