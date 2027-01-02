import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/kid_room.dart';
import '../data/home_words.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/coach_look.dart';
import '../logic/companion.dart' show Say;
import '../logic/kid_age.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/looks_provider.dart';
import '../providers/voice_provider.dart';
import '../services/paper_sounds.dart';
import '../services/voice/voice_device.dart';
import '../theme/app_palette.dart';
import '../widgets/family/door_parts.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/coach_figure.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/illustrations/room.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/kid/kid_notes.dart' show BigRound;
import '../widgets/room/majlis.dart' show SlipPaper;
import '../widgets/room/notebook.dart' show InkWord;
import '../widgets/sky/page_scene.dart' show CoachWhole;
import '../widgets/ui/motion.dart';
import 'coach_look_screen.dart';

/// The wardrobe: oneself and the coach side by side before it, and what can be
/// put on as pictures. Nothing to read, nothing to earn, and each thing is on
/// as soon as it's touched. Grown-ups have the long page one word away.
class WardrobeScreen extends ConsumerStatefulWidget {
  final bool guide;
  const WardrobeScreen({super.key, this.guide = false});

  static Future<void> open(BuildContext context, {bool guide = false}) {
    PaperSounds.play(PaperSound.page);
    return Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => WardrobeScreen(guide: guide)));
  }

  @override
  ConsumerState<WardrobeScreen> createState() => _WardrobeScreenState();
}

class _WardrobeScreenState extends ConsumerState<WardrobeScreen> {
  late bool _guide = widget.guide;
  int _part = 0, _plays = 0;
  CoachMood _mood = CoachMood.wave;
  Timer? _calm;
  final _before = <bool, CoachLook>{}; // what each came in wearing

  bool get _child => ref.read(userRoleProvider) == UserRole.child;
  bool get _her => _child ? ref.read(kidRoomProvider).girl ?? false : ref.read(speaksToHerProvider);
  bool get _little => ref.read(kidAgeProvider) == KidAge.little;
  String get _lang => ref.read(localeProvider).languageCode;
  String _w(Say s) => s.of(_lang, her: _her);

  CoachLook _look(bool guide) => guide ? ref.read(coachLookProvider) : (_child ? ref.read(kidWearsProvider) : grownLook(ref.read(myLookProvider), her: _her));

  @override
  void initState() {
    super.initState();
    _rest();
  }

  @override
  void dispose() {
    _calm?.cancel();
    super.dispose();
  }

  void _rest() {
    _calm?.cancel();
    _calm = Timer(const Duration(milliseconds: 2600), () => mounted ? setState(() => _mood = CoachMood.calm) : null);
  }

  void _act(CoachMood mood) {
    setState(() {
      _mood = mood;
      _plays++;
    });
    _rest();
  }

