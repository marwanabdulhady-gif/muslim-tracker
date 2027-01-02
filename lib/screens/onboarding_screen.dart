import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/cities.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/coach_look.dart';
import '../logic/companion.dart';
import '../logic/dialect_profile.dart';
import '../logic/prayer_schedule.dart';
import '../logic/prayer_settings.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/preferences_provider.dart';
import '../services/location_service.dart';
import '../services/paper_sounds.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/companion_card.dart';
import '../widgets/entry/entry_art.dart';
import '../widgets/habit_meta.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/illustrations/flipbook.dart';
import '../widgets/illustrations/room.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/ink_text.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/room/heritage_room.dart';
import '../widgets/room/notebook.dart';
import '../widgets/room/page_marks.dart';
import '../widgets/room/pop_up.dart';
import '../widgets/room/room_beyond.dart';
import '../widgets/room/window_seat.dart';
import '../widgets/settings/coach_dialect_picker.dart' show dialectsFor;
import '../widgets/sky/page_scene.dart' show CoachWhole, RoomStill;
import '../widgets/sky/sky_strip.dart' show coachFigure;
import '../widgets/ui/city_map.dart';
import '../widgets/ui/crayon.dart';
import '../widgets/ui/motion.dart';
import 'coach_look_screen.dart';

/// Where the user is on the way in. Each place asks one thing.
enum _Step { knock, who, name, cares, city, clothes, dialect, tea }

