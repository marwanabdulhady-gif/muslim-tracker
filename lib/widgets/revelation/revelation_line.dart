import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/quran/quran_text.dart';
import '../../data/revelation.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart' show isSameDay, timeProvider;
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../room/notebook.dart' show InkWord, NotebookInk;
import '../ui/crayon.dart' show SwashPainter;
import '../ui/motion.dart';
import 'mint_note.dart';

/// Revelation at the head of a page: closed, one quiet line; tapped, the note
/// with the whole of it, where it's from, and one small step for today.
class RevelationLine extends ConsumerStatefulWidget {
  final String page; // the section's id, in [pageWords]
  const RevelationLine(this.page, {super.key});

  /// Whether [page] has something to show now.
  static bool has(String page) => pageWords[page]?.any((w) => w.word.shows) ?? false;

  @override
  ConsumerState<RevelationLine> createState() => _RevelationLineState();
}

class _RevelationLineState extends ConsumerState<RevelationLine> {
  bool _open = false;
  int _turn = 0;

  void _toggle() {
    HapticFeedback.selectionClick();
    setState(() => _open = !_open);
  }

  @override
  Widget build(BuildContext context) {
    final q = ref.watch(quranTextProvider).valueOrNull, all = [for (final w in pageWords[widget.page] ?? const <PageWord>[]) if (w.word.shows) w];
    if (q == null || all.isEmpty) return const SizedBox.shrink();
    final now = all[_turn % all.length];
    final child = _open ? _note(context, q, now, all.length > 1) : _line(context, q, now.word);
    // for who asked for less motion, it is simply open or closed
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    return AnimatedSize(duration: const Duration(milliseconds: 260), curve: Curves.easeOutCubic, alignment: Alignment.topCenter, child: child);
  }

  Widget _line(BuildContext context, QuranText q, Word word) {
    final l10n = AppLocalizations.of(context), ink = context.isDark ? const Color(0xFFE9DFC4) : noteInk;
    return Semantics(
      button: true,
      expanded: false,
      label: word.words(q),
      hint: l10n.get('wahyOpen'),
      excludeSemantics: true,
      child: TapScale(
        onTap: _toggle,
        scale: 0.985,
        child: SizedBox(
          height: 48,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: CustomPaint(
              painter: SwashPainter(const Color(0xFF6BAA8A).withValues(alpha: context.isDark ? 0.2 : 0.17), seed: 11, rtl: l10n.isRtl),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(word.marked(word.short(q)),
                          maxLines: 1, textDirection: TextDirection.rtl, style: TextStyle(fontFamily: word.isVerse ? 'Amiri Quran' : 'Amiri', fontSize: 19, height: word.isVerse ? 1.75 : 1.7, color: ink)),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: context.pencil),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _note(BuildContext context, QuranText q, PageWord now, bool more) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), day = ref.watch(currentDateProvider);
    final step = now.step.of(ref.watch(localeProvider).languageCode, her: her);
    final added = ref.watch(dailyEntryProvider).roleSpecificTasks.containsKey(step), today = isSameDay(day, ref.watch(timeProvider));
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 10),
      child: MintNote(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Semantics(button: true, expanded: true, hint: l10n.get('wahyClose'), child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _toggle, child: WordText(now.word, q))),
          WordSource(now.word, q),
          const NoteDashes(),
          Text(l10n.get('gentleStep'), textAlign: TextAlign.center, style: context.text.labelLarge?.copyWith(color: notePencil, fontWeight: FontWeight.w400)),
          const SizedBox(height: 2),
          Text(step, textAlign: TextAlign.center, style: noteAct(context)),
          const SizedBox(height: 4),
          Wrap(alignment: WrapAlignment.center, spacing: 14, children: [
            if (today)
              InkWord(added ? '✓ ${l10n.get('gentleAdded')}' : '+ ${l10n.get('gentleAdd')}', small: true, on: true, color: noteGreen, patch: const Color(0xFF5FA98A), onTap: () {
                if (added) return;
                HapticFeedback.lightImpact();
                ref.read(dailyEntryProvider.notifier).updateRoleTask(step, false);
              }),
            if (more) InkWord(l10n.get('gentleMore'), small: true, color: const Color(0xFF5A4E30), patch: const Color(0xFF8A7B55), onTap: () => setState(() => _turn++)),
          ]),
        ]),
      ),
    );
  }
}