  void _put(CoachLook next) {
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.rustle);
    _before.putIfAbsent(_guide, () => _look(_guide));
    _save(next);
    _act(CoachMood.happy);
  }

  void _save(CoachLook next) {
    if (_guide) return ref.read(coachLookProvider.notifier).set(next);
    _child ? ref.read(kidRoomProvider.notifier).setLook(next.encode()) : ref.read(myLookProvider.notifier).set(next);
  }

  void _back() {
    final was = _before.remove(_guide);
    if (was == null) return;
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.crinkle);
    _save(was);
    _act(CoachMood.calm);
  }

  void _turn(bool guide) {
    if (guide == _guide) return _act(CoachMood.wave);
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.page);
    setState(() {
      _guide = guide;
      _part = 0;
    });
    _act(CoachMood.wave);
    _tell(guide ? wearHe : wearI);
  }

  /// For whoever doesn't read, the name of what was touched is said.
  void _tell(Say s) {
    if (_little && VoiceDevice.supported) unawaited(ref.read(voiceProvider.notifier).speak(_w(s), _lang));
  }

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(coachLookProvider)
      ..watch(kidRoomProvider)
      ..watch(myLookProvider)
      ..watch(kidWearsProvider)
      ..watch(speaksToHerProvider);
    final l10n = AppLocalizations.of(context), media = MediaQuery.of(context), night = ref.watch(ambienceProvider).light.stars, her = _her, look = _look(_guide), own = coachOwn(look, her: her), little = _little, style = her ? FigureStyle.woman : FigureStyle.man;
    final plaits = look.head == CoachLook.plaits, girl = _child && !_guide && her, kid = look.age == CoachAge.kid;
    final head = look.head < 0 ? own.head : look.head, bare = !her && head == CoachLook.heads - 1;
    // a girl in plaits has nothing on her head to change
    final parts = [0, if (!plaits) 1, 2], part = parts.contains(_part) ? _part : 0;
    const ink = Color(0xFF2A3350), teal = Color(0xFF3F8A82);
    final short = media.size.height < 700, tile = short ? 82.0 : 100.0;

    Widget picture(String key, String name, CoachLook worn, bool on, {bool close = false, bool named = true}) => Semantics(
          button: true,
          selected: on,
          label: name,
          excludeSemantics: true,
          child: TapScale(
            key: ValueKey(key),
            onTap: () => _put(worn),
            child: SizedBox(
              width: tile * 0.84,
              child: Column(children: [
                CustomPaint(
                  painter: _Patch(on),
                  child: SizedBox(
                    width: tile * 0.84,
                    height: tile,
                    child: RepaintBoundary(child: CustomPaint(painter: _Still(worn, style, close: close))),
                  ),
                ),
                if (!little && named) SizedBox(height: 20, child: FittedBox(fit: BoxFit.scaleDown, child: Text(name, style: context.text.titleSmall?.copyWith(color: on ? teal : const Color(0xFF5C5140), fontWeight: on ? FontWeight.w800 : FontWeight.w500)))),
              ]),
            ),
          ),
        );

    // what is on now is in sight when the shelf opens
    Widget shelf(String key, List<Widget> things, double high, double each, int on) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9),
          child: SizedBox(
            height: high,
            child: _Shelf(key: ValueKey('$key $_guide'), from: math.max(0, on - 1) * (each + 8), children: [for (final (i, t) in things.indexed) Padding(padding: EdgeInsetsDirectional.only(start: i == 0 ? 0 : 8), child: t)]),
          ),
        );
    Widget pictures(String key, List<Widget> all, [int on = 0]) => shelf(key, all, tile + (little || key == 'scarf' ? 2 : 22), tile * 0.84, on);
    Widget colours(String key, String what, List<Color> from, int chosen, CoachLook Function(int) dressed) => shelf(key, [
          for (final (i, c) in from.indexed)
            Semantics(
              button: true,
              selected: i == chosen,
              label: '$what ${i + 1}',
              child: TapScale(key: ValueKey('$key $i'), onTap: () => _put(dressed(i)), child: SizedBox.square(dimension: 46, child: CustomPaint(painter: ColourDab(c, i == chosen ? teal : const Color(0xFFB79A6A), i == chosen, i)))),
            ),
        ], 48, 46, chosen);

    final rows = switch (part) {
      0 => [
          pictures('wear', [
            for (var i = 0; i < CoachLook.people; i++)
              picture(
                'wear $i',
                l10n.get('lookPerson$i', her: her),
                // what is on now as it is; the coach turns into someone from there,
                // and oneself only changes clothes
                i == look.person ? look : _guide ? look.copyWith(person: i, head: -1, headColor: -1, clothes: -1, skin: -1) : look.copyWith(person: i, clothes: -1, skin: own.skin, head: her ? look.head : head),
                i == look.person,
              ),
          ], look.person),
          colours('cloth', l10n.get('lookClothes', her: her), [own.clothes, ...coachClothes], look.clothes + 1, (i) => look.copyWith(clothes: i - 1)),
        ],
      1 => [
          // what a girl wears on her head is her family's choice, and its colour is hers
          if (!girl)
            pictures('head', [
              for (var i = 0; i < (her ? CoachLook.herHeads : CoachLook.heads); i++) picture('head $i', l10n.get('lookHead$i', her: her), look.copyWith(head: i, headColor: -1), i == head, close: true),
            ], head)
          else
            pictures('scarf', [
              for (var i = -1; i < coachHeads.length; i++) picture('scarf ${i + 1}', '${_w(wearScarf)} ${i + 2}', look.copyWith(headColor: i), i == look.headColor, close: true, named: false),
            ], look.headColor + 1),
          if (!girl && !bare) colours('headColour', l10n.get('lookHeadColor', her: her), [own.headColor, ...coachHeads], look.headColor + 1, (i) => look.copyWith(headColor: i - 1)),
        ],
      _ => [
          pictures('face', [
            picture('glasses 0', _w(wearBare), look.copyWith(glasses: false), !look.glasses, close: true),
            picture('glasses 1', l10n.get('lookGlasses'), look.copyWith(glasses: true), look.glasses, close: true),
            if (!her && !kid) ...[
              Padding(padding: const EdgeInsets.symmetric(horizontal: 4), child: SizedBox(height: tile, child: const VerticalDivider(width: 2, thickness: 1.6, color: Color(0xFFD9C49A)))),
              for (final b in CoachBeard.values) picture('beard ${b.index}', l10n.get('lookBeard${b.index}'), look.copyWith(beard: b), b == look.beard, close: true),
            ],
          ]),
          colours('skin', l10n.get('lookSkin', her: her), coachSkins, own.skin, (i) => look.copyWith(skin: i)),
          if (plaits || bare || !her && !kid && look.beard != CoachBeard.none) colours('hair', l10n.get('lookHair'), coachHairs, own.hair, (i) => look.copyWith(hair: i)),
        ],
    };

    Widget someone(bool guide) {
      final on = guide == _guide, size = on ? 262.0 : 164.0, at = on ? WardrobePainter.first : WardrobePainter.second;
      return AnimatedPositioned(
        key: ValueKey(guide ? 'guide' : 'self'),
        duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false) ? Duration.zero : const Duration(milliseconds: 420),
        curve: Curves.easeInOutCubic,
        left: at.dx - size / 2,
        top: at.dy - size * 0.95,
        width: size,
        height: size + 26,
        child: Semantics(
          button: true,
          selected: on,
          label: _w(guide ? wearHe : wearI),
          excludeSemantics: true,
          child: GestureDetector(
            behavior: on ? HitTestBehavior.deferToChild : HitTestBehavior.opaque,
            onTap: () => _turn(guide),
            child: Column(children: [
              // grows and shrinks with its place as the two change over
              Expanded(
                child: FittedBox(
                  child: CoachWhole(key: ValueKey('$guide ${on ? _plays : 0}'), style: style, look: _look(guide), mood: on ? _mood : CoachMood.calm, size: 262, sits: false),
                ),
              ),
              if (!little)
                SizedBox(
                  height: 26,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(11, 1, 11, 4),
                      decoration: BoxDecoration(color: const Color(0xFFFFFAEC), borderRadius: BorderRadius.circular(8), border: Border.all(color: on ? teal : const Color(0xFFC9AE7C), width: on ? 1.8 : 1)),
                      child: Text(_w(guide ? wearHe : wearI), style: context.text.titleMedium?.copyWith(color: ink, fontWeight: FontWeight.w800, height: 1.25)),
                    ),
                  ),
                ),
            ]),
          ),
        ),
      );
    }

    final changed = _before[_guide] != null && _before[_guide] != look;
    return Stack(children: [
      Positioned.fill(
        child: SceneOver(
          needs: 520,
          least: 800,
          ground: Color.lerp(const Color(0xFFE2B98C), const Color(0xFF6E5A78), night)!,
          painter: (_) => WardrobePainter(night: night),
          things: (_) => [someone(!_guide), someone(_guide)],
          slip: MediaQuery(
            data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(1).clamp(1.0, 1.3))),
            child: CustomPaint(
              painter: const SlipPaper(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(0, 10, 0, 10),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(children: [
                      for (final i in parts)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(end: 8),
                          child: BigRound(
                            key: ValueKey('part $i'),
                            size: 54,
                            lit: i == part ? 1 : 0,
                            inside: SizedBox.square(dimension: 32, child: CustomPaint(painter: WearSign(i, her: her))),
                            label: _w(i == 1 && girl ? wearScarf : wearParts[i]),
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _part = i);
                              _tell(i == 1 && girl ? wearScarf : wearParts[i]);
                            },
                          ),
                        ),
                      const Spacer(),
                      if (changed) BigRound(key: const ValueKey('undo'), size: 44, sign: BigSign.later, color: BigRoundPainter.sand, label: _w(wearBack), onTap: _back),
                      const SizedBox(width: 8),
                      BigRound(key: const ValueKey('done'), size: 54, sign: BigSign.yes, color: BigRoundPainter.green, label: _w(wearDone), onTap: () => Navigator.of(context).maybePop()),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  for (final (i, r) in rows.indexed) ...[if (i > 0) const SizedBox(height: 4), r],
                  if (!_child)
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Center(
                        child: InkWord(_w(wearMore), small: true, color: const Color(0xFF2F6B55), patch: const Color(0xFFE9A93C), onTap: () {
                          if (_guide) return unawaited(CoachLookScreen.open(context));
                          Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CoachLookScreen.of(look: _look(false), her: her, title: _w(wearMine), onChanged: (l) => ref.read(myLookProvider.notifier).set(l))));
                        }),
                      ),
                    ),
                ]),
              ),
            ),
          ),
        ),
      ),
    ]);
  }
}

