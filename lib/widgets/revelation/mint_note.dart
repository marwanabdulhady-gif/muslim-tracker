import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/quran/quran_text.dart';
import '../../data/revelation.dart';
import '../../l10n/app_localizations.dart';
import '../../screens/mushaf_screen.dart';
import '../../theme/app_palette.dart';
import '../journal/decor.dart';
import '../ui/motion.dart';

/// The ink and the pencil on a mint note, whatever the page's own colours are.
const noteInk = Color(0xFF2E2614), notePencil = Color(0xFF6A5C38), noteGreen = Color(0xFF1E6B57), noteNavy = Color(0xFF22324A);

/// The torn mint note, taped to the page: what revelation is always written on.
class MintNote extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  const MintNote({super.key, required this.child, this.padding = const EdgeInsets.fromLTRB(14, 18, 14, 10)});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 10, bottom: 6),
        child: Stack(clipBehavior: Clip.none, children: [
          SizedBox(width: double.infinity, child: StickyNote(color: const Color(0xFFCFE3CF), angle: -0.006, edge: NoteEdge.torn, padding: padding, child: child)),
          PositionedDirectional(top: -10, start: 0, end: 0, child: Center(child: WashiTape(color: context.palette.tapes.first, width: 70, height: 20, angle: 0.05))),
        ]),
      );
}

/// The small handwriting on a note.
TextStyle noteHand(BuildContext context, {double size = 16, Color color = notePencil}) =>
    TextStyle(fontFamily: AppLocalizations.of(context).isRtl ? 'Aref Ruqaa' : 'Caveat', fontFamilyFallback: const ['Aref Ruqaa', 'Caveat', 'Amiri'], fontSize: size, height: 1.4, color: color);

/// A line of pencil dashes across a note.
class NoteDashes extends StatelessWidget {
  const NoteDashes({super.key});

  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.symmetric(vertical: 8), child: CustomPaint(size: Size(double.infinity, 1), painter: _DashPainter()));
}

class _DashPainter extends CustomPainter {
  const _DashPainter();

  @override
  void paint(Canvas canvas, Size s) {
    final pen = Paint()
      ..color = notePencil.withValues(alpha: 0.45)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    for (var x = 4.0; x < s.width - 4; x += 9) {
      canvas.drawLine(Offset(x, 0), Offset(x + 4.5, 0.4), pen);
    }
  }

  @override
  bool shouldRepaint(_DashPainter old) => false;
}

/// The words of a verse or a hadith, in the letters that suit it.
class WordText extends StatelessWidget {
  final Word word;
  final QuranText quran;
  final double size;

  /// Without the marks around it: a dua to say, rather than to read.
  final bool bare;
  const WordText(this.word, this.quran, {super.key, this.size = 23, this.bare = false});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), words = word.words(quran);
    return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      EvenLines(bare ? words : word.marked(words), style: TextStyle(fontFamily: word.isVerse ? 'Amiri Quran' : 'Amiri', fontFamilyFallback: const ['Amiri'], fontSize: size, height: word.isVerse ? 2.0 : 1.8, color: noteInk)),
      if (!l10n.isRtl) Padding(padding: const EdgeInsets.only(top: 2, bottom: 4), child: Text(word.meaning, textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: noteInk, height: 1.4))),
    ]);
  }
}

/// Centred Arabic words on lines of about the same length, so no last word is
/// left alone under the others.
class EvenLines extends StatelessWidget {
  final String text;
  final TextStyle style;
  const EvenLines(this.text, {super.key, required this.style});

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final painter = TextPainter(text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)), textDirection: TextDirection.rtl, textAlign: TextAlign.center, textScaler: MediaQuery.textScalerOf(context));
        int lines(double width) => (painter..layout(maxWidth: width)).computeLineMetrics().length;
        var wide = box.maxWidth, narrow = wide / 2;
        final least = lines(wide);
        if (least > 1) {
          for (var i = 0; i < 7; i++) {
            final mid = (wide + narrow) / 2;
            lines(mid) > least ? narrow = mid : wide = mid;
          }
        }
        painter.dispose();
        return Center(child: SizedBox(width: least > 1 ? (wide + 1).clamp(0.0, box.maxWidth) : box.maxWidth, child: Text(text, textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: style)));
      });
}

/// The plain round hand for what is to be done, on a note.
TextStyle? noteAct(BuildContext context, {double size = 17, bool strong = true}) => context.text.titleSmall?.copyWith(fontSize: size, color: noteNavy, fontWeight: strong ? FontWeight.w700 : FontWeight.w400, height: 1.45);

/// Where a word is from, in a few words.
String wordSource(AppLocalizations l10n, Word word, QuranText q) {
  final own = l10n.isRtl ? word.source : word.sourceEn;
  if (own.isNotEmpty || !word.isVerse) return own;
  final all = word.words(q).length == q.ayah(word.surah, word.ayah).length;
  return '${l10n.fmt('wahySurah', {'s': q.name(word.surah)})} · ${l10n.get(all ? 'verseAyah' : 'verseFrom')} ${word.ayah}';
}

/// The source, and for a verse the mushaf a tap away.
class WordSource extends ConsumerWidget {
  final Word word;
  final QuranText quran;
  const WordSource(this.word, this.quran, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), source = Text(wordSource(l10n, word, quran), style: noteHand(context));
    if (!word.isVerse) return Center(child: source);
    // side by side, or one under the other where the page is narrow
    return Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
      source,
      Semantics(
        button: true,
        label: l10n.get('verseRead'),
        excludeSemantics: true,
        child: TapScale(
          onTap: () => MushafScreen.open(context, surah: word.surah, ayah: word.ayah),
          child: SizedBox(
            height: 44,
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.menu_book_outlined, size: 17, color: notePencil),
              const SizedBox(width: 5),
              Text(l10n.get('mushafOpen'), style: noteHand(context)),
            ]),
          ),
        ),
      ),
    ]);
  }
}