/// The first opening of the app: a way into the coach's room. The user knocks,
/// says who they are by taking their slippers, writes their name on the
/// notebook, lights up what matters to them in the room, opens the window on
/// their city, picks the coach's clothes from the line and how often they'll
/// have tea. Everything can be left for later, and changed in the settings.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> with TickerProviderStateMixin, FlipbookState {
  static final _spot = roomAt(6.3, 6.3); // where the coach stands in the room
  static const _coach = 112.0, _look = Offset(180, 176), _dolly = 2.75;

  AnimationController _move(int ms) => AnimationController(vsync: this, duration: Duration(milliseconds: ms));

  late final _knock = _move(900), _taken = _move(650);
  late final _inside = _move(3400); // the door opens, then the way in
  late final _near = _move(900), _dim = _move(900), _window = _move(950), _curtains = _move(1400), _line = _move(800), _tray = _move(800);
  late final _cover = _move(620); // the notebook, shut, at the end
  late final _lit = {for (final c in Care.values) c: _move(650)};
  late final _scene = Listenable.merge([_inside, _near, _window, _line]);

  _Step _at = _Step.knock;
  bool _straight = false; // only who they are, then in
  bool _walking = false; // through the door
  bool _finishing = false;
  final _name = TextEditingController();
  final _cares = {Care.faith};
  TalkLevel? _talk = TalkLevel.normal; // null: not for now
  bool _citySaid = Hive.box('settings').get('cityId') != null;
  bool _dressed = false, _spoke = false, _allDialects = false;
  double _paper = 172; // how high the leaf of paper is
  CoachMood? _now;
  Timer? _calm;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  bool get _child => ref.read(userRoleProvider) == UserRole.child;
  bool get _arabic => ref.read(localeProvider).languageCode == 'ar';

  List<_Step> get _steps => [
        for (final s in _Step.values)
          if (switch (s) {
            _Step.name || _Step.cares || _Step.clothes || _Step.tea => !_child,
            _Step.dialect => !_child && _arabic,
            _ => true,
          })
            s
      ];

  @override
  void initState() {
    super.initState();
    _lit[Care.faith]!.value = 1;
    // the coach walks once the door is open
    var walks = false;
    _inside.addListener(() {
      final now = _inside.value > 0.62 && _inside.value < 1;
      if (now != walks) setState(() => walks = now);
    });
  }

  @override
  void dispose() {
    _calm?.cancel();
    _name.dispose();
    for (final c in [_knock, _taken, _inside, _near, _dim, _window, _curtains, _line, _tray, _cover, ..._lit.values]) {
      c.dispose();
    }
    super.dispose();
  }

  // --------------------------------------------------------------- moving on

  void _to(AnimationController c, bool there) {
    final end = there ? 1.0 : 0.0;
    if (_still) {
      c.value = end;
    } else if (c.value != end) {
      there ? c.forward() : c.reverse();
    }
  }

  /// Everything goes to where it belongs at this step, from wherever it is.
  void _arrange() {
    final i = _at.index;
    if (!_walking) _to(_inside, i > _Step.who.index);
    _to(_near, _at == _Step.name && !_walking);
    _to(_dim, _at == _Step.cares);
    _to(_window, i >= _Step.city.index && !_walking);
    _to(_curtains, i >= _Step.city.index && !_walking && (_citySaid || _at != _Step.city));
    _to(_line, _at == _Step.clothes);
    _to(_tray, _at == _Step.tea);
  }

  void _go(_Step to) {
    FocusScope.of(context).unfocus();
    _calm?.cancel();
    setState(() {
      _at = to;
      _now = null;
    });
    _arrange();
  }

  void _next() {
    if (_finishing || _walking) return;
    if (_at == _Step.name) {
      final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (name.isNotEmpty) ref.read(companionPrefsProvider.notifier).set(ref.read(companionPrefsProvider).copyWith(name: name, met: true));
    }
    final steps = _steps, i = steps.indexOf(_at);
    if (i == steps.length - 1) {
      _finish();
      return;
    }
    PaperSounds.play(PaperSound.check);
    _go(steps[i + 1]);
  }

  void _back() {
    if (_walking || _finishing) return;
    final steps = _steps, i = steps.indexOf(_at);
    if (i <= 0) return;
    if (_at == _Step.who) _straight = false;
    if (steps[i - 1] == _Step.who) _taken.value = 0;
    _go(steps[i - 1]);
  }

  /// The coach does it for a moment.
  void _react(CoachMood mood) {
    _calm?.cancel();
    setState(() => _now = mood);
    _calm = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _now = null);
    });
  }

  void _knocked() {
    if (_at != _Step.knock) return;
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.rustle);
    if (!_still) _knock.forward(from: 0);
    _go(_Step.who);
  }

  /// The slippers that were taken say who came, and the door opens.
  Future<void> _came(UserRole role) async {
    if (_walking || _finishing || _at.index > _Step.who.index) return;
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.check);
    ref.read(userRoleProvider.notifier).setRole(role);
    if (!_still) _taken.forward(from: 0);
    if (_straight) return _finish();
    final to = _steps[_steps.indexOf(_Step.who) + 1];
    if (_still) return _go(to);
    setState(() {
      _at = to;
      _walking = true;
      _now = null;
    });
    await _inside.forward().orCancel.then((_) {}, onError: (_) {});
    if (!mounted) return;
    setState(() => _walking = false);
    _arrange();
  }

  Future<void> _pickCity(City city) async {
    HapticFeedback.selectionClick();
    if (_curtains.value > 0 && !_still && city.id != ref.read(cityProvider).id) await _curtains.reverse().orCancel.then((_) {}, onError: (_) {});
    if (!mounted) return;
    ref.read(cityProvider.notifier).set(city);
    _cityKept();
  }

  /// The window looks out on the city, so the curtains open.
  void _cityKept() {
    if (!mounted || Hive.box('settings').get('cityId') == null) return;
    ref.invalidate(roomLookProvider);
    setState(() => _citySaid = true);
    _react(CoachMood.happy);
    _arrange();
  }

  Future<void> _otherCity() async {
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, showDragHandle: true, builder: (_) => const _CitySheet());
    _cityKept();
  }

  void _care(Care c) {
    HapticFeedback.selectionClick();
    final on = !_cares.contains(c);
    on ? _cares.add(c) : _cares.remove(c);
    _to(_lit[c]!, on);
    on
        ? _react(switch (c) { Care.faith => CoachMood.dua, Care.family => CoachMood.happy, Care.body => CoachMood.clap, _ => CoachMood.thumb })
        : setState(() {});
  }

  void _wear(int person) {
    HapticFeedback.selectionClick();
    final look = ref.read(coachLookProvider);
    ref.read(coachLookProvider.notifier).set(look.copyWith(person: person, head: -1, headColor: -1, clothes: -1, skin: -1));
    setState(() => _dressed = true);
    _react(CoachMood.proud);
  }

  Future<void> _finish() async {
    if (_finishing) return;
    FocusScope.of(context).unfocus();
    setState(() => _finishing = true);
    if (!_child) {
      ref.read(habitsProvider.notifier).set(habitsFor(_cares, her: ref.read(speaksToHerProvider)));
      final talk = _talk;
      if (talk != null && !_straight) {
        ref.read(remindersProvider.notifier).set(ref.read(remindersProvider).copyWith(talk: talk));
        await letItTalk(context, ref);
      }
      if (!mounted) return;
      // the same cover the app opens with, which turns by itself
      if (!_still) await _cover.forward().orCancel.then((_) {}, onError: (_) {});
    }
    if (mounted) ref.read(onboardedProvider.notifier).complete();
  }

  // ------------------------------------------------------------- the screen

  @override
  Widget build(BuildContext context) {
    ref
      ..watch(userRoleProvider)
      ..listen(cityProvider, (_, __) => _cityKept());
    return PopScope(
      canPop: _at == _Step.knock,
      onPopInvokedWithResult: (popped, _) => popped ? null : _back(),
      child: Scaffold(
        backgroundColor: const Color(0xFFE3D9BF),
        body: LayoutBuilder(builder: (context, box) {
          final size = box.biggest, top = MediaQuery.viewPaddingOf(context).top;
          // the window needs less of the screen than the door and the room
          final low = _at.index >= _Step.city.index && !_walking ? math.max(size.height * 0.33, size.height - 430 * _seat * size.width / 390) : (size.height < 430 ? 0.0 : 172.0);
          final paper = math.max(_paper, low).clamp(60.0, size.height * 0.64);
          final scene = _sceneIn(context, size, top);
          final leaf = _leaf(context, short: size.height < 430);
          return TweenAnimationBuilder(
            tween: Tween(end: size.height - paper),
            duration: _still ? Duration.zero : const Duration(milliseconds: 520),
            curve: Curves.easeInOutCubic,
            builder: (context, edge, _) => Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
              Positioned.fill(child: scene(edge + 8)),
              Positioned(left: 0, right: 0, top: edge, bottom: 0, child: leaf),
              if (_finishing && !_child)
                Positioned.fill(
                  child: SlideTransition(
                    position: _cover.drive(CurveTween(curve: Curves.easeOutCubic)).drive(Tween(begin: const Offset(0, 1.05), end: Offset.zero)),
                    child: CoverFace(ref.watch(companionPrefsProvider).name),
                  ),
                ),
            ]),
          );
        }),
      ),
    );
  }

  static const _seat = 1.25; // how close the window seat is

  /// The words of the coach.
  String _says(AppLocalizations l10n, bool her) {
    if (_walking) return l10n.get('entryWelcome', her: her);
    final name = ref.watch(companionPrefsProvider).name;
    switch (_at) {
      case _Step.knock:
        return l10n.get('entryKnock');
      case _Step.who:
        return l10n.get(_straight ? 'entryStraightWho' : 'entryWho');
      case _Step.name:
        return l10n.get('entryName', her: her);
      case _Step.cares:
        return '${name.isEmpty ? '' : '${l10n.fmt('entryNamed', {'n': name}, her: her)}\n'}${l10n.get('entryCares', her: her)}';
      case _Step.city:
        if (!_citySaid) return l10n.get('entryCity', her: her);
        final city = ref.watch(cityProvider);
        return city.isCustom ? l10n.get('entryCityHere') : l10n.fmt('entryCityIs', {'c': city.name(ref.watch(localeProvider).languageCode)});
      case _Step.clothes:
        return l10n.get('entryClothes', her: her);
      case _Step.dialect:
        return _spoke ? DialectProfile.of(ref.watch(coachDialectProvider)).moodAsk('ar', short: true, her: her) : l10n.get('entryDialect');
      case _Step.tea:
        return l10n.get(_dry ? 'entryTeaFast' : 'entryTea', her: her);
    }
  }

  /// No one is offered a drink in the days of fasting.
  bool get _dry {
    final around = ref.watch(ambienceProvider);
    return around.ramadan || around.fasting;
  }

  // -------------------------------------------------------------- the paper

  Widget _leaf(BuildContext context, {required bool short}) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), says = _says(l10n, her);
    final steps = _steps, pencil = context.pencil;
    // the dialect goes with the clothes, and the knock with the slippers
    final marks = {for (final s in steps) _mark(s)}.toList(), at = marks.indexOf(_mark(_at));
    return RepaintBoundary(
      child: CustomPaint(
        painter: TornLeafPainter(context.isDark),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: MediaQuery.viewPaddingOf(context).bottom),
          child: _Measured(
            onHeight: (h) {
              final high = h + MediaQuery.viewPaddingOf(context).bottom;
              if (mounted && (high - _paper).abs() > 0.5) setState(() => _paper = high);
            },
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(22, 14, 22, 14),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
                    // with the keyboard up there may be room for little more than the cover
                    if (!short) ...[
                    Row(children: [
                      Semantics(
                        label: l10n.fmt('entryStep', {'n': at + 1, 'm': marks.length}),
                        child: CustomPaint(size: Size(15.0 * marks.length, 24), painter: StepsPainter(at, marks.length, context.coachInk, rtl: l10n.isRtl)),
                      ),
                      const Spacer(),
                      if (_at != _Step.knock && !_walking && !_finishing) InkWord(l10n.get('back'), small: true, color: pencil, patch: pencil.withValues(alpha: 0.5), onTap: _back) else const SizedBox(height: 46),
                    ]),
                    Semantics(liveRegion: true, child: Handwritten(says, key: ValueKey(says), color: context.coachInk, writes: true)),
                    const SizedBox(height: 6),
                    ],
                    if (!_walking && !_finishing) ..._answers(context, l10n, her) else const SizedBox(height: 46),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  static int _mark(_Step s) => switch (s) { _Step.knock => _Step.who.index, _Step.dialect => _Step.clothes.index, _ => s.index };

  List<Widget> _answers(BuildContext context, AppLocalizations l10n, bool her) {
    final pencil = context.pencil;
    Widget quiet(String key, VoidCallback onTap) => InkWord(l10n.get(key, her: her), color: pencil, patch: pencil.withValues(alpha: 0.5), onTap: onTap);
    Widget done(String key) => InkWord(l10n.get(key, her: her), on: true, patch: const Color(0xFF6BAA8A), onTap: _next);
    Widget row(List<Widget> words) => Wrap(spacing: 14, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: words);
    final last = _steps.last == _at;
    switch (_at) {
      case _Step.knock:
        return [
          row([
            quiet('entryStraight', () {
              setState(() => _straight = true);
              _go(_Step.who);
            })
          ])
        ];
      case _Step.who:
        return const [SizedBox(height: 46)];
      case _Step.name:
        return [
          ValueListenableBuilder(
            valueListenable: _name,
            builder: (context, name, _) => row([
              if (name.text.trim().isNotEmpty) done('entryThatsMe'),
              quiet('entryLater', () {
                _name.clear();
                _next();
              }),
            ]),
          )
        ];
      case _Step.cares:
        return [
          if (_cramped(context)) row([for (final c in careSpots.keys) InkWord(l10n.get('care_${c.name}', her: her), on: _cares.contains(c), patch: careSpots[c]!.patch, onTap: () => _care(c))]),
          row([done('entryFine'), quiet('entryLater', _next)]),
        ];
      case _Step.city:
        final city = ref.watch(cityProvider), lang = ref.watch(localeProvider).languageCode;
        const near = ['jeddah', 'cairo', 'riyadh'];
        return [
          if (_citySaid) ...[const _PrayerRow(), const SizedBox(height: 6)],
          row([
            InkWord(l10n.get('entryHere'), on: _citySaid && city.isCustom, onTap: () => useMyCity(context, ref)),
            for (final c in [if (_citySaid && !city.isCustom && !near.contains(city.id)) city, for (final id in near) cityById(id)]) InkWord(c.name(lang), on: _citySaid && c.id == city.id, onTap: () => _pickCity(c)),
            InkWord(l10n.get('entryOtherCity'), onTap: _otherCity),
          ]),
          row([if (_citySaid) done(last ? 'startOpen' : 'nsOk') else quiet('entryLater', _next)]),
        ];
      case _Step.clothes:
        return [
          row([
            InkWord(l10n.get('askCoachMore'), onTap: () async {
              await CoachLookScreen.open(context);
              if (mounted) setState(() => _dressed = true);
            }),
            if (_dressed) done('nsOk') else quiet('entryAsIs', _next),
          ])
        ];
      case _Step.dialect:
        final all = dialectsFor(DialectProfile.fromCity(ref.watch(cityProvider)).dialect), current = ref.watch(coachDialectProvider);
        return [
          row([
            for (final d in _allDialects ? all : {...all.take(4), current})
              InkWord(DialectProfile.of(d).label('ar'), on: d == current, onTap: () {
                HapticFeedback.selectionClick();
                ref.read(coachDialectProvider.notifier).set(d);
                setState(() => _spoke = true);
                _react(CoachMood.listen);
              }),
            if (!_allDialects) InkWord(l10n.get('entryOtherDialect'), onTap: () => setState(() => _allDialects = true)),
          ]),
          row([if (_spoke) done('nsOk') else quiet('entryLater', _next)]),
        ];
      case _Step.tea:
        return [
          row([
            for (final level in TalkLevel.values)
              InkWord(l10n.get('talk_${level.name}'), on: _talk == level, onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _talk = level);
                _react(CoachMood.happy);
              }),
          ]),
          row([
            done('startOpen'),
            quiet('nsLater', () {
              setState(() => _talk = null);
              _finish();
            }),
          ]),
        ];
    }
  }

  /// Too little room to write names on the things themselves.
  bool _cramped(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return MediaQuery.textScalerOf(context).scale(1) > 1.35 || size.width < 330 || size.height < 600;
  }

  // -------------------------------------------------------------- the scene

  CoachMood get _mood {
    if (_walking) return _inside.value > 0.62 ? CoachMood.walk : CoachMood.wave;
    if (_now case final now?) return now;
    return switch (_at) {
      _Step.knock || _Step.who => CoachMood.wave,
      _Step.name => CoachMood.write,
      _Step.cares => CoachMood.point,
      _Step.city => _citySaid ? CoachMood.calm : CoachMood.think,
      _Step.clothes => CoachMood.shrug,
      _Step.dialect => CoachMood.listen,
      _Step.tea => _dry ? CoachMood.listen : CoachMood.tea,
    };
  }

  /// What's seen above the paper, for wherever its edge is.
  Widget Function(double edge) _sceneIn(BuildContext context, Size size, double top) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), around = ref.watch(ambienceProvider);
    final dots = MediaQuery.devicePixelRatioOf(context), style = coachFigure(ref), look = ref.watch(coachLookProvider);
    final rtl = l10n.isRtl ? 1.0 : -1.0;
    final coach = CoachWhole(style: style, look: look, mood: _mood, size: _coach, sits: false, room: _inside.value > 0.62);
    final room = _room(around, dots);
    final window = _windowSeat(around, style, look);
    final leaf = RoomStill(size: entryDoor.size, scale: dots.clamp(1.0, 3.0), painter: const LeafPainter());
    const names = [(UserRole.adultMale, 'entryMan'), (UserRole.adultFemale, 'entryWoman'), (UserRole.child, 'child')];
    final cover = _at == _Step.name ? _coverField(context, l10n) : null;
    final cramped = _cramped(context);

    return (edge) => AnimatedBuilder(
          animation: _scene,
          builder: (context, _) {
            final inside = _inside.value, v = Curves.easeInOutCubic.transform(_window.value), w = size.width + 46;
            final opened = Curves.easeInOutCubic.transform((inside / 0.38).clamp(0.0, 1.0)), into = Curves.easeInOutCubic.transform(((inside - 0.62) / 0.38).clamp(0.0, 1.0));
            final near = Curves.easeInOutCubic.transform(_near.value);

            // the door stands on the paper, as large as there's room for
            final d = math.min(size.width / 390, (edge - top * 0.4) / entryFloor), grown = math.max(_dolly, size.width * 1.2 / (entryDoor.width * d));
            final door = Offset(size.width / 2, edge - (entryFloor - entryDoor.center.dy) * d);
            // the room, with the eye a little above the middle of what's seen
            final eye = Offset(size.width / 2, top * 0.5 + (edge - top * 0.5) * 0.51), z = 1.2 * math.min(size.width / 390, edge / 420);
            final mid = Offset.lerp(door, eye, into)!, k = d * (1 + (grown - 1) * into);
            Offset hall(Offset p) => mid + (p - entryDoor.center) * k;
            final zoom = into < 1 ? z * k / (d * grown) : z * (1 + 1.25 * near);
            final seen = Offset.lerp(_look, _spot + const Offset(0, -26), near)!;
            final at = mid - seen * zoom;
            Offset place(Offset p) => at + p * zoom;

            // the coach comes to the door, then leads the way
            final there = entryDoor.center + (_spot - _look) * z / (d * grown);
            final feet = into < 1 ? hall(Offset.lerp(const Offset(180, 584), there, into)!) : place(_spot);
            final high = into < 1 ? (312 + (_coach * z / (d * grown) - 312) * into) * k : _coach * zoom;

            return Stack(clipBehavior: Clip.none, children: [
              if (v < 1)
                Positioned(
                  left: rtl * w * v,
                  top: 0,
                  width: size.width,
                  height: size.height,
                  child: ClipRect(
                    child: Stack(clipBehavior: Clip.none, children: [
                      ExcludeSemantics(
                        child: IgnorePointer(
                          child: Stack(clipBehavior: Clip.none, children: [
                            Positioned(left: at.dx, top: at.dy, width: roomSize.width * zoom, height: roomSize.height * zoom, child: FittedBox(child: room)),
                            if (inside > 0) Positioned(left: feet.dx - high / 2, top: feet.dy - high * 0.95, width: high, height: high, child: FittedBox(child: coach)),
                            if (inside < 1) ..._door(size, d, k, hall, opened, into, leaf, dots),
                          ]),
                        ),
                      ),
                      if (inside == 0) ...[
                        if (_at == _Step.knock)
                          Positioned.fromRect(
                            rect: Rect.fromPoints(hall(entryDoor.topLeft), hall(entryDoor.bottomRight)),
                            child: Semantics(button: true, label: l10n.get('entryKnock'), child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _knocked)),
                          ),
                        for (final (i, (role, name)) in names.indexed) _pair(l10n.get(name), hall(entrySlippers[i]), 98 * d, seen: _at == _Step.who, onTap: () => _came(role)),
                      ],
                      if (_at == _Step.cares && !cramped)
                        for (final MapEntry(key: care, value: spot) in careSpots.entries) _tag(size, place(spot.tag), l10n.get('care_${care.name}', her: her), _cares.contains(care), spot.patch, () => _care(care)),
                      if (cover != null) _handed(size, edge, top, cover),
                    ]),
                  ),
                ),
              if (v > 0) ...[
                Positioned(left: -rtl * w * (1 - v) - 20, top: 0, width: size.width * _seat, height: size.height, child: ExcludeSemantics(child: window(edge + 6))),
                if (_line.value > 0) _clothes(size, top, l10n, her, look.person),
              ],
              if (v > 0 && v < 1) Positioned(left: rtl > 0 ? w * v - 56 : size.width - w * v - 10, top: 0, width: 66, height: size.height, child: const RoomCurtain()),
            ]);
          },
        );
  }

  /// The wall with its open doorway, and the door swinging inwards in it.
  List<Widget> _door(Size size, double d, double k, Offset Function(Offset) hall, double opened, double into, Widget leaf, double dots) {
    // drawn as wide and high as this screen may need, in steps, so it's drawn once
    final wide = ((size.width / d / 100).ceil() + 1) * 100.0, above = ((size.height / d - entryFloor).clamp(0, 4000) / 200).ceil() * 200.0;
    final box = Rect.fromLTRB(195 - wide / 2, -above - 20, 195 + wide / 2, 900);
    final words = AppLocalizations.of(context);
    Positioned at(Rect r, Widget child) => Positioned.fromRect(rect: Rect.fromPoints(hall(r.topLeft), hall(r.bottomRight)), child: child);
    return [
      if (opened < 1)
        at(
          entryDoor,
          ClipPath(
            clipper: const _ArchClip(),
            child: Stack(fit: StackFit.expand, children: [
              ColoredBox(color: const Color(0xFF6A4A3A).withValues(alpha: 0.75 * (1 - opened))),
              Transform(
                alignment: Alignment.centerRight,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, -0.0016)
                  ..rotateY(opened * 1.46),
                child: Stack(fit: StackFit.expand, children: [leaf, if (opened > 0) ColoredBox(color: const Color(0xFF3A2430).withValues(alpha: 0.3 * opened))]),
              ),
            ]),
          ),
        ),
      if (opened == 0)
        at(
          Rect.fromCenter(center: entryKnocker, width: 120, height: 120),
          FlipPaint(page: Listenable.merge([page, _knock]), painter: () => KnockerPainter(_knock, page: page.value, calls: _at == _Step.knock, word: words.get('entryKnocks'), rtl: words.isRtl)),
        ),
      at(box, Opacity(opacity: 1 - ((into - 0.75) / 0.25).clamp(0.0, 1.0), child: RoomStill(size: box.size, scale: (d * dots).clamp(1.0, 2.6), painter: HallPainter(box)))),
      at(const Rect.fromLTWH(0, 0, 390, 844), FittedBox(child: Opacity(opacity: 1 - into, child: CustomPaint(size: const Size(390, 844), painter: SlippersPainter(_taken, _walking || _straight && _finishing ? _mine : null))))),
    ];
  }

  int get _mine => switch (ref.read(userRoleProvider)) { UserRole.adultFemale => 1, UserRole.child => 2, _ => 0 };

  /// A pair of slippers with whose it is above them.
  Widget _pair(String name, Offset at, double wide, {required bool seen, required VoidCallback onTap}) => Positioned(
        left: at.dx - math.max(wide, 60) / 2,
        top: at.dy - 74,
        width: math.max(wide, 60),
        height: 112,
        child: AnimatedOpacity(
          opacity: seen ? 1 : 0,
          duration: _still ? Duration.zero : AppMotion.medium,
          child: IgnorePointer(
            ignoring: !seen,
            child: ExcludeSemantics(
              excluding: !seen,
              child: Semantics(
                button: true,
                label: name,
                excludeSemantics: true,
                child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: Align(alignment: Alignment.topCenter, child: FittedBox(fit: BoxFit.scaleDown, child: _Label(name)))),
              ),
            ),
          ),
        ),
      );

  Widget _tag(Size size, Offset at, String name, bool on, Color patch, VoidCallback onTap) {
    final half = 18 + name.length * 5.0;
    return Positioned(
      left: at.dx.clamp(half, math.max(half, size.width - half)) - 100,
      top: at.dy - 24,
      width: 200,
      height: 48,
      child: Center(
        child: Semantics(button: true, toggled: on, label: name, excludeSemantics: true, child: TapScale(onTap: onTap, child: SizedBox(height: 48, child: Center(widthFactor: 1, child: _Label(name, on: on, patch: patch))))),
      ),
    );
  }

  /// The room as it is now, with what's lit in it.
  Widget _room(Ambience around, double dots) {
    const all = RoomBeyond.rooms;
    final now = DateTime.now();
    return SizedBox.fromSize(
      size: roomSize,
      child: Stack(clipBehavior: Clip.none, children: [
        // from the door the eye reaches further than the walls are drawn
        if (around.picture case final room?) ...[
          Positioned.fill(child: HeritageRoomView(room: room, around: around, scale: (1.7 * dots).clamp(2.0, 5.0))),
        ] else ...[
          Positioned.fill(child: CustomPaint(painter: BeyondWallsPainter(around.light.stars, around.look))),
          Positioned.fill(child: RoomStill(scale: (1.7 * dots).clamp(2.0, 5.0), painter: RoomPainter(around: around, hour: now.hour, minute: now.minute))),
          Positioned(
            left: -roomSize.width,
            top: -roomSize.height,
            width: roomSize.width * all,
            height: roomSize.height * all,
            child: RoomStill(size: roomSize * all, scale: dots.clamp(1.0, 2.0), painter: RoomBeyond(around.light.stars, around.look)),
          ),
          Positioned.fill(
            child: RepaintBoundary(
              child: FlipPaint(page: page, painter: () => RoomLifePainter(around: around, sheep: false, lanterns: List.filled(5, _cares.contains(Care.faith)), frame: _still ? 12 : page.value)),
            ),
          ),
        ],
        Positioned.fill(child: CustomPaint(painter: RoomLightsPainter(_dim, _lit))),
      ]),
    );
  }

  /// The seat by the window, with the curtains behind the coach and the tea
  /// in front.
  Widget Function(double seen) _windowSeat(Ambience around, FigureStyle style, CoachLook look) {
    // both are painted in the window's places, from the coach's corner
    Widget inWindow(Widget child) => Positioned(left: 28, top: -128, width: 390, height: 470, child: child);
    final coach = SizedBox.square(
      dimension: 285,
      child: Stack(clipBehavior: Clip.none, children: [
        inWindow(RepaintBoundary(child: CustomPaint(painter: CurtainsPainter(_curtains)))),
        CoachWhole(style: style, look: look, mood: _mood, size: 285, sits: true),
        inWindow(
          TweenAnimationBuilder(
            tween: Tween<double>(end: (_talk?.perDay ?? 0).toDouble()),
            duration: _still ? Duration.zero : const Duration(milliseconds: 700),
            builder: (context, glasses, _) => FlipPaint(page: page, painter: () => TrayPainter(_tray, glasses: glasses, page: page.value)),
          ),
        ),
      ]),
    );
    return (seen) => WindowSeat(around: around, seen: seen, coach: coach);
  }

  Widget _clothes(Size size, double top, AppLocalizations l10n, bool her, int worn) {
    final k = ClothesLinePainter.unit(size.width), high = ClothesLinePainter.high * k, down = Curves.easeOutBack.transform(_line.value);
    return Positioned(
      left: 0,
      right: 0,
      top: top + 4 - (high + top + 20) * (1 - down),
      height: high,
      child: Stack(children: [
        Positioned.fill(child: RepaintBoundary(child: FlipPaint(page: page, painter: () => ClothesLinePainter(page: page.value, worn: worn, her: her)))),
        Row(children: [
          for (var i = 0; i < CoachLook.people; i++)
            Expanded(
              child: Semantics(
                button: true,
                selected: i == worn,
                label: l10n.get('lookPerson$i', her: her),
                excludeSemantics: true,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _wear(i),
                  child: Align(alignment: Alignment.bottomCenter, child: FittedBox(fit: BoxFit.scaleDown, child: _Label(l10n.get('lookPerson$i', her: her), small: true, on: i == worn, patch: const Color(0xFFE9A93C)))),
                ),
              ),
            ),
        ]),
      ]),
    );
  }

  /// The notebook, handed over to be named.
  Widget _handed(Size size, double edge, double top, Widget cover) {
    final up = Curves.easeOutBack.transform(_near.value), high = math.min((edge - top) * 0.5, 320.0).clamp(150.0, 320.0), wide = high * 0.92;
    return Positioned(
      left: (size.width - wide) / 2,
      top: edge - 14 - high + (high + 60) * (1 - up),
      width: wide,
      height: high,
      child: Transform.rotate(angle: -0.03 * up, child: cover),
    );
  }

  Widget _coverField(BuildContext context, AppLocalizations l10n) => DecoratedBox(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), boxShadow: const [BoxShadow(color: Color(0x77281A24), blurRadius: 18, offset: Offset(3, 9))]),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: FittedBox(
            child: SizedBox(
              width: 294,
              height: 320,
              child: CoverFace(
                '',
                field: ValueListenableBuilder(
                  valueListenable: _name,
                  builder: (context, name, _) => MediaQuery.withNoTextScaling(
                    child: TextField(
                      controller: _name,
                      textAlign: TextAlign.center,
                      textInputAction: TextInputAction.done,
                      textCapitalization: TextCapitalization.words,
                      keyboardAppearance: Brightness.light,
                      cursorColor: const Color(0xFF7A4B2E),
                      inputFormatters: [LengthLimitingTextInputFormatter(24)],
                      onSubmitted: (_) => _next(),
                      style: _nameStyle(l10n, name.text).copyWith(color: const Color(0xFF7A4B2E)),
                      decoration: InputDecoration(
                        isDense: true,
                        filled: false,
                        contentPadding: const EdgeInsets.symmetric(vertical: 8),
                        hintText: l10n.get('companionNameHint'),
                        hintStyle: _nameStyle(l10n, '').copyWith(color: const Color(0x887A6B54)),
                        border: _dotted,
                        enabledBorder: _dotted,
                        focusedBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFE9A93C), width: 2)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  static const _dotted = UnderlineInputBorder(borderSide: BorderSide(color: Color(0x887A6B54), width: 1.4));

  /// Large, and smaller for a long name.
  static TextStyle _nameStyle(AppLocalizations l10n, String name) {
    final rtl = name.isEmpty ? l10n.isRtl : RegExp(r'[\u0600-\u06FF]').hasMatch(name);
    return TextStyle(fontFamily: rtl ? 'Aref Ruqaa' : 'Caveat', fontFamilyFallback: const ['Aref Ruqaa', 'Caveat', 'Marhey'], fontWeight: FontWeight.w700, fontSize: (38.0 * math.min(1, 10 / math.max(1, name.length))).clamp(20, 38), height: 1.3);
  }
}

class _ArchClip extends CustomClipper<Path> {
  const _ArchClip();

  @override
  Path getClip(Size size) => entryArch(Offset.zero & entryDoor.size).transform(Matrix4.diagonal3Values(size.width / entryDoor.width, size.height / entryDoor.height, 1).storage);

  @override
  bool shouldReclip(_ArchClip old) => false;
}

/// A name written on a scrap of paper beside a thing.
class _Label extends StatelessWidget {
  final String name;
  final bool on, small;
  final Color patch;
  const _Label(this.name, {this.on = false, this.small = false, this.patch = const Color(0xFFE2AC48)});

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(color: const Color(0xF0FFF8E6), borderRadius: BorderRadius.circular(small ? 9 : 14)),
        child: TweenAnimationBuilder(
          tween: Tween(end: on ? 1.0 : 0.0),
          duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : AppMotion.medium,
          builder: (context, done, child) => CustomPaint(painter: SwashPainter(patch.withValues(alpha: 0.85), seed: name.length, done: done, rtl: AppLocalizations.of(context).isRtl), child: child),
          child: Padding(
            padding: small ? const EdgeInsets.symmetric(horizontal: 7, vertical: 1) : const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.25,
              child: Text(name, maxLines: 1, style: context.text.titleMedium?.copyWith(fontSize: small ? 13 : 17, height: 1.35, fontWeight: FontWeight.w700, color: const Color(0xFF2A3350))),
            ),
          ),
        ),
      );
}

/// The day's five prayers in the user's city, each at its lantern.
class _PrayerRow extends ConsumerWidget {
  const _PrayerRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), city = ref.watch(cityProvider);
    final s = PrayerSchedule.of(city, DateTime.now(), rules: ref.watch(prayerRulesProvider));
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, (key, at)) in [('fajr', s.fajr), ('dhuhr', s.dhuhr), ('asr', s.asr), ('maghrib', s.maghrib), ('isha', s.isha)].indexed)
          Expanded(
            child: MergeSemantics(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 3),
                child: Column(children: [
                  PageMark.lantern(1),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.get(key), style: context.text.bodySmall?.copyWith(color: context.pencil))),
                  FittedBox(fit: BoxFit.scaleDown, child: Text(TimeOfDay.fromDateTime(at).format(context), style: context.text.titleSmall?.copyWith(color: context.myInk, fontWeight: FontWeight.w700))),
                ]),
              ),
            ).animate(key: ValueKey((city.id, i)), delay: (i * 90).ms).fadeIn(duration: 260.ms).slideY(begin: 0.15),
          ),
      ],
    );
  }
}

