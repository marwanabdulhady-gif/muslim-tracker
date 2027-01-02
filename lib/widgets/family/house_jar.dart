import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../data/docs/house_jar.dart';
import '../../data/family/family.dart' show familyProvider;
import '../../l10n/app_localizations.dart';
import '../../logic/prayer_schedule.dart' show timeProvider;
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../companion/coach_moment.dart' show bigTitle;
import '../illustrations/base.dart';
import '../illustrations/room.dart' show jarPainter;
import '../journal/decor.dart';
import '../journal/paper.dart' show PaperBackground;
import '../journal/sketch.dart';
import '../revelation/mint_note.dart' show noteHand, noteNavy;
import '../room/notebook.dart' show InkWord, NotebookInk;
import '../room/page_marks.dart' show PageMark;
import '../ui/motion.dart';
import '../ui/undo.dart';
import 'season_page.dart';

const jarColor = Color(0xFFC79A56);
const _honey = Color(0xFFE9A93C), _green = Color(0xFF6BAA8A);

/// The creases of a paper that was folded small.
const CustomPainter paperCreases = _Creases();

/// A drawn paper: an idea, unfolded, with its creases.
class _Creases extends CustomPainter {
  const _Creases();
  @override
  void paint(Canvas canvas, Size s) {
    final dark = Paint()
      ..color = const Color(0x1F5A4322)
      ..strokeWidth = 1.2;
    final light = Paint()
      ..color = const Color(0x66FFFFFF)
      ..strokeWidth = 1.2;
    for (final (a, b) in [(Offset(s.width / 2, 0), Offset(s.width / 2 - 2, s.height)), (Offset(0, s.height * 0.5), Offset(s.width, s.height * 0.49))]) {
      canvas
        ..drawLine(a, b, dark)
        ..drawLine(a + const Offset(1.3, 1.3), b + const Offset(1.3, 1.3), light);
    }
  }

  @override
  bool shouldRepaint(_Creases old) => false;
}


/// The house's jar: everyone writes a good idea and folds it, and each month
/// one paper comes out by chance. No votes, no winner and no amounts.
class HouseJarPage extends ConsumerWidget {
  const HouseJarPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (seasonPageFor(ref) case final page?) return page;
    final l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode, jar = ref.watch(houseJarProvider), note = ref.read(houseJarProvider.notifier);
    final now = ref.watch(timeProvider), month = monthKey(now), paper = jar.out(month), past = jar.past(month), still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final her = ref.watch(speaksToHerProvider), quiet = context.pencil.withValues(alpha: 0.5);
    String name(String key) => DateFormat.MMMM(lang).format(DateTime.parse('$key-01'));
    Widget plain(String text, {TextAlign? align}) => Text(text, textAlign: align, style: context.text.bodyLarge?.copyWith(color: context.pencil, height: 1.45));
    Widget picture(double size) => ExcludeSemantics(child: Illustration(painter: jarPainter(jar.ideas.length.clamp(0, 5)), color: jarColor, size: size));

    void draw() {
      HapticFeedback.lightImpact();
      PaperSounds.play(PaperSound.crinkle);
      note.draw(month);
    }

