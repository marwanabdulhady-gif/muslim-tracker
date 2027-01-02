import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/three_scene.dart';
import '../l10n/app_localizations.dart';
import '../logic/coach_look.dart';
import '../providers/companion_provider.dart';
import '../providers/rukhsah_provider.dart';
import 'atlas_screen.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach_figure.dart';
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/three_scene/three_scene_art.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/motion.dart';

/// Making the coach one's own: its age, height, body and beard on one page,
/// its clothes on the other. As it looks here, it looks everywhere in the app.
class CoachLookScreen extends ConsumerStatefulWidget {
  /// Someone else to dress than the coach.
  final CoachLook? look;
  final bool her;
  final String? title;
  final ValueChanged<CoachLook>? onChanged;

  const CoachLookScreen({super.key})
      : look = null,
        her = false,
        title = null,
        onChanged = null;

  const CoachLookScreen.of({super.key, required CoachLook this.look, required this.her, required String this.title, required ValueChanged<CoachLook> this.onChanged});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const CoachLookScreen()));

  @override
  ConsumerState<CoachLookScreen> createState() => _CoachLookScreenState();
}

class _CoachLookScreenState extends ConsumerState<CoachLookScreen> {
  bool _clothes = false;
  late CoachLook? _other = widget.look;
  CoachMood _doing = CoachMood.wave;

  /// Opens the book's own drawings of the fifteen countries — the man or the
  /// woman, in that country's clothes — to pick the coach's attire and face.
  void _openScene(BuildContext context, CoachLook look, bool her, ValueChanged<CoachLook> wear) {
    PaperSounds.play(PaperSound.page);
    final l10n = AppLocalizations.of(context);
    final list = threeSceneCountries;
    Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => ThreeSceneGallery(
        title: l10n.get('sceneLookTitle'),
        note: l10n.get('sceneLookNote'),
        targetWidth: 108,
        aspect: 0.56,
        selected: look.person.clamp(0, list.length - 1),
        choices: [
          for (final c in list)
            ThreeSceneChoice(c.personAsset(her: her), threeSceneName(c, l10n), threeSceneWear(c, l10n, her: her)),
        ],
        onPick: (i) {
          wear(look.copyWith(person: list[i].person, head: -1, headColor: -1, clothes: -1, skin: -1));
          Navigator.of(context).maybePop();
        },
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final other = _other;
    final toHer = ref.watch(speaksToHerProvider);
    final her = other == null ? toHer : widget.her;
    final CoachLook look = other ?? ref.watch(coachLookProvider);
    final own = coachOwn(look, her: her);

    void wear(CoachLook next) {
      HapticFeedback.selectionClick();
      PaperSounds.play(PaperSound.check);
      if (other == null) {
        ref.read(coachLookProvider.notifier).set(next);
      } else {
        setState(() => _other = next);
        widget.onChanged!(next);
      }
    }

    Widget part(String title, Widget child) => Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [Text(title, style: context.text.titleMedium?.copyWith(color: p.ink)), const SizedBox(height: 4), child],
          ),
        );

    Widget colours(String what, List<Color> from, int chosen, ValueChanged<int> onPick) => Row(
          children: [
            for (var i = 0; i < from.length; i++)
              Expanded(
                child: Semantics(
                  button: true,
                  selected: i == chosen,
                  label: '$what ${i + 1}',
                  child: TapScale(
                    onTap: () => onPick(i),
                    child: SizedBox(height: 44, child: CustomPaint(painter: _Dab(from[i], i == chosen ? p.pen : p.border, i == chosen, i))),
                  ),
                ),
              ),
          ],
        );