/// The map and every city, for one that isn't on the paper.
class _CitySheet extends ConsumerWidget {
  const _CitySheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(cityProvider, (_, __) => Navigator.of(context).maybePop());
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      maxChildSize: 0.94,
      builder: (context, scroll) => ListView(controller: scroll, padding: EdgeInsets.fromLTRB(20, 0, 20, 24 + MediaQuery.viewPaddingOf(context).bottom), children: const [CityMap(height: 200), SizedBox(height: 14), CityPicker()]),
    );
  }
}

/// Tells how high its child came out.
class _Measured extends SingleChildRenderObjectWidget {
  final ValueChanged<double> onHeight;
  const _Measured({required this.onHeight, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderMeasured(onHeight);

  @override
  void updateRenderObject(BuildContext context, _RenderMeasured box) => box.onHeight = onHeight;
}

class _RenderMeasured extends RenderProxyBox {
  ValueChanged<double> onHeight;
  double? _told;
  _RenderMeasured(this.onHeight);

  @override
  void performLayout() {
    super.performLayout();
    if (size.height == _told) return;
    final now = _told = size.height;
    WidgetsBinding.instance.addPostFrameCallback((_) => onHeight(now));
  }
}

/// Takes the city from where the phone is.
Future<void> useMyCity(BuildContext context, WidgetRef ref) async {
  final r = await LocationService.currentCity();
  if (r.city != null) {
    ref.read(cityProvider.notifier).set(r.city!);
  } else if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(AppLocalizations.of(context).get(r.error == LocationError.denied ? 'locationDenied' : 'locationFailed')),
    ));
  }
}