    final write = InkWord(l10n.get('jarWrite', her: her), on: paper == null, patch: paper == null ? _honey : quiet, color: paper == null ? null : context.pencil, small: paper != null, onTap: () => showJarSheet(context, ref));
    final List<Widget> page;
    if (paper == null) {
      page = [
        Center(child: picture(148)),
        const SizedBox(height: 6),
        Text(l10n.get('jarTitle'), textAlign: TextAlign.center, style: bigTitle(context, size: 23)),
        const SizedBox(height: 2),
        plain(l10n.get('jarHow'), align: TextAlign.center),
        const SizedBox(height: 10),
        Wrap(alignment: WrapAlignment.center, spacing: 22, children: [
          write,
          if (jar.ideas.isNotEmpty) InkWord(l10n.get('jarDraw'), patch: _green, onTap: draw),
        ]),
        const SizedBox(height: 10),
        Text(jarCount(l10n, jar.ideas.length), textAlign: TextAlign.center, style: noteHand(context, size: 19, color: context.coachInk)),
        const SizedBox(height: 4),
        plain(l10n.get('jarHere'), align: TextAlign.center),
      ];
    } else {
      final by = paper.idea.by;
      page = [
        Row(children: [
          picture(74),
          const SizedBox(width: 8),
          Expanded(child: Text(paper.kept ? l10n.fmt('jarOf', {'m': name(paper.month)}) : (by.isEmpty ? l10n.get('jarOut') : l10n.fmt('jarOutBy', {'n': by})), style: bigTitle(context, size: 23))),
        ]),
        const SizedBox(height: 12),
        AnimatedSwitcher(duration: still ? Duration.zero : AppMotion.medium, child: IdeaPaper(paper.idea, key: ValueKey(paper.idea.id))),
        const SizedBox(height: 10),
        if (!paper.kept)
          Wrap(alignment: WrapAlignment.center, spacing: 22, children: [
            InkWord(l10n.fmt('jarKeep', {'m': name(month)}), on: true, patch: _honey, onTap: () {
              HapticFeedback.lightImpact();
              PaperSounds.play(PaperSound.check);
              note.keep(month);
            }),
            if (jar.ideas.isNotEmpty) InkWord(l10n.get('jarAnother'), color: context.pencil, patch: quiet, onTap: draw),
            InkWord(l10n.get('jarBack', her: her), color: context.pencil, patch: quiet, onTap: note.putBack),
          ])
        else ...[
          Semantics(
            button: true,
            checked: paper.done,
            label: l10n.get('jarDone'),
            excludeSemantics: true,
            child: TapScale(
              scale: 0.98,
              onTap: () {
                HapticFeedback.lightImpact();
                if (!paper.done) PaperSounds.play(PaperSound.check);
                note.done(!paper.done, month);
              },
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(children: [
                  const SizedBox(width: 4),
                  SketchCheckbox(checked: paper.done, color: _green, boxColor: context.pencil, size: 24),
                  const SizedBox(width: 10),
                  Expanded(child: Text(l10n.get('jarDone'), style: noteHand(context, size: 21, color: context.myInk))),
                ]),
              ),
            ),
          ),
          if (paper.done) Text(l10n.get('jarThanks'), style: noteHand(context, size: 20, color: context.coachInk)),
          const SizedBox(height: 6),
          Wrap(spacing: 18, children: [
            write,
            if (!paper.done) InkWord(l10n.get('jarBack', her: her), small: true, color: context.pencil, patch: quiet, onTap: note.putBack),
          ]),
        ],
      ];
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 6, 8, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const JarWords(top: true),
        ...page,
        const JarWords(top: false),
        if (past.isNotEmpty) ...[
          const SizedBox(height: 22),
          Text(l10n.get('jarPast'), style: noteHand(context, size: 20, color: context.myInk)),
          for (final m in past)
            Row(children: [
              const Icon(Icons.check_rounded, size: 18, color: Color(0xFF4F8F6E)),
              const SizedBox(width: 8),
              Expanded(child: plain('${name(m.month)}: ${m.idea.text}')),
              Semantics(
                button: true,
                label: '${l10n.get('talkRub')}: ${m.idea.text}',
                excludeSemantics: true,
                child: TapScale(
                  onTap: () {
                    PaperSounds.play(PaperSound.crinkle);
                    offerUndo(ScaffoldMessenger.of(context), l10n, m.idea.text, note.forget(m));
                  },
                  child: SizedBox(width: 46, height: 46, child: Center(child: PageMark.eraser())),
                ),
              ),
            ]),
        ],
      ]),
    );
  }
}

/// How many papers are in the jar, as it's said.
String jarCount(AppLocalizations l10n, int n) => l10n.fmt(switch (n) { 0 => 'jarCount0', 1 => 'jarCount1', 2 => 'jarCount2', <= 10 => 'jarCount', _ => 'jarCountMany' }, {'n': n});

