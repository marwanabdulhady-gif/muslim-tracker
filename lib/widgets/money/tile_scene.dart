import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/tile.dart';
import '../../l10n/app_localizations.dart';
import '../../l10n/tile_words.dart';
import '../../logic/ambience.dart';
import '../../providers/companion_provider.dart' show speaksToHerProvider;
import '../illustrations/room.dart';
import '../room/ink_name.dart';
import 'tile_page.dart' show tileAskProvider;
import 'tile_view.dart';

/// What the open tin looks like: only what is really in it.
TinLook tinLook(Tin t) => (cash: t.of(TinKind.cash).isNotEmpty, gold: t.of(TinKind.gold).isNotEmpty, few: t.of(TinKind.gold).fold(0, (s, i) => s + i.pieces) < 3, shares: t.of(TinKind.shares).isNotEmpty);

/// The floor from close, above the page of «تحت البلاطة»: the tile laid aside,
/// the two tins in the hole, and the cat, who looks away when amounts show.
class TileScene extends ConsumerStatefulWidget {
  final Size size;
  final double edge; // where the notebook begins
  const TileScene({super.key, required this.size, required this.edge});

  @override
  ConsumerState<TileScene> createState() => _TileSceneState();
}

class _TileSceneState extends ConsumerState<TileScene> with TickerProviderStateMixin {
  late final _lid = AnimationController(vsync: this, duration: const Duration(milliseconds: 950));
  late final _fall = AnimationController(vsync: this, duration: const Duration(milliseconds: 820), value: 1);
  bool _shy = false; // just stroked
  Timer? _looks;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  static TileStage _stage(TileView v) => !v.open || v.leaf == TileLeaf.which ? TileStage.shut : (v.whose == Whose.mine ? TileStage.mine : TileStage.ours);

  @override
  void initState() {
    super.initState();
    if (_stage(ref.read(tileViewProvider)) != TileStage.shut) _lid.value = 1;
  }

  @override
  void dispose() {
    _looks?.cancel();
    _lid.dispose();
    _fall.dispose();
    super.dispose();
  }

  void _stroke() {
    HapticFeedback.lightImpact();
    _looks?.cancel();
    setState(() => _shy = true);
    _looks = Timer(const Duration(milliseconds: 1600), () {
      if (mounted) setState(() => _shy = false);
    });
  }

  void _name(TileView v, {Whose? whose, TinKind? kind}) {
    HapticFeedback.selectionClick();
    final to = ref.read(tileViewProvider.notifier);
    if (kind != null) {
      to.state = v.to(TileLeaf.kind, kind: kind);
    } else if (v.open) {
      to.state = v.to(TileLeaf.tin, whose: whose);
    } else {
      ref.read(tileAskProvider)?.call(whose);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(tileViewProvider, (was, now) {
      if (_stage(was ?? const TileView()) != _stage(now)) _still || _stage(now) == TileStage.shut ? _lid.value = 1 : _lid.forward(from: 0);
      if ((was?.puts ?? 0) < now.puts) _still ? _fall.value = 1 : _fall.forward(from: 0);
    });
    final around = ref.watch(ambienceProvider), v = ref.watch(tileViewProvider), tin = ref.watch(tileProvider.select((d) => d.of(v.whose))), stage = _stage(v);
    final w = TileWords(AppLocalizations.of(context), her: ref.watch(speaksToHerProvider)), k = TileScenePainter.fit(widget.size, widget.edge), look = tinLook(tin);
    Widget name(Offset o, String s, VoidCallback onTap) => Positioned(
          left: o.dx * k - 75,
          top: o.dy * k - 24,
          width: 150,
          height: 48,
          // the names of what is inside come up once the lid is open
          child: FadeTransition(opacity: stage == TileStage.shut ? kAlwaysCompleteAnimation : CurvedAnimation(parent: _lid, curve: const Interval(0.72, 1)), child: Center(child: Semantics(button: true, child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: InkName(s))))),
        );
    final mine = stage == TileStage.mine;
    return ClipRect(
      child: Stack(children: [
        Positioned(
          left: 0,
          top: 0,
          width: widget.size.width,
          height: widget.edge + 40,
          child: ExcludeSemantics(
            child: GestureDetector(
              onTapUp: (d) => (TileScenePainter.cat.contains(d.localPosition / k)) ? _stroke() : null,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_lid, _fall]),
                  builder: (context, _) => CustomPaint(
                    painter: TileScenePainter(
                      look: around.look,
                      stage: stage,
                      unit: k,
                      night: around.light.stars,
                      lid: _lid.value,
                      tin: look,
                      label: v.whose == Whose.ours ? tin.label : '',
                      falls: _fall.isAnimating ? TinKindLook.values[v.kind.index] : null,
                      fell: _fall.value,
                      blind: v.peek || _shy,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        if (stage == TileStage.shut) ...[
          name(TileScenePainter.mineAt, w('mine'), () => _name(v, whose: Whose.mine)),
          name(TileScenePainter.oursAt, w('ours'), () => _name(v, whose: Whose.ours)),
        ] else if (v.leaf == TileLeaf.tin) ...[
          if (look.cash) name(mine ? const Offset(50, 150) : const Offset(60, 158), w('cash'), () => _name(v, kind: TinKind.cash)),
          if (look.gold) name(mine ? const Offset(114, 177) : const Offset(140, 176), w('gold'), () => _name(v, kind: TinKind.gold)),
          if (look.shares) name(mine ? const Offset(180, 146) : const Offset(190, 138), w('shares'), () => _name(v, kind: TinKind.shares)),
        ],
      ]),
    );
  }
}
