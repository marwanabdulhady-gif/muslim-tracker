import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../providers/companion_provider.dart';
import '../../screens/room_home.dart' show roomPageProvider;

import '../../theme/app_palette.dart';
import '../illustrations/base.dart';
import '../illustrations/crayon_canvas.dart';
import '../ui/motion.dart';

/// The way back to the whole room: a little wooden door standing just above
/// the notebook's tabs, on the right where the thumb is, its name on a plaque.
class RoomDoor extends StatelessWidget {
  static const size = Size(64, 80);

  /// The gap kept between the door and the notebook's tabs, so the open tab,
  /// lifted on the row's curve, never reaches the door.
  static const clear = 12.0;
  final String label;
  final VoidCallback onTap;
  const RoomDoor({super.key, required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: TapScale(
          onTap: onTap,
          scale: 0.94,
          child: SizedBox.fromSize(
            size: size,
            child: CustomPaint(
              painter: const _Door(),
              child: Align(
                alignment: const Alignment(0, 0.08),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9),
                  child: CustomPaint(
                    painter: const _Slip(),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(5, 2, 5, 3),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        // "room" over the name, when there is one
                        child: Text(label, maxLines: 2, textAlign: TextAlign.center, style: context.text.labelLarge?.copyWith(color: const Color(0xFF2A3350), fontWeight: FontWeight.w800, height: 1.15)),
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

/// The door's plaque: whose room it is, or just the room.
String roomDoorName(AppLocalizations l10n, WidgetRef ref) {
  final name = ref.watch(companionPrefsProvider).name.trim();
  return name.isEmpty ? l10n.get('roomDoor') : l10n.fmt('roomDoorOf', {'name': name});
}

/// The same door on a page of its own, like the mushaf or the drawings: it
/// closes the page and goes all the way back to the room.
class RoomDoorHome extends ConsumerWidget {
  const RoomDoorHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => RoomDoor(
        label: roomDoorName(AppLocalizations.of(context), ref),
        onTap: () {
          Navigator.of(context).popUntil((r) => r.isFirst);
          ref.read(roomPageProvider.notifier).state = 'room';
        },
      );
}

/// A small arched wooden door in its cream frame, ajar enough to show light.
class _Door extends CustomPainter {
  const _Door();

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas,
        paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 0);
    Path arch(double inset) {
      final w = s.width - inset * 2, top = inset + w * 0.42;
      return Path()
        ..moveTo(inset, s.height)
        ..lineTo(inset, top)
        ..arcToPoint(Offset(s.width - inset, top),
            radius: Radius.circular(w / 2))
        ..lineTo(s.width - inset, s.height)
        ..close();
    }

    c.drawPath(arch(0), fillP(const Color(0xFFF1E2C2))); // the frame
    c.drawPath(arch(4), fillP(const Color(0xFFB57A45))); // the wood
    {
      final plank = Paint()
        ..color = const Color(0x553B2A22)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1;
      for (final x in [0.36, 0.64]) {
        canvas.drawLine(Offset(s.width * x, s.height * 0.32),
            Offset(s.width * x, s.height - 2), plank);
      }
      // a little window of warm light at the top
      c.drawCircle(Offset(s.width / 2, s.height * 0.3), s.width * 0.12,
          fillP(const Color(0xFFF6D77A)));
    }
    c.drawCircle(Offset(s.width * 0.76, s.height * 0.72), 2.8,
        fillP(const Color(0xFFE9B949))); // the knob
  }

  @override
  bool shouldRepaint(_Door old) => false;
}

/// A scrap of paper with the door's name, pinned beside it.
class _Slip extends CustomPainter {
  const _Slip();

  @override
  void paint(Canvas canvas, Size s) {
    final c = CrayonCanvas(canvas,
        paper: const Color(0xFFFFF8E6), ink: const Color(0xFF3B2A22), hand: 1);
    canvas.save();
    canvas.translate(s.width / 2, s.height / 2);
    canvas.rotate(-0.05);
    canvas.translate(-s.width / 2, -s.height / 2);
    c.drawPath(
        Path()
          ..addRRect(RRect.fromRectAndRadius(
              Offset.zero & s, const Radius.circular(4))),
        fillP(const Color(0xFFFFF3D6)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Slip old) => false;
}
