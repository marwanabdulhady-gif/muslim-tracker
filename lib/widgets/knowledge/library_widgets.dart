import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/library.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/base.dart';
import '../illustrations/scenes.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/inputs.dart';
import '../ui/motion.dart';

/// Ink colors to tell library items apart.
const libColors = [
  Color(0xFF2563EB), Color(0xFF0F766E), Color(0xFF9333EA), Color(0xFFD9467A), //
  Color(0xFFE59A12), Color(0xFF16A34A), Color(0xFF5B5FD6), Color(0xFF9C6B3C),
];

IlloPainterFn libPainter(LibType t) => switch (t) {
      LibType.book => bookPainter,
      LibType.course => coursePainter,
      LibType.series => seriesPainter,
      LibType.podcast => podcastPainter,
    };

/// "My library": the books, courses and series being worked through.
/// Each one has its own animated card, today's count and overall progress.
class LibraryShelf extends ConsumerWidget {
  final bool compact;
  const LibraryShelf({super.key, this.compact = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final items = ref.watch(libraryProvider);
    final active = items.where((e) => !e.finished).toList();
    final finished = items.where((e) => e.finished).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text('📚 ${l10n.get('myLibrary')}', style: context.text.headlineSmall)),
            TapScale(
              onTap: () => showAddLibrarySheet(context, ref),
              child: SketchBorder(
                color: CategoryColors.knowledge,
                width: 1.8,
                seed: 12,
                fill: CategoryColors.knowledge.withValues(alpha: 0.1),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                child: Text('+ ${l10n.get('addToLibrary')}',
                    style: context.text.titleSmall?.copyWith(color: CategoryColors.knowledge)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (items.isEmpty)
          StickyNote(
            angle: -0.01,
            child: Text(l10n.get('libraryEmpty'),
                style: context.text.titleMedium?.copyWith(color: const Color(0xFF3B3320))),
          ),
        for (var i = 0; i < active.length; i++) ...[
          LibraryCard(item: active[i], index: i)
              .animate(delay: (60 * i).ms)
              .fadeIn(duration: 300.ms)
              .slideX(begin: 0.05),
          const SizedBox(height: 12),
        ],
        if (finished.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text('🏅 ${l10n.get('finishedItems')} (${finished.length})',
              style: context.text.titleMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (final f in finished) _FinishedSpine(item: f)],
          ),
        ],
      ],
    );
  }
}

class LibraryCard extends ConsumerWidget {
  final LibItem item;
  final int index;
  const LibraryCard({super.key, required this.item, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final day = dayKey(ref.watch(currentDateProvider));
    final color = libColors[item.color % libColors.length];
    final today = item.unitsOn(day);
    final unit = l10n.get(item.type.unitKey);

    return Transform.rotate(
      angle: index.isEven ? -0.006 : 0.006,
      child: SketchBorder(
        color: color.withValues(alpha: 0.7),
        width: 1.6,
        seed: item.id.hashCode % 97,
        fill: p.card,
        padding: const EdgeInsets.fromLTRB(10, 10, 12, 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Illustration(
                  painter: libPainter(item.type),
                  color: color,
                  size: 64,
                  done: today > 0,
                  period: const Duration(seconds: 3),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.get(item.type.labelKey),
                          style: context.text.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w800)),
                      Text(item.title, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.titleLarge),
                      if (item.author.isNotEmpty)
                        Text('✍ ${item.author}', style: context.text.labelMedium?.copyWith(color: p.muted)),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert_rounded, color: p.muted),
                  onSelected: (v) {
                    final n = ref.read(libraryProvider.notifier);
                    if (v == 'finish') {
                      n.markFinished(item.id, true);
                      Celebration.burst(context);
                    }
                    if (v == 'delete') n.remove(item.id);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'finish', child: Text('🏅 ${l10n.get('markFinished')}')),
                    PopupMenuItem(value: 'delete', child: Text('🗑 ${l10n.get('delete')}')),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 8),
            _ProgressStrip(progress: item.progress, color: color, segments: item.total.clamp(1, 30)),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    '${item.done} / ${item.total} $unit · ${(item.progress * 100).round()}%',
                    style: context.text.labelLarge?.copyWith(color: p.muted),
                  ),
                ),
                Text('${l10n.get('today')}:', style: context.text.titleSmall),
                const SizedBox(width: 6),
                NumberStepper(
                  value: today,
                  max: item.total,
                  color: color,
                  onChanged: (v) {
                    HapticFeedback.selectionClick();
                    final finishedNow = ref.read(libraryProvider.notifier).setUnits(item.id, day, v);
                    if (v > 0) ref.read(dailyEntryProvider.notifier).updateKnowledgeCompleted(true);
                    if (finishedNow) Celebration.burst(context, count: 90);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Progress as a row of little pen-drawn cells that fill in.
class _ProgressStrip extends StatelessWidget {
  final double progress;
  final Color color;
  final int segments;
  const _ProgressStrip({required this.progress, required this.color, required this.segments});

  @override
  Widget build(BuildContext context) {
    final n = segments < 10 ? segments : 20;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: progress),
      duration: AppMotion.ring,
      curve: AppMotion.emphasized,
      builder: (context, v, _) => Row(
        children: List.generate(n, (i) {
          final fill = ((v * n) - i).clamp(0.0, 1.0);
          return Expanded(
            child: Container(
              height: 12,
              margin: const EdgeInsets.symmetric(horizontal: 1),
              decoration: BoxDecoration(
                border: Border.all(color: context.palette.ink.withValues(alpha: 0.45), width: 1),
              ),
              child: FractionallySizedBox(
                alignment: AlignmentDirectional.centerStart,
                widthFactor: fill,
                child: Container(color: color.withValues(alpha: 0.75)),
              ),
            ),
          );
        }),
      ),
    );
  }
}

/// A finished item shown as a book spine with a gold stamp.
class _FinishedSpine extends ConsumerWidget {
  final LibItem item;
  const _FinishedSpine({required this.item});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final color = libColors[item.color % libColors.length];
    return GestureDetector(
      onLongPress: () => ref.read(libraryProvider.notifier).markFinished(item.id, false),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: 96,
            height: 120,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [color, Color.lerp(color, Colors.black, 0.3)!]),
              borderRadius: const BorderRadius.horizontal(right: Radius.circular(6), left: Radius.circular(2)),
              boxShadow: [BoxShadow(color: p.shadow, blurRadius: 6, offset: const Offset(2, 3))],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l10n.get(item.type.labelKey), style: context.text.labelSmall?.copyWith(color: Colors.white70)),
                const Spacer(),
                Text(item.title,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.titleSmall?.copyWith(color: Colors.white, height: 1.15)),
              ],
            ),
          ),
          Positioned(
            top: -10,
            right: -10,
            child: InkStamp(center: '✓', color: p.accent, size: 40, angle: 0.2),
          ),
        ],
      ),
    );
  }
}