/// Grid of habit cards with their animated illustration and a pen tick.
class HabitGrid extends StatelessWidget {
  final List<HabitMeta> metas;
  final Set<String> selected;
  final ValueChanged<String> onToggle;
  const HabitGrid({super.key, required this.metas, required this.selected, required this.onToggle});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final w = (c.maxWidth - gap * 2) / 3;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final m in metas)
            SizedBox(
              width: w,
              child: TapScale(
                onTap: () => onToggle(m.id),
                child: AnimatedOpacity(
                  duration: AppMotion.medium,
                  opacity: selected.contains(m.id) ? 1 : 0.55,
                  child: SketchBorder(
                    color: selected.contains(m.id) ? m.color : p.border,
                    width: selected.contains(m.id) ? 2 : 1.2,
                    seed: m.id.length,
                    fill: selected.contains(m.id) ? m.color.withValues(alpha: 0.1) : p.card,
                    padding: const EdgeInsets.fromLTRB(6, 8, 6, 8),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Column(
                          children: [
                            Illustration(painter: m.painter, color: m.color, size: 60, done: selected.contains(m.id)),
                            const SizedBox(height: 4),
                            Text(
                              l10n.get(m.labelKey()),
                              textAlign: TextAlign.center,
                              maxLines: 2,
                              style: context.text.titleSmall?.copyWith(height: 1.15),
                            ),
                            if (m.id == Habit.prayer)
                              Text(l10n.get('alwaysOn'), style: context.text.labelSmall?.copyWith(color: p.muted)),
                          ],
                        ),
                        PositionedDirectional(
                          top: -4,
                          end: -2,
                          child: SketchCheckbox(
                            checked: selected.contains(m.id),
                            color: m.color,
                            boxColor: p.ink.withValues(alpha: 0.5),
                            size: 24,
                            seed: m.id.length + 3,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    });
  }
}

/// Wrap of city names written in pen boxes; the chosen one is highlighted.
class CityPicker extends ConsumerWidget {
  const CityPicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final current = ref.watch(cityProvider);
    final l10n = AppLocalizations.of(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        TapScale(
          onTap: () => useMyCity(context, ref),
          child: SketchBorder(
            color: current.isCustom ? p.pen : CategoryColors.knowledge,
            width: current.isCustom ? 2.2 : 1.6,
            seed: 3,
            fill: current.isCustom ? p.highlighter : CategoryColors.knowledge.withValues(alpha: 0.08),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: InkText(
              current.isCustom ? '📍 ${l10n.get('myLocation')}' : '📍 ${l10n.get('useMyLocation')}',
              style: context.text.titleSmall?.copyWith(color: current.isCustom ? p.pen : CategoryColors.knowledge),
            ),
          ),
        ),
        for (final c in cities)
          TapScale(
            onTap: () => ref.read(cityProvider.notifier).set(c),
            child: SketchBorder(
              color: c.id == current.id ? p.pen : p.border,
              width: c.id == current.id ? 2.2 : 1.2,
              seed: c.id.length,
              fill: c.id == current.id ? p.highlighter : null,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Text(
                c.name(lang),
                style: context.text.titleSmall?.copyWith(color: c.id == current.id ? p.pen : p.ink),
              ),
            ),
          ),
      ],
    );
  }
}

