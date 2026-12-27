import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../l10n/app_localizations.dart';
import '../logic/companion.dart' show Say;
import '../logic/paper_photo.dart';
import '../providers/app_providers.dart' show localeProvider;
import '../theme/app_palette.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/room/notebook.dart';

const _hint = Say('حرّك الدواير لأركان الورقة', 'Move the circles to the corners of the paper'), _hang = Say('علّقها', 'Hang it');

/// The photo of a paper drawing, with its corners marked: they can be moved
/// before the sheet is laid flat. Closing with the flat sheet answers its PNG.
class PaperPhotoScreen extends ConsumerStatefulWidget {
  final XFile photo;
  const PaperPhotoScreen(this.photo, {super.key});

  static Future<Uint8List?> open(BuildContext context, XFile photo) => Navigator.of(context).push(MaterialPageRoute<Uint8List>(builder: (_) => PaperPhotoScreen(photo)));

  @override
  ConsumerState<PaperPhotoScreen> createState() => _PaperPhotoScreenState();
}

class _PaperPhotoScreenState extends ConsumerState<PaperPhotoScreen> {
  ui.Image? _image;
  Pixels? _pixels;
  List<Offset>? _corners;
  int? _held;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  Future<void> _read() async {
    try {
      final image = (await (await ui.instantiateImageCodec(await widget.photo.readAsBytes())).getNextFrame()).image;
      final data = await image.toByteData();
      if (!mounted) return image.dispose();
      final pixels = Pixels(image.width, image.height, data!.buffer.asUint8List());
      setState(() {
        _image = image;
        _pixels = pixels;
        _corners = paperCorners(pixels);
      });
    } catch (e) {
      debugPrint('paper photo: $e');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('photoFailed'))));
      Navigator.of(context).pop();
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _done() async {
    if (_busy) return;
    setState(() => _busy = true);
    final flat = await compute(_flat, (_pixels!, _corners!));
    final buffer = await ui.ImmutableBuffer.fromUint8List(flat.rgba);
    final frame = await (await ui.ImageDescriptor.raw(buffer, width: flat.width, height: flat.height, pixelFormat: ui.PixelFormat.rgba8888).instantiateCodec()).getNextFrame();
    final png = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    if (mounted) Navigator.of(context).pop(png!.buffer.asUint8List());
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode, image = _image, corners = _corners;
    return Scaffold(
      backgroundColor: context.palette.paper,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(children: [
            Text(_hint.of(lang), textAlign: TextAlign.center, style: context.text.titleLarge?.copyWith(color: context.coachInk)),
            const SizedBox(height: 12),
            Expanded(
              child: image == null || corners == null
                  ? const SizedBox.expand()
                  : Center(
                      child: AspectRatio(
                        aspectRatio: image.width / image.height,
                        child: LayoutBuilder(builder: (context, box) {
                          final size = box.biggest;
                          return GestureDetector(
                            onPanDown: (d) {
                              Offset at(int i) => Offset(corners[i].dx * size.width, corners[i].dy * size.height);
                              final near = [0, 1, 2, 3]..sort((a, b) => (at(a) - d.localPosition).distance.compareTo((at(b) - d.localPosition).distance));
                              _held = (at(near.first) - d.localPosition).distance < 70 ? near.first : null;
                            },
                            onPanUpdate: (d) {
                              final i = _held;
                              if (i == null) return;
                              final to = corners[i] + Offset(d.delta.dx / size.width, d.delta.dy / size.height), moved = [...corners]..[i] = Offset(to.dx.clamp(0, 1), to.dy.clamp(0, 1));
                              if (_square(moved)) setState(() => _corners = moved);
                            },
                            child: CustomPaint(size: size, painter: _Frame(image, corners)),
                          );
                        }),
                      ),
                    ),
            ),
            const SizedBox(height: 8),
            Opacity(
              opacity: corners == null || _busy ? 0.4 : 1,
              child: InkWord(_hang.of(lang), on: true, patch: const Color(0xFF6BAA8A), onTap: () => corners == null ? null : _done()),
            ),
          ]),
        ),
      ),
    );
  }

  /// The corners still go round in order.
  static bool _square(List<Offset> c) {
    for (var i = 0; i < 4; i++) {
      final a = c[(i + 1) % 4] - c[i], b = c[(i + 2) % 4] - c[(i + 1) % 4];
      if (a.dx * b.dy - a.dy * b.dx < 0.004) return false;
    }
    return true;
  }
}

Pixels _flat((Pixels, List<Offset>) of) => flatten(of.$1, of.$2);

class _Frame extends CustomPainter {
  final ui.Image image;
  final List<Offset> corners;
  const _Frame(this.image, this.corners);

  @override
  void paint(Canvas canvas, Size size) {
    paintImage(canvas: canvas, rect: Offset.zero & size, image: image, fit: BoxFit.fill, filterQuality: FilterQuality.medium);
    final at = [for (final c in corners) Offset(c.dx * size.width, c.dy * size.height)], sheet = Path()..addPolygon(at, true);
    canvas
      ..drawPath(Path.combine(PathOperation.difference, Path()..addRect(Offset.zero & size), sheet), Paint()..color = const Color(0x77352A40))
      ..drawPath(sheet, strokeP(Colors.white, 3));
    for (final c in at) {
      canvas
        ..drawCircle(c, 15, fillP(const Color(0xCCE9A93C)))
        ..drawCircle(c, 15, strokeP(Colors.white, 3));
    }
  }

  @override
  bool shouldRepaint(_Frame old) => old.corners != corners || old.image != image;
}
