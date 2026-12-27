import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/library.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../knowledge/library_widgets.dart' show libColors;
import 'notebook.dart';
import 'page_marks.dart';

/// The room's bookshelf, from close: the books' names can be read. Those being
/// read lean out a ribbon as long as what's been read of them.
class RoomShelf extends ConsumerWidget {
  const RoomShelf({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), all = ref.watch(libraryProvider);
    final now = [for (final b in all) if (!b.finished) b], done = [for (final b in all) if (b.finished) b];
    if (all.isEmpty) return Handwritten(l10n.get('shelfWaits', her: ref.watch(speaksToHerProvider)), color: context.coachInk, size: 22, writes: true);
    Widget row(String title, List<LibItem> books) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(title, style: context.text.bodyMedium?.copyWith(color: context.pencil)),
          SizedBox(
            height: 126,
            child: Stack(children: [
              const Positioned(left: 0, right: 0, bottom: 0, height: 12, child: _Board()),
              Positioned.fill(
                bottom: 9,
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [for (final (i, b) in books.indexed) _Spine(b, 106.0 - (i * 5 % 4) * 5)]),
                ),
              ),
            ]),
          ),
        ]);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (now.isNotEmpty) row(l10n.get('shelfNow'), now),
      if (now.isNotEmpty && done.isNotEmpty) const SizedBox(height: 10),
      if (done.isNotEmpty) row(l10n.get('shelfDone'), done),
    ]);
  }
}

class _Spine extends StatelessWidget {
  final LibItem book;
  final double height;
  const _Spine(this.book, this.height);

  @override
  Widget build(BuildContext context) {
    final color = Color.lerp(libColors[book.color % libColors.length], const Color(0xFFF1E3CC), 0.22)!;
    final width = book.type == LibType.book ? (30 + book.total / 25).clamp(32.0, 48.0) : 36.0;
    return Semantics(
      label: '${book.title}، ${(book.progress * 100).round()}%',
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _SpinePainter(color, book.finished ? null : book.progress.clamp(0.0, 1.0)),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(5, 13, 5, 13),
            child: RotatedBox(
              quarterTurns: 1,
              // the name on a paper label, so it reads over the cloth and the stripes
              child: Center(
                child: DecoratedBox(
                  decoration: BoxDecoration(color: const Color(0xFFF6EBD3), borderRadius: BorderRadius.circular(3), border: Border.all(color: const Color(0x553A2F1E))),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    child: MediaQuery.withNoTextScaling(
                      child: Text(book.title, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontFamily: 'Aref Ruqaa', fontFamilyFallback: ['Caveat'], fontWeight: FontWeight.w700, fontSize: 14, height: 1.2, color: Color(0xFF2E261B))),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SpinePainter extends CustomPainter {
  final Color color;
  final double? read;
  const _SpinePainter(this.color, this.read);

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
    c.drawPath(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromLTRB(1, 0, s.width - 1, s.height), const Radius.circular(3))), fillP(color));
    for (final y in [7.0, s.height - 8]) {
      c.drawLine(Offset(3, y), Offset(s.width - 3, y), strokeP(const Color(0xFFE9C46A), 1.8));
    }
    if (read case final part?) {
      final x = s.width - 8, end = 8 + (s.height - 10) * part;
      c.drawPath(Path()..addPolygon([Offset(x - 3.5, 0), Offset(x + 3.5, 0), Offset(x + 3.5, end), Offset(x, end - 5), Offset(x - 3.5, end)], true), fillP(const Color(0xFFD9584F)));
    }
  }

  @override
  bool shouldRepaint(_SpinePainter old) => old.color != color || old.read != read;
}

class _Board extends StatelessWidget {
  const _Board();

  @override
  Widget build(BuildContext context) => const CustomPaint(painter: _BoardPainter());
}

class _BoardPainter extends CustomPainter {
  const _BoardPainter();

  @override
  void paint(Canvas canvas, Size s) => CrayonCanvas(canvas, paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0).drawPath(Path()..addRRect(RRect.fromRectAndRadius(Offset.zero & s, const Radius.circular(3))), fillP(const Color(0xFFC98F55)));

  @override
  bool shouldRepaint(_BoardPainter old) => false;
}
