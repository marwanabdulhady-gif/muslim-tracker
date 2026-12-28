import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/library.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../knowledge/lib_objects.dart';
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
                  child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    // each stands as what it is: a book with its cover out, a screen, a cassette
                    for (final b in books)
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Semantics(label: '${b.title}، ${(b.progress * 100).round()}%', excludeSemantics: true, child: LibObject(b, height: b.type == LibType.book || b.type == LibType.course ? 100 : 74)),
                      ),
                  ]),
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
