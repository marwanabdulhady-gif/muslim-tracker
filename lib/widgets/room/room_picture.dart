import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/coach_look.dart';
import '../../logic/room_look.dart';
import '../../providers/preferences_provider.dart';
import '../../services/paper_sounds.dart';
import '../../theme/app_palette.dart';
import '../illustrations/coach.dart';
import '../illustrations/figures.dart';
import '../illustrations/room.dart';
import '../sky/page_scene.dart' show CoachWhole;
import '../ui/crayon.dart';
import '../ui/motion.dart';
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
          Positioned(left: 0, top: 0, child: CustomPaint(size: roomSize, painter: RoomPainter(around: around, hour: 10, minute: 10, water: water, work: work, reading: reading))),
          Positioned(left: 0, top: 0, child: CustomPaint(size: roomSize, painter: RoomLifePainter(around: around, lanterns: lanterns, frame: 12, sheep: false))),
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
    void pick(RoomLook? look) {
      PaperSounds.play(PaperSound.page);
      ref.read(roomLookChoiceProvider.notifier).set(look);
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
          selected: chosen == null,
          child: TapScale(onTap: () => pick(null), child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 46), child: Center(child: name('${l10n.get('roomLookCity')} (${l10n.get('roomLook_${RoomLook.of(ref.watch(cityProvider)).name}')})', chosen == null)))),
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 14, runSpacing: 12, children: [
          for (final look in RoomLook.values)
            Semantics(
              button: true,
              selected: chosen == look,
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
                    name(l10n.get('roomLook_${look.name}'), chosen == look || (chosen == null && now == look)),
                  ]),
                ),
              ),
            ),
        ]),
      ]);
    });
  }
}
