import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/quran/quran_text.dart' show arabicDigits;
import '../../data/together_lines.dart';
import '../../factories/section_factory.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/merged_pages.dart' show pagePartProvider;
import '../../logic/room_map.dart';
import '../../logic/sport_day.dart';
import '../../logic/together.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../../logic/ambience.dart' show ambienceProvider;
import '../journal/decor.dart' show OnPage;
import '../../screens/mushaf_screen.dart';
import '../revelation/revelation_line.dart';
import '../ui/motion.dart';
import 'journal_page.dart' show journalWritingProvider;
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

  /// Draws its own tabs down the page; off when the notebook shows them.
  final bool rail;

  /// On a narrow phone: the corner's pages as small tabs above the page.
  final bool chips;
  const NookCard({super.key, this.rail = true, this.chips = false, required this.sections, required this.open, required this.whole, required this.onSection, required this.onDeed, required this.onWhole, this.says, this.below = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // the account book opens on its own leaf, with nothing said over it
    final l10n = AppLocalizations.of(context), tile = open.id == 'money' && ref.watch(pagePartProvider('money')) == 'tile', says = open.id == 'gamiya' || tile ? null : this.says;
    final deed = ref.watch(deedProvider(open.id));
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final session = open.id == 'fitness' && ref.watch(sportTodayProvider).due; // that is what's done together
    // The corner's sections as tabs down the side of the page, like the
    // dividers of a notebook; the one that's open is shown whole beside them.
    final order = RoomNook.of(open.id).pages;
    final shown = [...sections]..sort((a, b) => order.indexOf(a.id).compareTo(order.indexOf(b.id)));
    // not over what is being written, nor over the prayers on days of rest
    final revealed = !tile && RevelationLine.has(open.id) && !(open.id == 'prayer' && ref.watch(ambienceProvider).resting) && !(open.id == 'journal' && ref.watch(journalWritingProvider) != null);
    final page = OnPage(
      child: SingleChildScrollView(
        key: ValueKey(open.id),
        padding: EdgeInsets.only(bottom: 20 + below),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (revealed) RevelationLine(open.id, key: ValueKey('wahy ${open.id}')),
          if (says != null) Padding(padding: const EdgeInsets.only(top: 4, bottom: 6), child: Handwritten(says, key: ValueKey(says), color: context.coachInk, size: 21, writes: true)),
          Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            if (deed != null && !session) InkWord(deedWords[deed]!.ask.of(lang, her: her), on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => onDeed(deed)),
            if (open.id == 'quran') InkWord(MushafScreen.lastPage > 1 ? l10n.fmt('mushafGoOn', {'n': l10n.isRtl ? arabicDigits(MushafScreen.lastPage) : MushafScreen.lastPage}) : l10n.get('mushafOpen'), small: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => MushafScreen.open(context)),
          ]),
          if (open.id == 'knowledge') ...[const RoomShelf(), const SizedBox(height: 10)],
          Builder(builder: open.build),
        ]),
      ),
    );
    if (shown.length > 1 && chips) {
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Wrap(spacing: 4, runSpacing: 4, children: [
          for (final s in shown)
            TapScale(
              onTap: () => onSection(s.id),
              child: CustomPaint(
                painter: TabPaper(Color.lerp(s.color, const Color(0xFFFFF8E6), 0.45)!, s.id == open.id),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 3, 8, 2),
                  child: Text(s.title, style: context.text.labelMedium?.copyWith(color: const Color(0xFF2A3350), fontWeight: s.id == open.id ? FontWeight.w800 : FontWeight.w500)),
                ),
              ),
            ),
        ]),
        const SizedBox(height: 6),
        Expanded(child: page),
      ]);
    }
    if (shown.length < 2 || !rail) return page;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    // down the page's free edge, like the dividers of a real notebook
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: page),
      const SizedBox(width: 10),
      Transform.translate(
        offset: Offset(rtl ? -15 : 15, 0),
        child: SizedBox(
          width: 66,
          child: SingleChildScrollView(
            padding: EdgeInsets.only(top: 4, bottom: 12 + below),
            child: Column(children: [for (final s in shown) _SideTab(s, on: s.id == open.id, onTap: () => onSection(s.id))]),
          ),
        ),
      ),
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
    // the pale crayon of the tabs along the top
    final color = Color.lerp(def.color, const Color(0xFFFFF8E6), 0.45)!;
    return Semantics(
      button: true,
      selected: on,
      label: def.title,
      excludeSemantics: true,
      child: TapScale(
        onTap: onTap,
        scale: 0.97,
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 260),
          curve: Curves.easeOutBack,
          padding: EdgeInsetsDirectional.only(end: on ? 0 : 12, top: 1, bottom: 1),
          child: CustomPaint(
            painter: SideTabPaper(color, on, outRight: Directionality.of(context) != TextDirection.rtl),
            child: Container(
              width: double.infinity,
              constraints: const BoxConstraints(minHeight: 42),
              padding: const EdgeInsetsDirectional.fromSTEB(2, 6, 6, 6),
              alignment: Alignment.center,
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.2,
                child: Text(def.title, maxLines: 3, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: context.text.labelLarge?.copyWith(color: const Color(0xFF2A3350), fontWeight: on ? FontWeight.w800 : FontWeight.w500, height: 1.15, fontSize: 12.5)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