/// Things in a row, to be drawn along with a finger.
class _Shelf extends StatefulWidget {
  final double from;
  final List<Widget> children;
  const _Shelf({super.key, required this.from, required this.children});
  @override
  State<_Shelf> createState() => _ShelfState();
}

class _ShelfState extends State<_Shelf> {
  late final _at = ScrollController(initialScrollOffset: widget.from);

  @override
  void initState() {
    super.initState();
    // no further than the shelf goes
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted && _at.hasClients && _at.offset > _at.position.maxScrollExtent ? _at.jumpTo(_at.position.maxScrollExtent) : null);
  }

  @override
  void dispose() {
    _at.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(controller: _at, scrollDirection: Axis.horizontal, child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: widget.children));
}

/// Someone trying a thing on, standing still.
class _Still extends CustomPainter {
  final CoachLook look;
  final FigureStyle style;
  final bool close;
  const _Still(this.look, this.style, {required this.close});

  @override
  void paint(Canvas canvas, Size s) {
    final k = math.min(s.width, s.height) / 100 * (close ? 1 : 1.16);
    canvas
      ..save()
      ..clipRect(Offset.zero & s)
      ..translate(s.width / 2 - 50 * k, close ? (s.height - 100 * k) / 2 : s.height - 99 * k)
      ..scale(k);
    coachPainter(style, look: look, close: close, full: !close, sits: false, sky: const Color(0x00000000))(canvas, const Size(100, 100), 0.35, 0, const IlloColors(ink: Color(0xFF2A3350), accent: Color(0xFFE9A93C), paper: Color(0xFFFFFBF2), soft: Color(0x33E2AC48)));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Still old) => old.look != look || old.style != style || old.close != close;
}

/// A soft patch behind what's chosen, and a pencil line around it.
class _Patch extends CustomPainter {
  final bool on;
  const _Patch(this.on);
  @override
  void paint(Canvas canvas, Size s) {
    final r = RRect.fromRectAndRadius((Offset.zero & s).deflate(1.5), const Radius.circular(18));
    canvas
      ..drawRRect(r, Paint()..color = on ? const Color(0xFFCDE5DA) : const Color(0xFFFBF1DA))
      ..drawRRect(r, Sketch.pen(on ? const Color(0xFF3F8A82) : const Color(0xFFD9C49A), width: on ? 2.6 : 1.2));
  }

  @override
  bool shouldRepaint(_Patch old) => old.on != on;
}