    // small pictures to choose from, three or four in a row
    Widget choices(int n, int chosen, String Function(int) name, CoachLook Function(int) dressed, {bool close = true, bool full = false}) => LayoutBuilder(
          builder: (context, box) => Wrap(
            spacing: n == 4 ? 8 : 10,
            runSpacing: 10,
            children: [
              for (var i = 0; i < n; i++)
                SizedBox(
                  width: n == 4 ? (box.maxWidth - 24) / 4 - 0.01 : (box.maxWidth - 20) / 3 - 0.01,
                  child: Semantics(
                    button: true,
                    selected: i == chosen,
                    label: name(i),
                    child: TapScale(
                      onTap: () => wear(dressed(i)),
                      child: SketchBorder(
                        color: i == chosen ? p.pen : p.border,
                        width: i == chosen ? 2.4 : 1.2,
                        seed: 30 + i,
                        fill: i == chosen ? p.highlighter : p.card,
                        padding: const EdgeInsets.fromLTRB(4, 6, 4, 6),
                        child: ExcludeSemantics(
                          child: Column(children: [
                            // still, so that only the coach above moves
                            TickerMode(
                              enabled: false,
                              child: Illustration(
                                painter: coachPainter(her ? FigureStyle.woman : FigureStyle.man, look: dressed(i), close: close, full: full),
                                color: p.pen,
                                size: n == 4 ? 62 : 76,
                              ),
                            ),
                            Text(name(i), textAlign: TextAlign.center, style: context.text.titleSmall?.copyWith(color: p.ink)),
                          ]),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );

    final bare = !her && (look.head < 0 ? own.head : look.head) == CoachLook.heads - 1;
    return Scaffold(
      backgroundColor: p.paper,
      body: Airy(child: PaperBackground(
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(48, 12, 28, 0),
                child: Column(children: [
                  Text(widget.title ?? l10n.get('lookTitle', her: her), style: context.text.displaySmall?.copyWith(color: p.ink, fontSize: 32)),
                  Semantics(
                    button: true,
                    label: l10n.get('lookMove', her: toHer),
                    child: TapScale(
                      onTap: () => setState(() {
                        final moves = [for (final m in CoachMood.values) if (m != CoachMood.pray || !ref.read(restingProvider)) m];
                        _doing = moves[(_doing.index + 1) % moves.length];
                      }),
                      child: CoachPicture(CoachScene.hello, size: MediaQuery.sizeOf(context).height < 700 ? 150 : 200, doing: _doing, look: other, her: other == null ? null : her),
                    ),
                  ),
                  if (other == null) Text(l10n.get('lookMove', her: her), style: context.text.bodyMedium?.copyWith(color: p.muted)),
                  const SizedBox(height: 8),
                  Row(children: [
                    for (final clothes in [false, true])
                      Expanded(
                        child: Semantics(
                          button: true,
                          selected: clothes == _clothes,
                          child: TapScale(
                            onTap: () {
                              PaperSounds.play(PaperSound.page);
                              setState(() => _clothes = clothes);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                border: Border(
                                    bottom:
                                        BorderSide(color: clothes == _clothes ? p.pen : p.border, width: clothes == _clothes ? 2.6 : 1)),
                              ),
                              child: Text(l10n.get(clothes ? 'lookTabClothes' : 'lookTabBody', her: her),
                                  style: context.text.titleMedium?.copyWith(color: clothes == _clothes ? p.ink : p.muted)),
                            ),
                          ),
                        ),
                      ),
                  ]),
                ]),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsetsDirectional.fromSTEB(48, 0, 28, 12),
                  key: ValueKey(_clothes),
                  children: [
                    if (!_clothes) ...[
                      part(
                        l10n.get('lookAge', her: her),
                        choices(CoachAge.values.length, look.age.index, (i) => l10n.get('lookAge$i', her: her),
                            (i) => look.copyWith(age: CoachAge.values[i]),
                            close: false),
                      ),
                      part(l10n.get('lookSkin', her: her),
                          colours(l10n.get('lookSkin', her: her), coachSkins, own.skin, (i) => wear(look.copyWith(skin: i)))),
                      if (!her && look.age != CoachAge.kid)
                        part(
                          l10n.get('lookBeard'),
                          choices(CoachBeard.values.length, look.beard.index, (i) => l10n.get('lookBeard$i'),
                              (i) => look.copyWith(beard: CoachBeard.values[i])),
                        ),
                      if (!her && (bare || look.age != CoachAge.kid && look.beard != CoachBeard.none))
                        part(
                            l10n.get('lookHair'), colours(l10n.get('lookHair'), coachHairs, own.hair, (i) => wear(look.copyWith(hair: i)))),
                      part(
                        l10n.get('lookHeight', her: her),
                        choices(3, look.height + 1, (i) => l10n.get('lookHeight$i', her: her), (i) => look.copyWith(height: i - 1),
                            close: false, full: true),
                      ),
                      part(
                        l10n.get('lookBuild', her: her),
                        choices(3, look.build + 1, (i) => l10n.get('lookBuild$i', her: her), (i) => look.copyWith(build: i - 1),
                            close: false, full: true),
                      ),
                    ] else ...[
                      part(
                        l10n.get(other == null ? 'lookPerson' : 'lookFrom', her: her),
                        choices(CoachLook.people, look.person, (i) => l10n.get('lookPerson$i', her: her),
                            (i) => look.copyWith(person: i, head: -1, headColor: -1, clothes: -1, skin: -1)),
                      ),
                      if (other == null)
                        Center(
                          child: TextButton(
                            onPressed: () => AtlasScreen.open(context),
                            child: Text(l10n.get('atlasOpen'), style: context.text.titleSmall?.copyWith(color: p.pen)),
                          ),
                        ),
                      Center(
                        child: TextButton.icon(
                          onPressed: () => _openScene(context, look, her, wear),
                          icon: Icon(Icons.photo_library_outlined, color: p.pen),
                          label: Text(l10n.get('sceneOpenLook'), style: context.text.titleSmall?.copyWith(color: p.pen)),
                        ),
                      ),
                      part(
                          l10n.get('lookClothes', her: her),
                          colours(l10n.get('lookClothes', her: her), [own.clothes, ...coachClothes], look.clothes + 1,
                              (i) => wear(look.copyWith(clothes: i - 1)))),
                      part(
                        l10n.get('lookHead', her: her),
                        choices(her ? CoachLook.herHeads : CoachLook.heads, look.head < 0 ? own.head : look.head,
                            (i) => l10n.get('lookHead$i', her: her), (i) => look.copyWith(head: i, headColor: -1)),
                      ),
                      if (!bare)
                        part(
                            l10n.get('lookHeadColor', her: her),
                            colours(l10n.get('lookHeadColor', her: her), [own.headColor, ...coachHeads], look.headColor + 1,
                                (i) => wear(look.copyWith(headColor: i - 1)))),
                      const SizedBox(height: 10),
                      CheckRow(
                        label: l10n.get('lookGlasses'),
                        color: p.pen,
                        checked: look.glasses,
                        onTap: () => wear(look.copyWith(glasses: !look.glasses)),
                      ),
                    ],
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(48, 8, 28, 20),
                child: InkButton(label: l10n.get('lookDone'), onPressed: () => Navigator.of(context).maybePop()),
              ),
            ],
          ),
        ),
      )),
    );
  }
}

/// A dab of colour, ringed by the pen when chosen.
class _Dab extends CustomPainter {
  final Color color, ring;
  final bool chosen;
  final int seed;
  const _Dab(this.color, this.ring, this.chosen, this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide * 0.36;
    canvas.drawCircle(c, r, Paint()..color = color);
    canvas.drawPath(Sketch.circle(c, chosen ? r + 3 : r, seed + 5), Sketch.pen(ring, width: chosen ? 2.6 : 1.1));
  }

  @override
  bool shouldRepaint(_Dab old) => old.color != color || old.ring != ring || old.chosen != chosen;
}
