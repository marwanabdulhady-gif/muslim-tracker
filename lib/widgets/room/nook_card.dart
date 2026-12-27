import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/together_lines.dart';
import '../../factories/section_factory.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/prayer_schedule.dart';
import '../../logic/room_own.dart';
import '../../logic/sport_day.dart';
import '../../logic/together.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../dashboard/prayer_widgets.dart' show fmtLeft, fmtTime;
import '../fitness/sport_panel.dart' show SportGlance;
import '../illustrations/base.dart';
import '../journal/decor.dart' show OnPage;
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../ui/crayon.dart';
import 'day_page.dart';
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
    final deed = ref.watch(deedProvider(open.id)), resting = ref.watch(ambienceProvider).resting;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final lanterns = open.id == 'prayer' && !resting;
    final session = open.id == 'fitness' && ref.watch(sportTodayProvider).due; // that is what's done together
    final fold = InkWord(l10n.get(whole ? 'roomLess' : 'roomMore', her: her), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: onWhole);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: sections.length > 1
              ? SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: [
                    for (final s in sections) Padding(padding: const EdgeInsetsDirectional.only(end: 6), child: InkWord(s.title, on: s.id == open.id, patch: s.color, onTap: () => onSection(s.id))),
                  ]),
                )
              : Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(open.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleLarge?.copyWith(color: context.myInk, height: 1.25)),
                ),
        ),
        if (whole) fold,
      ]),
      Expanded(
        child: whole
            ? OnPage(child: SingleChildScrollView(key: ValueKey(open.id), padding: EdgeInsets.only(bottom: 20 + below), child: Builder(builder: open.build)))
            : ListView(key: ValueKey('${open.id}-short'), padding: EdgeInsets.only(bottom: 12 + below), children: [
                if (open.id != 'fitness') ...[_Note(open, lanterns: lanterns), const SizedBox(height: 10)], // its week says it
                if (lanterns) const DayLanterns() else if (open.id == 'water') const DayGlasses() else if (open.id == 'knowledge') const RoomShelf() else if (open.id == 'fitness') const SportGlance() else _Way(open),
                if (says != null) ...[
                  const SizedBox(height: 8),
                  Handwritten(says, key: ValueKey(says), color: context.coachInk, size: 23, writes: true),
                ],
                const SizedBox(height: 8),
                Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, children: [
                  if (deed != null && !session) InkWord(deedWords[deed]!.ask.of(lang, her: her), on: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: () => onDeed(deed)),
                  fold,
                ]),
              ]),
      ),
    ]);
  }
}

/// How the section stands, in a few words.
class _Note extends ConsumerWidget {
  final SectionDef def;
  final bool lanterns;
  const _Note(this.def, {required this.lanterns});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var text = def.summary;
    if (def.id == 'quran') {
      final wird = ref.watch(roomOwnProvider).wird;
      if (wird.isNotEmpty) text = '$wird · $text';
    }
    if (lanterns && DateUtils.isSameDay(ref.watch(currentDateProvider), ref.watch(timeProvider))) {
      final l10n = AppLocalizations.of(context), s = ref.watch(scheduleProvider), now = currentTime(ref);
      final current = s.currentFard(now), next = s.nextFard(now);
      if (current != null && ref.watch(dailyEntryProvider).prayerStatus[current]?.fard != true) {
        text = '${l10n.get(current)}: ${l10n.get('roomLeft')} ${fmtLeft(s.windowOf(current)!.$2.difference(now), l10n)}';
      } else if (next != null) {
        text = '${l10n.get(next)} ${fmtTime(s.timeOf(next)!, ref.watch(localeProvider).languageCode)}';
      }
    }
    return InkText(text, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.4));
  }
}

/// Any other section: its picture, and how far along it is.
class _Way extends StatelessWidget {
  final SectionDef def;
  const _Way(this.def);

  @override
  Widget build(BuildContext context) {
    final done = def.progress ?? 0;
    return Row(children: [
      if (def.painter case final painter?) Illustration(painter: painter, color: def.color, size: 62, done: done >= 1) else EmojiGlyph(def.emoji ?? '📝', size: 44),
      const SizedBox(width: 14),
      Expanded(
        child: def.progress == null
            ? const SizedBox(height: 10)
            : CrayonBar(value: done.clamp(0.0, 1.0), color: def.color, height: 14),
      ),
    ]);
  }
}
