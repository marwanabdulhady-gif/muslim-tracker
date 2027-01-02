import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../logic/merged_pages.dart';
import '../ui/cards.dart' show InPart;
import '../ui/motion.dart';
import 'notebook.dart' show TabPaper;

/// One part of a page that holds several.
class PagePart {
  final String id, label;
  final WidgetBuilder build;
  const PagePart(this.id, this.label, this.build);
}

/// A page made of parts: their names as ink words along the top, and the one
/// picked under them. Only one shows at a time, so the page stays calm.
class PageParts extends ConsumerWidget {
  final String page;
  final List<PagePart> parts;
  final Color? color;
  const PageParts({super.key, required this.page, required this.parts, this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (parts.length == 1) return parts.first.build(context);
    final want = ref.watch(pagePartProvider(page));
    final open = parts.firstWhere((p) => p.id == want, orElse: () => parts.first);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
        // on one line, made a little smaller where the page is narrow
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final p in parts)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Semantics(
                  button: true,
                  selected: p == open,
                  child: TapScale(
                    onTap: () => ref.read(pagePartProvider(page).notifier).state = p.id,
                    child: CustomPaint(
                      painter: TabPaper(Color.lerp(color ?? const Color(0xFFE9A93C), const Color(0xFFFFF8E6), p == open ? 0.35 : 0.72)!, p == open),
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 5, 12, 4),
                        child: Text(p.label,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(color: const Color(0xFF2A3350), fontWeight: p == open ? FontWeight.w800 : FontWeight.w500)),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
      Container(height: 1.4, margin: const EdgeInsets.symmetric(horizontal: 10), color: const Color(0x33000000)),
      const SizedBox(height: 6),
      KeyedSubtree(key: ValueKey(open.id), child: InPart(child: Builder(builder: open.build))),
    ]);
  }
}
