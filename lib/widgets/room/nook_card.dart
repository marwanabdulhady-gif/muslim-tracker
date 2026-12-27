import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/together_lines.dart';
import '../../factories/section_factory.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/room_map.dart';
import '../../logic/sport_day.dart';
import '../../logic/together.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../journal/decor.dart' show OnPage;
import '../../screens/mushaf_screen.dart';
import 'notebook.dart';
import 'page_marks.dart';
import 'shelf.dart';

/// A corner's page in the notebook: what the day holds there, the quickest way
/// to do it, and the whole of the section behind one tap.
class NookCard extends ConsumerWidget {
  final List<SectionDef> sections;
  final SectionDef open;
  final bool whole; // the section itself, rather than its short page

  /// What the coach has just said about it.
  final String? says;
  final double below;
  final ValueChanged<String> onSection;
  final ValueChanged<Deed> onDeed;
  final VoidCallback onWhole;
  const NookCard({super.key, required this.sections, required this.open, required this.whole, required this.onSection, required this.onDeed, required this.onWhole, this.says, this.below = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), says = this.says;
    final deed = ref.watch(deedProvider(open.id));
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final session = open.id == 'fitness' && ref.watch(sportTodayProvider).due; // that is what's done together
    // The corner's sections as tabs down the side of the page, like the
    // dividers of a notebook; the one that's open is shown whole beside them.
    final order = RoomNook.of(open.id).pages;
    final shown = [...sections]..sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));
    final page = OnPage(
      child: SingleChildScrollView(
        key: ValueKey(open.id),
        padding: EdgeInsets.only(bottom: 20 + below),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (says != null) Padding(padding: const EdgeInsets.only(top: 4, bottom: 6), child: Handwritten(says, key: ValueKey(says), color: context.coachInk, size: 21, writes: true)),
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (deed != null && !session) InkWord(deedWords[deed]!.ask.of(lang, her: her), on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => onDeed(deed)),
            if (open.id == 'quran') InkWord(l10n.get('mushafOpen'), small: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => MushafScreen.open(context)),
          ]),
          if (open.id == 'knowledge') ...[const RoomShelf(), const SizedBox(height: 10)],
          Builder(builder: open.build),
        ]),
      ),
    );
    if (shown.length < 2) return page;
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        width: 74,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(top: 4, bottom: 12 + below),
          child: Column(children: [for (final s in shown) _SideTab(s, on: s.id == open.id, onTap: () => onSection(s.id))]),
        ),
      ),
      const SizedBox(width: 8),
      Expanded(child: page),
    ]);
  }
}

/// One of a corner's sections, as a paper tab down the side of the page.
class _SideTab extends StatelessWidget {
  final SectionDef def;
  final bool on;
  final VoidCallback onTap;
  const _SideTab(this.def, {required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: on,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: EdgeInsetsDirectional.only(bottom: 6, start: on ? 0 : 6),
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
          decoration: BoxDecoration(
            color: Color.lerp(def.color, context.isDark ? const Color(0xFF2B2926) : const Color(0xFFFFFBF2), on ? 0.35 : 0.72),
            borderRadius: const BorderRadiusDirectional.horizontal(start: Radius.circular(12)).resolve(Directionality.of(context)),
            border: Border.all(color: def.color.withValues(alpha: on ? 0.9 : 0.45), width: on ? 1.8 : 1.1),
          ),
          child: Text(def.title, maxLines: 3, textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: context.myInk, height: 1.2, fontSize: 14.5, fontWeight: on ? FontWeight.w800 : FontWeight.w600)),
        ),
      ),
    );
  }
}
