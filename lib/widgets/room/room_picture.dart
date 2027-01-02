import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/three_scene.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/room_look.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../illustrations/coach.dart';
import '../illustrations/figures.dart';
import '../illustrations/room.dart';
import '../sky/page_scene.dart' show CoachWhole;
import '../three_scene/three_scene_art.dart';
import '../ui/crayon.dart';
import '../ui/motion.dart';
import 'heritage_room.dart';
import 'window_seat.dart';

/// The coach's room as one still picture, the way the day left it.
class RoomPicture extends StatelessWidget {
  final Ambience around;
  final FigureStyle figure;
  final CoachLook coach;
  final List<bool> lanterns; // Fajr first
  final int water;
  final double work, reading;
  const RoomPicture({super.key, required this.around, required this.figure, required this.coach, this.lanterns = const [false, false, false, false, false], this.water = 0, this.work = 0, this.reading = 0});

  static const _size = 118.0;

  @override
  Widget build(BuildContext context) {
    final feet = roomAt(5.2, 5.4);
    return FittedBox(
      child: SizedBox.fromSize(
        size: roomSize + const Offset(0, 14),
        child: Stack(clipBehavior: Clip.none, children: [
          // the room of one of the heritage atlases, when it was picked,
          // stands in for the drawn one
          if (around.picture case final room?)
            Positioned.fill(child: HeritageRoomView(room: room, around: around, scale: 3))
          else ...[
            Positioned(left: 0, top: 0, child: CustomPaint(size: roomSize, painter: RoomPainter(around: around, hour: 10, minute: 10, water: water, work: work, reading: reading))),
            Positioned(left: 0, top: 0, child: CustomPaint(size: roomSize, painter: RoomLifePainter(around: around, lanterns: lanterns, frame: 12, sheep: false))),
          ],
          Positioned(left: feet.dx - _size / 2, top: feet.dy - _size * 0.93, child: CoachWhole(style: figure, look: coach, mood: CoachMood.wave, size: _size, sits: false, room: true)),
        ]),
      ),
    );
  }
}

/// Picks whose room it is: each one as a small picture of its window.
class RoomLookPicker extends ConsumerWidget {
  const RoomLookPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), rtl = Directionality.of(context) == TextDirection.rtl;
    final chosen = ref.watch(roomLookChoiceProvider), now = ref.watch(roomLookProvider), around = ref.watch(ambienceProvider);
    final atlasId = ref.watch(heritageRoomChoiceProvider), atlas = ref.watch(heritageRoomProvider);
    void pick(RoomLook? look) {
      PaperSounds.play(PaperSound.page);
      // a drawn room and an atlas' room are two answers to the same question
      ref.read(heritageRoomChoiceProvider.notifier).set(null);
      ref.read(roomLookChoiceProvider.notifier).set(look);
    }
    void pickAtlas(String? id) {
      PaperSounds.play(PaperSound.page);
      ref.read(heritageRoomChoiceProvider.notifier).set(id);
    }

    Widget name(String text, bool on) => CustomPaint(
          painter: on ? SwashPainter(const Color(0xFFE9A93C).withValues(alpha: 0.42), seed: text.length, rtl: rtl) : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
            child: Text(text, textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: context.palette.ink, fontWeight: on ? FontWeight.w800 : FontWeight.w500, height: 1.3)),
          ),
        );

    return LayoutBuilder(builder: (context, box) {
      final wide = (box.maxWidth - 14) / 2;
      return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Semantics(
          button: true,
          selected: atlasId == null && chosen == null,
          child: TapScale(onTap: () => pick(null), child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 46), child: Center(child: name('${l10n.get('roomLookCity')} (${l10n.get('roomLook_${RoomLook.of(ref.watch(cityProvider)).name}')})', atlasId == null && chosen == null)))),
        ),
        const SizedBox(height: 8),
        Semantics(
          button: true,
          label: l10n.get('sceneRoomOpen'),
          child: TapScale(
            onTap: () {
              PaperSounds.play(PaperSound.page);
              final her = ref.read(speaksToHerProvider);
              final list = threeSceneCountries;
              // The first card is the journal's own room: the city's, undecided.
              final at = list.indexWhere((c) => c.room == chosen);
              final picked = atlasId != null ? null : (chosen == null ? 0 : (at < 0 ? null : at + 1));
              final choices = <ThreeSceneChoice>[
                ThreeSceneChoice(her ? threeSceneGuideHers : threeSceneGuideHis, l10n.get('sceneOwnRoom'), l10n.get('sceneOwnRoomNote')),
                for (final c in list)
                  ThreeSceneChoice(c.roomAsset, threeSceneHouse(c, l10n), threeSceneName(c, l10n)),
              ];
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => ThreeSceneGallery(
                  title: l10n.get('sceneRoomTitle'),
                  note: l10n.get('sceneRoomNote'),
                  targetWidth: 240,
                  // a room picture is 760×548 plus two lines of name under it
                  aspect: 1.02,
                  choices: choices,
                  selected: picked,
                  onPick: (i) {
                    pick(i == 0 ? null : list[i - 1].room);
                    Navigator.of(context).maybePop();
                  },
                ),
              ));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: context.palette.highlighter,
                border: Border.all(color: context.palette.pen),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(children: [
                Icon(Icons.photo_library_outlined, color: context.palette.pen),
                const SizedBox(width: 10),
                Expanded(child: Text(l10n.get('sceneRoomOpen'), style: context.text.titleMedium?.copyWith(color: context.palette.ink))),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          button: true,
          label: l10n.get('heritageRoomOpen'),
          child: TapScale(
            onTap: () {
              PaperSounds.play(PaperSound.page);
              Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => HeritageRoomGallery(selected: atlasId, onPick: (id) {
                  pickAtlas(id);
                  Navigator.of(context).maybePop();
                }),
              ));
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: context.palette.highlighter,
                border: Border.all(color: context.palette.pen),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(children: [
                Icon(Icons.photo_size_select_actual_outlined, color: context.palette.pen),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    atlas == null ? l10n.get('heritageRoomOpen') : '${l10n.get('heritageRoomPicked')}: ${atlas.name(l10n)}',
                    style: context.text.titleMedium?.copyWith(color: context.palette.ink),
                  ),
                ),
              ]),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(spacing: 14, runSpacing: 12, children: [
          for (final look in RoomLook.values)
            Semantics(
              button: true,
              selected: atlasId == null && chosen == look,
              label: l10n.get('roomLook_${look.name}'),
              excludeSemantics: true,
              child: TapScale(
                onTap: () => pick(look),
                child: SizedBox(
                  width: wide,
                  child: Column(children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(9),
                      child: SizedBox(width: wide, height: wide * 1.02, child: WindowPicture(around: around.of(look))),
                    ),
                    const SizedBox(height: 2),
                    name(l10n.get('roomLook_${look.name}'), atlasId == null && (chosen == look || (chosen == null && now == look))),
                  ]),
                ),
              ),
            ),
        ]),
      ]);
    });
  }
}
