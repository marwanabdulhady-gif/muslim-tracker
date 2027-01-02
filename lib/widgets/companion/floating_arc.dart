import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';
import '../illustrations/base.dart' show IlloColors;
import '../illustrations/crayon_canvas.dart';
import '../illustrations/light_icons.dart';
import 'floating_acts.dart';
import 'floating_paper.dart';
import 'floating_things.dart';

/// Held down, the coach over other apps hangs up a string of four lanterns:
/// the four doors of «خفّف عنك», in the app's own order and words. The phone
/// places the pictures made here (see FloatingArc.kt, which knows the names).
const floatingDoors = {
  'whispers': Color(0xFFE8917F),
  'anger': Color(0xFF7DB0D2),
  'slip': Color(0xFF8DBB8B),
  'worry': Color(0xFFF2B84B),
};

/// A lantern of the string, with air around it for its paper edge.
const floatingLanternSize = Size.square(60);

/// The lantern of a door, [lit] or still dark.
Future<Uint8List> drawFloatingLantern(Color glass, {required bool lit, required double ratio}) async {
  final recorder = ui.PictureRecorder(), canvas = Canvas(recorder);
  canvas
    ..scale(ratio)
    ..translate(2, 2)
    ..scale((floatingLanternSize.width - 4) / 100);
  const ink = Color(0xFF1F2A44), paper = Color(0xFFFFFBF2);
  // the lantern of the prayers' page; its glow is left to the phone
  lanternPainter(glass)(CrayonCanvas(canvas, paper: paper, ink: ink, hand: 1), const Size.square(100), 0, lit ? 1 : 0, const IlloColors(ink: ink, accent: ink, paper: paper, soft: paper));
  final picture = recorder.endRecording();
  final side = (floatingLanternSize.width * ratio).round();
  final image = await picture.toImage(side, side);
  picture.dispose();
  return cutOut(image, ratio, edge: 1.5);
}

/// What the string needs, by the names the phone knows it by.
Map<String, (Widget, Size)> floatingArcWords(AppLocalizations l10n, {required bool her}) => {
      for (final door in floatingDoors.keys) 'door_$door': (FloatingName(l10n.get('rsDoor_$door', her: her)), FloatingName.most),
      'arc_quiet': (FloatingName(l10n.get('arcQuiet'), color: const Color(0xFFDDE3F0), about: 'moon'), FloatingName.most),
      'good_night': (FloatingName(l10n.get('floatGoodNight', her: her), large: true), FloatingName.most),
    };

/// A name on a small strip of paper.
class FloatingName extends StatelessWidget {
  static const most = Size(220, 46);
  final String label;
  final String? about;
  final Color color;
  final bool large, roomy; // more paper under the words
  const FloatingName(this.label, {super.key, this.about, this.color = const Color(0xFFFBF4E2), this.large = false, this.roomy = false});

  @override
  Widget build(BuildContext context) => SizedBox(
        height: large ? 46 : roomy ? 39 : 34,
        child: FloatingCut(
          color: color,
          seed: label.length,
          crayon: false,
          child: Padding(
            padding: EdgeInsets.fromLTRB(large ? 20 : 13, large ? 7 : roomy ? 4 : 3, large ? 20 : 13, large ? 3 : roomy ? 9 : 5),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              if (about != null) ...[FloatingDrawing(about!, size: 17), const SizedBox(width: 6)],
              Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: context.text.titleMedium?.copyWith(color: context.palette.ink, fontWeight: FontWeight.w700, fontSize: large ? 18 : 15.5, height: 1.3)))),
            ]),
          ),
        ),
      );
}
