import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/library.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/library_room_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ai/ai_widgets.dart';
import '../illustrations/base.dart';
import '../illustrations/figures.dart';
import '../illustrations/scenes.dart';
import '../journal/decor.dart';
import '../journal/sketch.dart';
import '../ui/inputs.dart';
import '../ui/cards.dart' show CheckRow;
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';
import '../ui/undo.dart';
import '../journal/ink_text.dart';
import '../../data/docs/plans.dart' show plansProvider;
import '../plans/what_for.dart';
import 'lib_cover_sheet.dart';
import 'lib_objects.dart';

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
      LibType.video => videoPainter,
      LibType.playlist => seriesPainter,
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
            Expanded(child: InkText('📚 ${l10n.get('myLibrary')}', style: context.text.headlineSmall)),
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
            child: Row(
              children: [
                const CoachAvatar(size: 64, mood: CoachMood.read),
                const SizedBox(width: 12),
                Expanded(
                  child: InkText(l10n.get('libraryEmpty'), style: context.text.titleMedium?.copyWith(color: const Color(0xFF3B3320))),
                ),
              ],
            ),
          ),
        for (var i = 0; i < active.length; i++) ...[
          _Found(
            active[i],
            child: LibraryCard(item: active[i], index: i)
                .animate(delay: (60 * i).ms)
                .fadeIn(duration: 300.ms)
                .slideX(begin: 0.05),
          ),
          const SizedBox(height: 12),
        ],
        if (finished.isNotEmpty) ...[
          const SizedBox(height: 4),
          InkText('🏅 ${l10n.get('finishedItems')} (${finished.length})',
              style: context.text.titleMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [for (final f in finished) _Found(f, child: _FinishedSpine(item: f))],
          ),
        ],
      ],
    );
  }
}

/// Brings a card into sight when its thing is touched in the library.
class _Found extends ConsumerStatefulWidget {
  final LibItem item;
  final Widget child;
  const _Found(this.item, {required this.child});
  @override
  ConsumerState<_Found> createState() => _FoundState();
}

class _FoundState extends ConsumerState<_Found> {
  void _show(String? id) {
    final films = const {LibType.video, LibType.playlist, LibType.series, LibType.podcast};
    final it = id == 'films' ? ref.read(libraryProvider).where((b) => films.contains(b.type)).firstOrNull?.id : id;
    if (it != widget.item.id) return;
    // once the page has opened
    Future.delayed(const Duration(milliseconds: 750), () {
      if (mounted) Scrollable.ensureVisible(context, duration: const Duration(milliseconds: 450), curve: Curves.easeOutCubic, alignment: 0.04);
    });
  }

