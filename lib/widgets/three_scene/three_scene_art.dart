/// The drawings of the 3D book («بيوت المرشد») as pictures the app shows and
/// picks from: the fifteen houses, their men and women in their clothes, and
/// the rooms of their houses — painted by the book's own engine
/// (`scene/src/print.ts`) and printed into `assets/three/`.
library;

import 'package:flutter/material.dart';

import '../../data/three_scene.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';
import '../journal/paper.dart';
import '../ui/motion.dart';

/// A country's name in the reader's tongue.
String threeSceneName(ThreeSceneCountry c, AppLocalizations l10n) => l10n.isRtl ? c.ar : c.en;

/// A country's house name in the reader's tongue.
String threeSceneHouse(ThreeSceneCountry c, AppLocalizations l10n) => l10n.isRtl ? c.houseAr : c.houseEn;

/// What its man or its woman wears, in the reader's tongue. The book only
/// names the clothes in Arabic, so the English page keeps the name alone.
String? threeSceneWear(ThreeSceneCountry c, AppLocalizations l10n, {required bool her}) =>
    l10n.isRtl ? (her ? c.wearF : c.wearM) : null;

/// One of the book's pictures.
class ThreeScenePicture extends StatelessWidget {
  const ThreeScenePicture(this.asset, {super.key, this.fit = BoxFit.contain, this.width, this.height, this.label});
  final String asset;
  final BoxFit fit;
  final double? width, height;
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
        label: label,
        image: true,
        child: Image.asset(
          asset,
          fit: fit,
          width: width,
          height: height,
          filterQuality: FilterQuality.medium,
          gaplessPlayback: true,
          errorBuilder: (context, error, stack) => const SizedBox.shrink(),
        ),
      );
}

/// One choice of the book: its picture, its name, and maybe a line under it.
class ThreeSceneChoice {
  final String asset, name;
  final String? subtitle;
  const ThreeSceneChoice(this.asset, this.name, [this.subtitle]);
}

/// A page of the book's drawings, one card each, to pick one from: the room
/// of the coach's house, or the clothes and face of the coach.
class ThreeSceneGallery extends StatelessWidget {
  const ThreeSceneGallery({
    super.key,
    required this.title,
    required this.choices,
    required this.onPick,
    this.selected,
    this.note,
    this.targetWidth = 124,
    this.aspect = 0.58,
  });

  final String title;
  final List<ThreeSceneChoice> choices;

  /// How wide a card wants to be; the grid lays out as many as fit.
  final double targetWidth;

  /// A card's width over its height: tall for a figure, wide for a room.
  final double aspect;

  /// The index of the choice already taken, or null.
  final int? selected;

  /// Called with the index of the card tapped.
  final ValueChanged<int> onPick;

  /// A line above the pictures to explain them.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.paper,
      appBar: AppBar(
        backgroundColor: p.paper,
        foregroundColor: p.ink,
        title: Text(title, style: context.text.titleLarge?.copyWith(color: p.ink)),
      ),
      body: PaperBackground(
        child: SafeArea(
          child: LayoutBuilder(builder: (context, box) {
            final cols = ((box.maxWidth - 28) / targetWidth).floor().clamp(1, 6);
            return CustomScrollView(
              slivers: [
                if (note != null)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
                      child: Text(note!, textAlign: TextAlign.center, style: context.text.bodySmall?.copyWith(color: p.muted)),
                    ),
                  ),
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(14, 4, 14, 24),
                  sliver: SliverGrid(
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: cols,
                      mainAxisSpacing: 12,
                      crossAxisSpacing: 12,
                      childAspectRatio: aspect,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, i) => _card(context, i),
                      childCount: choices.length,
                    ),
                  ),
                ),
              ],
            );
          }),
        ),
      ),
    );
  }

  Widget _card(BuildContext context, int i) {
    final p = context.palette;
    final c = choices[i];
    final on = selected == i;
    return Semantics(
      button: true,
      selected: on,
      label: c.name,
      child: TapScale(
        onTap: () => onPick(i),
        child: CustomPaint(
          painter: _CardBorder(on ? p.pen : p.border, on ? 2.6 : 1.4),
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: ThreeScenePicture(c.asset, label: c.name, width: double.infinity, height: double.infinity),
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  c.name,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.2),
                ),
                if (c.subtitle != null)
                  Text(
                    c.subtitle!,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.25),
                  ),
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
