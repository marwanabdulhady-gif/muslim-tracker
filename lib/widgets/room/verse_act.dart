import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../../data/docs/synced_doc.dart' show dayKey;
import '../../data/quran/day_verses.dart';
import '../../data/verse_acts.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';
import '../revelation/mint_note.dart';
import '../ui/crayon.dart' show SwashPainter;
import '../ui/motion.dart';
import 'notebook.dart' show InkWord, NotebookInk;

/// What the user means to do with the verse of one day. Kept on this phone;
/// the line itself is one of the day's own to-dos.
typedef VerseAct = ({String day, String text, bool later});

final verseActProvider = StateNotifierProvider<VerseActNotifier, VerseAct?>((ref) => VerseActNotifier());

class VerseActNotifier extends StateNotifier<VerseAct?> {
  VerseActNotifier() : super(_load());
  static const _key = 'verseAct';

  static VerseAct? _load() {
    final j = Hive.box('settings').get(_key);
    return j is Map ? (day: '${j['day']}', text: '${j['text']}', later: j['later'] == true) : null;
  }

  void set(VerseAct? act) {
    state = act;
    final box = Hive.box('settings');
    act == null ? box.delete(_key) : box.put(_key, {'day': act.day, 'text': act.text, 'later': act.later});
  }
}

/// Under the verse of the day: one question, two small answers or one's own,
/// and then the line that was chosen, in the day.
class VerseActPart extends ConsumerStatefulWidget {
  final DayVerse verse;
  const VerseActPart(this.verse, {super.key});

  @override
  ConsumerState<VerseActPart> createState() => _VerseActPartState();
}

class _VerseActPartState extends ConsumerState<VerseActPart> {
  final _own = TextEditingController();

  @override
  void dispose() {
    _own.dispose();
    super.dispose();
  }

  void _choose(String text) {
    final said = text.trim();
    if (said.isEmpty) return;
    HapticFeedback.lightImpact();
    PaperSounds.play(PaperSound.check);
    FocusScope.of(context).unfocus();
    final day = ref.read(currentDateProvider), entry = ref.read(dailyEntryProvider.notifier);
    if (!ref.read(dailyEntryProvider).roleSpecificTasks.containsKey(said)) entry.updateRoleTask(said, false);
    ref.read(verseActProvider.notifier).set((day: dayKey(day), text: said, later: false));
    _own.clear();
  }

  /// Takes the line out of the day again, unless it was already done.
  void _change(String text) {
    HapticFeedback.selectionClick();
    if (ref.read(dailyEntryProvider).roleSpecificTasks[text] == false) ref.read(dailyEntryProvider.notifier).removeRoleTask(text);
    ref.read(verseActProvider.notifier).set(null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), lang = ref.watch(localeProvider).languageCode;
    final act = ref.watch(verseActProvider), today = dayKey(ref.watch(currentDateProvider)), tasks = ref.watch(dailyEntryProvider).roleSpecificTasks;
    final body = noteAct(context, size: 16, strong: false);
    if (act != null && act.day == today && tasks.containsKey(act.text)) {
      final done = tasks[act.text] == true;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const NoteDashes(),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _Ring(ticked: true),
          const SizedBox(width: 8),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(act.text, style: body?.copyWith(fontWeight: FontWeight.w700)),
              Text(l10n.get(done ? 'actDone' : 'gentleAdded', her: her), style: context.text.labelLarge?.copyWith(color: noteGreen, fontWeight: FontWeight.w400, height: 1.5)),
            ]),
          ),
          if (!done) InkWord(l10n.get('actChange', her: her), small: true, color: const Color(0xFF5A4E30), patch: const Color(0xFF8A7B55), onTap: () => _change(act.text)),
        ]),
      ]);
    }
    final ideas = verseActs['${widget.verse.surah}:${widget.verse.ayah}'] ?? const [];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const NoteDashes(),
      Text(l10n.get('actAsk', her: her), style: noteHand(context, size: 19, color: noteGreen)),
      for (final s in ideas)
        Semantics(
          button: true,
          child: TapScale(
            onTap: () => _choose(s.of(lang, her: her)),
            scale: 0.985,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 44),
              child: Row(children: [const _Ring(), const SizedBox(width: 8), Expanded(child: Text(s.of(lang, her: her), style: body))]),
            ),
          ),
        ),
      TextField(
        controller: _own,
        maxLines: 1,
        textInputAction: TextInputAction.done,
        onSubmitted: _choose,
        cursorColor: noteGreen,
        style: body,
        decoration: InputDecoration(
          hintText: l10n.get('actOwn', her: her),
          hintStyle: body?.copyWith(color: const Color(0xFF5A4E30)),
          filled: false,
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
      ),
    ]);
  }
}

/// A small ring drawn by hand, and its tick.
class _Ring extends StatelessWidget {
  final bool ticked;
  const _Ring({this.ticked = false});

  @override
  Widget build(BuildContext context) => CustomPaint(size: const Size.square(26), painter: _RingPainter(ticked));
}

class _RingPainter extends CustomPainter {
  final bool ticked;
  const _RingPainter(this.ticked);

  @override
  void paint(Canvas canvas, Size s) {
    canvas.drawPath(Sketch.circle(s.center(Offset.zero), 9.5, 17), Sketch.pen(const Color(0xFF7A6C46), width: 2));
    if (!ticked) return;
    canvas.drawPath(
        Path()
          ..moveTo(s.width * 0.33, s.height * 0.5)
          ..lineTo(s.width * 0.46, s.height * 0.66)
          ..quadraticBezierTo(s.width * 0.56, s.height * 0.4, s.width * 0.76, s.height * 0.26),
        Sketch.pen(noteGreen, width: 2.8));
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.ticked != ticked;
}

/// When the day is being closed: the line from the verse once more, asked
/// about gently. Nothing when there is none, or it was done or answered.
class VerseActNight extends ConsumerWidget {
  const VerseActNight({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final act = ref.watch(verseActProvider), day = dayKey(ref.watch(currentDateProvider)), tasks = ref.watch(dailyEntryProvider).roleSpecificTasks;
    if (act == null || act.day != day || !tasks.containsKey(act.text)) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), done = tasks[act.text] == true;
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: CustomPaint(
        painter: SwashPainter(const Color(0xFF6BAA8A).withValues(alpha: 0.17), seed: 23, rtl: l10n.isRtl),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('${l10n.get('verseToday')}: ${act.text}', style: context.text.bodyLarge?.copyWith(color: context.myInk, height: 1.45)),
            if (done || act.later)
              Padding(padding: const EdgeInsets.only(top: 2, bottom: 6), child: Text(l10n.get(done ? 'actDone' : 'actLaterSaid', her: her), style: context.text.labelLarge?.copyWith(color: context.coachInk)))
            else
              Wrap(spacing: 10, children: [
                InkWord(l10n.get('actHappened', her: her), small: true, on: true, color: context.coachInk, patch: const Color(0xFF5FA98A), onTap: () {
                  HapticFeedback.lightImpact();
                  PaperSounds.play(PaperSound.check);
                  ref.read(dailyEntryProvider.notifier).updateRoleTask(act.text, true);
                }),
                InkWord(l10n.get('actLater', her: her), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(verseActProvider.notifier).set((day: act.day, text: act.text, later: true));
                }),
              ]),
          ]),
        ),
      ),
    );
  }
}
