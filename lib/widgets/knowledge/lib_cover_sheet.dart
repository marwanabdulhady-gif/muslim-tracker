import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/library.dart';
import '../../l10n/app_localizations.dart';
import '../../services/photos/photo_store.dart';
import '../../theme/app_palette.dart';
import 'lib_objects.dart';

/// A playlist link brings its name and picture from YouTube, once added; the
/// number of videos stays what was typed, since YouTube gives it only with a key.
Future<void> suggestPlaylistCover(WidgetRef ref, LibItem item) async {
  final card = await youtubePlaylistCard(item.url);
  if (card == null) return;
  final now = ref.read(libraryProvider).where((e) => e.id == item.id).firstOrNull;
  if (now == null || now.cover.isNotEmpty) return;
  ref.read(libraryProvider.notifier).edit(now.copyWith(cover: card.picture, title: now.title.isEmpty ? card.title : null));
}

/// Where an item's cover comes from: a photo, the camera, its link, or for a
/// book a cover found by its name, shown first to be said yes to.
Future<void> showCoverSheet(BuildContext context, WidgetRef ref, LibItem item) => showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => _CoverSheet(item: item),
    );

class _CoverSheet extends ConsumerStatefulWidget {
  final LibItem item;
  const _CoverSheet({required this.item});

  @override
  ConsumerState<_CoverSheet> createState() => _CoverSheetState();
}

class _CoverSheetState extends ConsumerState<_CoverSheet> {
  ({String url, CoverSource from})? _found; // a book cover found, waiting for a yes
  bool _looking = false, _none = false;

  LibItem get _now => ref.watch(libraryProvider).where((e) => e.id == widget.item.id).firstOrNull ?? widget.item;

  void _set(String cover) {
    ref.read(libraryProvider.notifier).edit(_now.copyWith(cover: cover));
    Navigator.pop(context);
  }

  Future<void> _photo(bool camera) async {
    final picked = await ref.read(takePhotoProvider)(camera: camera);
    if (picked == null) return;
    final name = 'cover-${newId()}.jpg';
    await ref.read(photoStoreProvider).keep(libraryPhotos, name, picked);
    if (_now.cover.startsWith('photo:')) await ref.read(photoStoreProvider).delete(libraryPhotos, _now.cover.substring(6));
    if (mounted) _set('photo:$name');
  }

  Future<void> _find() async {
    setState(() => _looking = true);
    final url = await findBookCover(_now.title, _now.author);
    if (mounted) {
      setState(() {
        _looking = false;
        _found = url;
        _none = url == null;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final item = _now;
    final video = youtubeVideo(item.url);
    final photos = ref.watch(photosSupportedProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get('libCover'), style: context.text.headlineSmall?.copyWith(color: p.ink)),
          Text(l10n.get('libCoverLine'), style: context.text.bodyMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 10),
          Center(child: LibObject(item, height: 110)),
          const SizedBox(height: 10),
          if (_found case final found?) ...[
            Text(l10n.get(found.from == CoverSource.openLibrary ? 'libCoverFound' : 'libCoverFoundGoogle'), textAlign: TextAlign.center, style: context.text.bodyMedium?.copyWith(color: p.ink)),
            const SizedBox(height: 6),
            Center(child: SizedBox(height: 120, child: Image.network(found.url, fit: BoxFit.contain, errorBuilder: (context, error, stack) => const SizedBox()))),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              FilledButton(onPressed: () => _set(found.url), child: Text(l10n.get('libCoverUse'))),
              const SizedBox(width: 8),
              TextButton(onPressed: () => setState(() => _found = null), child: Text(l10n.get('cancel'))),
            ]),
          ] else
            Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 6, children: [
              if (photos) OutlinedButton.icon(icon: const Icon(Icons.photo_library_rounded), label: Text(l10n.get('libCoverPhotos')), onPressed: () => _photo(false)),
              if (photos) OutlinedButton.icon(icon: const Icon(Icons.photo_camera_rounded), label: Text(l10n.get('libCoverCamera')), onPressed: () => _photo(true)),
              if (video != null) OutlinedButton.icon(icon: const Icon(Icons.smart_display_rounded), label: Text(l10n.get('libCoverLink')), onPressed: () => _set(youtubeThumb(video))),
              if (youtubePlaylist(item.url) != null)
                OutlinedButton.icon(
                  icon: const Icon(Icons.video_library_rounded),
                  label: Text(l10n.get('libCoverLink')),
                  onPressed: () async {
                    final card = await youtubePlaylistCard(item.url);
                    if (card != null && card.picture.isNotEmpty && mounted) _set(card.picture);
                  },
                ),
              if (item.type == LibType.book)
                OutlinedButton.icon(
                  icon: _looking ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.search_rounded),
                  label: Text(l10n.get('libCoverFind')),
                  onPressed: _looking ? null : _find,
                ),
              if (item.cover.isNotEmpty) TextButton(onPressed: () => _set(''), child: Text(l10n.get('libCoverDrop'), style: TextStyle(color: p.muted))),
            ]),
          if (_none) Padding(padding: const EdgeInsets.only(top: 6), child: Text(l10n.get('libCoverNone'), textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: p.muted))),
        ]),
      ),
    );
  }
}