/// Sheet to add a book / course / series / podcast.
Future<void> showAddLibrarySheet(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  var type = LibType.book;
  var color = 0;
  final title = TextEditingController();
  final author = TextEditingController();
  final total = TextEditingController();

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final p = context.palette;
        final c = libColors[color];
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('📚 ${l10n.get('addToLibrary')}', style: context.text.headlineSmall),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      for (final t in LibType.values)
                        Expanded(
                          child: TapScale(
                            onTap: () => setState(() => type = t),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 3),
                              child: SketchBorder(
                                color: type == t ? c : p.border,
                                width: type == t ? 2.2 : 1.2,
                                seed: t.index + 5,
                                fill: type == t ? c.withValues(alpha: 0.1) : null,
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Column(
                                  children: [
                                    Illustration(painter: libPainter(t), color: c, size: 52, done: type == t),
                                    Text(l10n.get(t.labelKey), style: context.text.titleSmall),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: title,
                    style: context.text.titleMedium,
                    decoration: InputDecoration(labelText: '✎ ${l10n.get('libTitle')}'),
                  ),
                  TextField(
                    controller: author,
                    style: context.text.titleMedium,
                    decoration: InputDecoration(labelText: '✍ ${l10n.get(type == LibType.book ? 'libAuthor' : 'libBy')}'),
                  ),
                  TextField(
                    controller: total,
                    keyboardType: TextInputType.number,
                    style: context.text.titleMedium,
                    decoration: InputDecoration(
                      labelText: '# ${l10n.fmt('libTotal', {'unit': l10n.get(type.unitKey)})}',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: [
                      for (var i = 0; i < libColors.length; i++)
                        TapScale(
                          onTap: () => setState(() => color = i),
                          child: AnimatedContainer(
                            duration: AppMotion.fast,
                            width: 30,
                            height: 30,
                            decoration: BoxDecoration(
                              color: libColors[i],
                              shape: BoxShape.circle,
                              border: Border.all(color: i == color ? p.ink : Colors.transparent, width: 3),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () {
                      final n = int.tryParse(total.text.trim()) ?? 0;
                      if (title.text.trim().isEmpty || n <= 0) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(l10n.get('libNeedTitleTotal'))));
                        return;
                      }
                      ref.read(libraryProvider.notifier).add(LibItem(
                            id: newId(),
                            type: type,
                            title: title.text.trim(),
                            author: author.text.trim(),
                            total: n,
                            color: color,
                            createdAt: DateTime.now(),
                          ));
                      Navigator.pop(context);
                    },
                    child: Text(l10n.get('addToLibrary')),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    ),
  );
}
