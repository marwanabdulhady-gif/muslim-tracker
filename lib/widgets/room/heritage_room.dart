/// A room of the heritage atlases, shown where the coach's drawn room is.
///
/// The atlases are books of real houses: a page for each place with its room
/// cut open from a corner, its outside, and its things. That cut-open room is
/// what the coach lives in when it is picked: it is turned the same way as the
/// journal's own room and put down on the same floor, so the coach, its
/// corners and its words keep their places over it. The pictures come out of
/// the atlases by `tool/extract_heritage_atlases.py` into `assets/heritage/`,
/// and `lib/data/heritage_rooms.dart` lists them.
library;

import 'package:flutter/material.dart';

import '../../data/heritage_rooms.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../theme/app_palette.dart';
import '../illustrations/room.dart';
import '../journal/paper.dart';
import '../ui/motion.dart';

/// How big the picture is drawn, and where, inside the room's own box of
/// [roomSize].
///
/// The room is cut open towards the reader: its two walls meet at the back and
/// its floor comes to a point in front, where `roomAt(10, 10)` is. The picture
/// is put down with that same point on that same place, as large as fits in the
/// box, so the coach stands on the picture's floor wherever the room puts it.
Rect heritageRect(HeritageRoom room) {
  final near = roomAt(10, 10);
  final k = [
    roomSize.width / room.width,
    roomSize.height / room.height,
    near.dy / (room.nearY * room.height),
    (roomSize.width - near.dx) / ((1 - room.nearX) * room.width),
    near.dx / (room.nearX * room.width),
  ].reduce((a, b) => a < b ? a : b);
  final w = room.width * k, h = room.height * k;
  return Rect.fromLTWH(near.dx - room.nearX * w, near.dy - room.nearY * h, w, h);
}

/// The atlas room as a picture in the room's box, over whatever the app's own
/// paper is. After dark it dims the way the drawn room does.
class HeritageRoomView extends StatelessWidget {
  final HeritageRoom room;
  final Ambience around;
  final double scale; // pixels to a point: how sharp it is drawn
  const HeritageRoomView({super.key, required this.room, required this.around, this.scale = 2});

  @override
  Widget build(BuildContext context) {
    final box = heritageRect(room), night = around.light.stars;
    final cache = (box.width * scale).round().clamp(200, 1600);
    Widget picture() => Image.asset(room.asset, fit: BoxFit.fill, filterQuality: FilterQuality.medium, gaplessPlayback: true, cacheWidth: cache, errorBuilder: (context, error, stack) => const SizedBox.shrink());
    return Stack(clipBehavior: Clip.none, children: [
      Positioned.fromRect(rect: box, child: picture()),
      if (night > 0.02)
        Positioned.fromRect(
          rect: box,
          child: IgnorePointer(
            child: ColorFiltered(
              colorFilter: ColorFilter.mode(Color.lerp(Colors.white, const Color(0xFFB4B2D6), night)!, BlendMode.multiply),
              child: picture(),
            ),
          ),
        ),
    ]);
  }
}

/// One of the atlas rooms as a small picture, for picking one from.
class HeritageRoomThumb extends StatelessWidget {
  final HeritageRoom room;
  final double? width, height;
  const HeritageRoomThumb(this.room, {super.key, this.width, this.height});

  @override
  Widget build(BuildContext context) => Semantics(
        image: true,
        label: room.name(AppLocalizations.of(context)),
        child: Image.asset(room.asset, fit: BoxFit.contain, width: width, height: height, filterQuality: FilterQuality.medium, gaplessPlayback: true, errorBuilder: (context, error, stack) => const SizedBox.shrink()),
      );
}

/// The rooms of the four atlases, a section for each, to pick the one the
/// coach lives in.
class HeritageRoomGallery extends StatelessWidget {
  /// The room already taken, by its id, or null when the drawn room is.
  final String? selected;

  /// Called with the id of the room tapped, or null for the drawn room.
  final ValueChanged<String?> onPick;
  const HeritageRoomGallery({super.key, required this.selected, required this.onPick});

  static const _target = 148.0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), p = context.palette;
    return Scaffold(
      backgroundColor: p.paper,
      appBar: AppBar(
        backgroundColor: p.paper,
        foregroundColor: p.ink,
        title: Text(l10n.get('heritageRoomTitle'), style: context.text.titleLarge?.copyWith(color: p.ink)),
      ),
      body: PaperBackground(
        child: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final cols = ((box.maxWidth - 24) / _target).floor().clamp(2, 5);
            return CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 10),
                    child: Text(l10n.get('heritageRoomNote'), textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: p.muted)),
                  ),
                ),
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                    child: _Card(
                      picture: null,
                      name: l10n.get('sceneOwnRoom'),
                      sub: l10n.get('sceneOwnRoomNote'),
                      on: selected == null,
                      onTap: () => onPick(null),
                    ),
                  ),
                ),
                for (final atlas in HeritageAtlas.values) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                      child: Text(atlas.name(l10n), style: context.text.titleMedium?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
                    ),
                  ),
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
                    sliver: SliverGrid(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: cols, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 1.02),
                      delegate: SliverChildBuilderDelegate(
                        (context, i) {
                          final room = heritageOf(atlas)[i], l = AppLocalizations.of(context);
                          return _Card(picture: room, name: room.name(l), on: selected == room.id, onTap: () => onPick(room.id));
                        },
                        childCount: heritageOf(atlas).length,
                      ),
                    ),
                  ),
                ],
                const SliverToBoxAdapter(child: SizedBox(height: 24)),
              ],
            );
          }),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final HeritageRoom? picture;
  final String name, sub;
  final bool on;
  final VoidCallback onTap;
  const _Card({required this.picture, required this.name, this.sub = '', required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette, room = picture;
    return Semantics(
      button: true,
      selected: on,
      label: name,
      child: TapScale(
        onTap: onTap,
        child: CustomPaint(
          painter: _CardBorder(on ? p.pen : p.border, on ? 2.6 : 1.4),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: room == null
                        ? Icon(Icons.home_outlined, color: p.muted, size: 48)
                        : HeritageRoomThumb(room, width: double.infinity, height: double.infinity),
                  ),
                ),
                const SizedBox(height: 5),
                Text(name, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.2)),
                if (sub.isNotEmpty) Text(sub, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.25)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CardBorder extends CustomPainter {
  const _CardBorder(this.color, this.width);
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
        RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(12)),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = width,
      );

  @override
  bool shouldRepaint(_CardBorder old) => old.color != color || old.width != width;
}