/// Today's five prayer times for the chosen city, on a sticky note.
class PrayerTimesPreview extends ConsumerWidget {
  const PrayerTimesPreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final lang = ref.watch(localeProvider).languageCode;
    final city = ref.watch(cityProvider);
    final s = PrayerSchedule.of(city, DateTime.now(), rules: ref.watch(prayerRulesProvider));
    final rows = [
      ('fajr', s.fajr),
      ('dhuhr', s.dhuhr),
      ('asr', s.asr),
      ('maghrib', s.maghrib),
      ('isha', s.isha),
    ];
    String hm(DateTime t) => TimeOfDay.fromDateTime(t).format(context);
    return StickyNote(
      angle: 0.012,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkText('🕌 ${city.name(lang)}', style: context.text.titleLarge?.copyWith(color: const Color(0xFF2E2614))),
          const SizedBox(height: 6),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(l10n.get(r.$1), style: context.text.titleMedium?.copyWith(color: const Color(0xFF2E2614)))),
                  Text(hm(r.$2), style: context.text.titleMedium?.copyWith(color: const Color(0xFF5A4D2A))),
                ],
              ),
            ),
        ],
      ),
    ).animate(key: ValueKey(city.id)).fadeIn(duration: 300.ms).slideY(begin: 0.05);
  }
}