  @override
  void initState() {
    super.initState();
    _show(ref.read(libraryPickProvider));
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(libraryPickProvider, (_, id) => _show(id));
    return widget.child;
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
                // the thing itself, with its cover
                GestureDetector(
                  onTap: () => showCoverSheet(context, ref, item),
                  child: SizedBox(height: 74, child: Center(child: LibObject(item, height: item.type == LibType.book || item.type == LibType.course ? 74 : 54))),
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
                        InkText('✍ ${item.author}', style: context.text.labelMedium?.copyWith(color: p.muted)),
                      ForWhatLine(item),
                      if (cleanLink(item.url) case final link?) ...[
                        const SizedBox(height: 4),
                        LinkChip(link: link, color: color),
                      ],
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Doodle(Icons.more_vert_rounded, color: p.muted),
                  onSelected: (v) {
                    final n = ref.read(libraryProvider.notifier);
                    if (v == 'finish') {
                      n.markFinished(item.id, true);
                      Celebration.burst(context);
                    }
                    if (v == 'delete') offerUndo(ScaffoldMessenger.of(context), l10n, l10n.fmt('removedNamed', {'what': item.title}), n.remove(item.id));
                    if (v == 'link') _editLink(context, ref, item);
                    if (v == 'cover') showCoverSheet(context, ref, item);
                    if (v == 'for') showWhatFor(context, ref, item);
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem(value: 'for', child: InkText('🌱 ${l10n.get('forMenu')}')),
                    PopupMenuItem(value: 'link', child: InkText('🔗 ${l10n.get(item.url.isEmpty ? 'libAddLink' : 'libEditLink')}')),
                    PopupMenuItem(value: 'cover', child: InkText('📷 ${l10n.get('libCover')}')),
                    PopupMenuItem(value: 'finish', child: InkText('🏅 ${l10n.get('markFinished')}')),
                    PopupMenuItem(value: 'delete', child: InkText('🗑 ${l10n.get('delete')}')),
                  ],
                ),
              ],
            ),
            // a video is watched or not: one box, no pages to count
            if (item.type == LibType.video)
              CheckRow(
                label: l10n.get('videoWatched'),
                color: color,
                checked: item.done >= 1,
                onTap: () {
                  HapticFeedback.selectionClick();
                  final seen = item.done >= 1;
                  ref.read(libraryProvider.notifier).setUnits(item.id, day, seen ? 0 : 1);
                  if (!seen) {
                    ref.read(dailyEntryProvider.notifier)
                      ..updateKnowledgeCompleted(true)
                      ..updateRoleTask('usefulVideo', true);
                  }
                },
              )
            else ...[
            const SizedBox(height: 8),
            _ProgressStrip(progress: item.progress, color: color, segments: item.total.clamp(1, 30)),
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  // on one line: it shrinks a little rather than wrap
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      '${item.done} / ${item.total} $unit · ${(item.progress * 100).round()}%',
                      maxLines: 1,
                      style: context.text.labelLarge?.copyWith(color: p.muted),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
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

/// Sheet to add a book / course / series / podcast. What it's for is asked
/// once it's in, unless [forWhat] already says.
Future<void> showAddLibrarySheet(BuildContext context, WidgetRef ref, {LibType start = LibType.book, String forWhat = ''}) async {
  LibItem? put;
  final page = context;
  final l10n = AppLocalizations.of(context);
  var type = start;
  var color = 0;
  final title = TextEditingController();
  final author = TextEditingController();
  final total = TextEditingController();
  final link = TextEditingController();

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
                  InkText('📚 ${l10n.get('addToLibrary')}', style: context.text.headlineSmall),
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
                    decoration: InputDecoration(label: InkText('✎ ${l10n.get('libTitle')}')),
                  ),
                  TextField(
                    controller: author,
                    style: context.text.titleMedium,
                    decoration: InputDecoration(label: InkText('✍ ${l10n.get(type == LibType.book ? 'libAuthor' : 'libBy')}')),
                  ),
                  if (type != LibType.video) TextField(
                    controller: total,
                    keyboardType: TextInputType.number,
                    style: context.text.titleMedium,
                    decoration: InputDecoration(
                      labelText: '# ${l10n.fmt('libTotal', {'unit': l10n.get(type.unitKey)})}',
                    ),
                  ),
                  TextField(
                    controller: link,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    textDirection: TextDirection.ltr,
                    style: context.text.titleMedium,
                    decoration: InputDecoration(label: InkText('🔗 ${l10n.get('libLink')}'), hint: InkText('youtube.com/…')),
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
                      final n = type == LibType.video ? 1 : int.tryParse(total.text.trim()) ?? 0;
                      if (title.text.trim().isEmpty || n <= 0) {
                        ScaffoldMessenger.of(context)
                            .showSnackBar(SnackBar(content: Text(l10n.get('libNeedTitleTotal'))));
                        return;
                      }
                      final url = link.text.trim();
                      if (url.isNotEmpty && cleanLink(url) == null) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('libBadLink'))));
                        return;
                      }
                      final address = url.isEmpty ? '' : cleanLink(url).toString();
                      final added = LibItem(
                        id: newId(),
                        type: type,
                        title: title.text.trim(),
                        author: author.text.trim(),
                        total: n,
                        color: color,
                        createdAt: DateTime.now(),
                        url: address,
                        forWhat: forWhat,
                        // a YouTube video brings its own picture
                        cover: type == LibType.video && youtubeVideo(address) != null ? youtubeThumb(youtubeVideo(address)!) : '',
                      );
                      ref.read(libraryProvider.notifier).add(added);
                      put = added;
                      // a playlist's picture comes from YouTube, without a key
                      if (youtubePlaylist(address) != null) suggestPlaylistCover(ref, added);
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
  // with no plan to put it under there's nothing to ask
  if (put != null && forWhat.isEmpty && page.mounted && ref.read(plansProvider).any((p) => !p.inDrawer)) await showWhatFor(page, ref, put!);
}


/// A tappable link on a library card; opens in the browser or the right app.
class LinkChip extends StatelessWidget {
  final Uri link;
  final Color color;
  const LinkChip({super.key, required this.link, required this.color});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Semantics(
      link: true,
      label: link.host,
      child: TapScale(
        onTap: () async {
          final ok = await launchUrl(link, mode: LaunchMode.externalApplication);
          if (!ok && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('libLinkFailed'))));
          }
        },
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: color.withValues(alpha: 0.5)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            const InkText('🔗', style: TextStyle(fontSize: 12)),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                link.host.replaceFirst('www.', ''),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.ltr,
                style: context.text.labelMedium?.copyWith(color: color, fontWeight: FontWeight.w700, decoration: TextDecoration.underline),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

Future<void> _editLink(BuildContext context, WidgetRef ref, LibItem item) async {
  final l10n = AppLocalizations.of(context);
  final c = TextEditingController(text: item.url);
  final saved = await showDialog<String>(
    context: context,
    builder: (d) => AlertDialog(
      title: InkText('🔗 ${l10n.get('libLink')}'),
      content: TextField(
        controller: c,
        autofocus: true,
        keyboardType: TextInputType.url,
        autocorrect: false,
        textDirection: TextDirection.ltr,
        decoration: const InputDecoration(hintText: 'youtube.com/…'),
      ),
      actions: [
        if (item.url.isNotEmpty) TextButton(onPressed: () => Navigator.pop(d, ''), child: Text(l10n.get('delete'))),
        TextButton(onPressed: () => Navigator.pop(d), child: Text(l10n.get('cancel'))),
        FilledButton(onPressed: () => Navigator.pop(d, c.text), child: Text(l10n.get('save'))),
      ],
    ),
  );
  if (saved == null) return;
  final t = saved.trim();
  if (t.isNotEmpty && cleanLink(t) == null) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('libBadLink'))));
    return;
  }
  ref.read(libraryProvider.notifier).edit(item.copyWith(url: t.isEmpty ? '' : cleanLink(t).toString()));
}
