import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/family/family.dart';
import '../../data/halaqa.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/mosque_provider.dart';
import '../../screens/mosque_screen.dart';
import '../../theme/app_palette.dart';
import '../family/family_widgets.dart' show FamilyCard, familyColor;
import '../family/khatma_together.dart';
import '../journal/doodle_icons.dart' show EmojiGlyph;
import '../journal/sketch.dart';
import '../room/page_parts.dart';
import '../ui/motion.dart';
import '../illustrations/room.dart' show HalaqaIconPainter;

/// Two ways to read with others, under the day's portion: a khatma with the
/// ones you love, and the halaqa of those reading the same page anywhere.
class QuranTogether extends ConsumerWidget {
  final Color color;
  const QuranTogether({super.key, required this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final fam = ref.watch(familyProvider), friends = ref.watch(friendsProvider);
    final read = [fam, friends].where((s) => s.family != null).fold<int>(0, (a, s) => a > s.khatma.read ? a : s.khatma.read);
    // the two ways stand the same height, side by side
    return IntrinsicHeight(child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: _Way(
          color: familyColor,
          art: const EmojiGlyph('👨‍👩‍👧‍👦', size: 30),
          title: l10n.get('togetherKhatma'),
          line: fam.family == null && friends.family == null ? l10n.get('togetherKhatmaStart') : l10n.fmt('khatmaRead', {'n': read}),
          onTap: () => fam.family != null ? MosqueScreen.open(context, ref, MosqueCircle.family) : showKhatmaWithLovedOnes(context),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _Way(
          color: color,
          art: const SizedBox(width: 40, height: 34, child: CustomPaint(painter: HalaqaIconPainter(5))),
          title: l10n.get('togetherWorld'),
          line: l10n.get('togetherWorldLine'),
          onTap: () {
            // reading with the world sits you back in the halaqa if you'd stepped out
            if (!halaqaOn) halaqaOn = true;
            MosqueScreen.open(context, ref, MosqueCircle.world);
          },
        ),
      ),
    ]));
  }
}

class _Way extends StatelessWidget {
  final Color color;
  final Widget art;
  final String title, line;
  final VoidCallback onTap;
  const _Way({required this.color, required this.art, required this.title, required this.line, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      label: title,
      child: TapScale(
        onTap: onTap,
        child: SketchBorder(
          color: color,
          seed: title.length,
          fill: color.withValues(alpha: 0.07),
          padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            art,
            const SizedBox(height: 6),
            Text(title, textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(line, textAlign: TextAlign.center, maxLines: 2, style: context.text.labelSmall?.copyWith(color: p.muted)),
          ]),
        ),
      ),
    );
  }
}

/// The khatma read with the family or the friends, on a sheet: with neither,
/// the way to start a circle.
Future<void> showKhatmaWithLovedOnes(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.8,
        builder: (context, scroll) => Consumer(builder: (context, ref, _) {
          final fam = ref.watch(familyProvider), friends = ref.watch(friendsProvider);
          Widget part(String kind, FamilyState s) => s.family == null
              ? FamilyCard(kind: kind)
              : Padding(padding: const EdgeInsets.all(16), child: KhatmaTogether(kind: kind, state: s));
          return SingleChildScrollView(
            controller: scroll,
            padding: const EdgeInsets.only(top: 8, bottom: 24),
            child: PageParts(page: 'khatmaWith', color: familyColor, parts: [
              PagePart('family', AppLocalizations.of(context).get('familyTitle'), (c) => part('family', fam)),
              PagePart('friends', AppLocalizations.of(context).get('friendsTitle'), (c) => part('friends', friends)),
            ]),
          );
        }),
      ),
    );