/// An idea on its unfolded paper, taped to the page.
class IdeaPaper extends StatelessWidget {
  final JarIdea idea;
  const IdeaPaper(this.idea, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Stack(clipBehavior: Clip.none, children: [
          SizedBox(
            width: double.infinity,
            child: StickyNote(
              color: const Color(0xFFFBE3A6),
              angle: -0.012,
              padding: EdgeInsets.zero,
              child: CustomPaint(
                painter: const _Creases(),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(idea.text, style: noteHand(context, size: 24, color: noteNavy)),
                    if (idea.by.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(idea.by, style: noteHand(context, size: 18))),
                  ]),
                ),
              ),
            ),
          ),
          const PositionedDirectional(top: -9, start: 0, end: 0, child: Center(child: WashiTape(color: Color(0xFFE8A9A0), width: 66, height: 20, angle: -0.05))),
        ]),
      );
}

/// A paper to write an idea on, and whose it is.
Future<void> showJarSheet(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context), messenger = ScaffoldMessenger.of(context), jar = ref.read(houseJarProvider.notifier);
  final her = ref.read(speaksToHerProvider), me = ref.read(companionPrefsProvider).name.trim(), family = ref.read(familyProvider);
  final names = {
    if (me.isNotEmpty) me,
    for (final m in family.members)
      if (m.userId != family.myId && m.name.trim().isNotEmpty) m.name.trim(),
  }.take(8).toList();
  final said = await showModalBottomSheet<(String, String)>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _JarSheet(names, her: her),
  );
  if (said == null) return;
  PaperSounds.play(PaperSound.crinkle);
  final idea = jar.write(said.$1, by: said.$2);
  offerUndo(messenger, l10n, l10n.get('jarIn'), () => jar.takeBack(idea.id));
}

class _JarSheet extends StatefulWidget {
  final List<String> names;
  final bool her;
  const _JarSheet(this.names, {required this.her});

  @override
  State<_JarSheet> createState() => _JarSheetState();
}

class _JarSheetState extends State<_JarSheet> {
  final _idea = TextEditingController();
  late final _by = TextEditingController(text: widget.names.firstOrNull ?? '');

  @override
  void dispose() {
    _idea.dispose();
    _by.dispose();
    super.dispose();
  }

  void _fold() {
    if (_idea.text.trim().isNotEmpty) Navigator.of(context).pop((_idea.text, _by.text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), p = context.palette, her = widget.her;
    InputDecoration line(String hint) => InputDecoration(
          hintText: hint,
          hintStyle: noteHand(context, size: 21, color: context.pencil.withValues(alpha: 0.8)),
          isDense: true,
          filled: false,
          counterText: '',
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          border: UnderlineInputBorder(borderSide: BorderSide(color: p.ruled)),
          enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: p.ruled)),
        );
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
        child: PaperBackground(
          margin: false,
          spacing: 30,
          child: SafeArea(
            top: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Text(l10n.get('jarSheet'), style: bigTitle(context, size: 23)),
                TextField(controller: _idea, autofocus: true, minLines: 1, maxLines: 3, maxLength: 120, style: noteHand(context, size: 23, color: context.myInk), decoration: line(l10n.get('jarHint'))),
                const SizedBox(height: 14),
                Text(l10n.get('jarWhose'), style: context.text.bodyLarge?.copyWith(color: context.pencil)),
                TextField(controller: _by, maxLength: 24, style: noteHand(context, size: 21, color: context.myInk), decoration: line(l10n.get('jarWhoseHint', her: her))),
                if (widget.names.length > 1)
                  ListenableBuilder(
                    listenable: _by,
                    builder: (context, _) => Wrap(spacing: 10, children: [for (final n in widget.names) InkWord(n, small: true, on: _by.text.trim() == n, patch: _green, onTap: () => _by.text = n)]),
                  ),
                const SizedBox(height: 12),
                ListenableBuilder(
                  listenable: _idea,
                  builder: (context, _) => Center(child: Opacity(opacity: _idea.text.trim().isEmpty ? 0.45 : 1, child: InkWord(l10n.get('jarFold', her: her), on: true, patch: _honey, onTap: _fold))),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
