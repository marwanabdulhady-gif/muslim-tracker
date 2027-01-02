import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/gamiya.dart';
import '../data/docs/season_jar.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/page_lines.dart';
import '../logic/merged_pages.dart';
import '../logic/companion.dart' show pleased;
import '../data/together_lines.dart';
import '../factories/section_factory.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/day_score.dart' show fardPrayers;
import '../logic/day_talk.dart' show TalkLine;
import '../logic/next_step.dart';
import '../logic/period_summary.dart' show Period;
import '../logic/prayer_schedule.dart';
import '../logic/month_page.dart' show planOpenProvider;
import '../logic/room_look.dart';
import '../logic/room_map.dart';
import '../logic/room_own.dart';
import '../logic/season_life.dart';
import '../logic/coach_sounds.dart';
import '../logic/together.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/garden_provider.dart';
import '../data/docs/house.dart';
import '../data/family/presence.dart' show majlisLive;
import '../providers/library_room_provider.dart';
import '../providers/majlis_provider.dart';
import '../providers/mosque_provider.dart';
import '../widgets/family/door_parts.dart' show DoorWords, KnockLines;
import 'hara_screen.dart';
import 'mosque_screen.dart';
import 'opening_screen.dart' show OpeningCover;
import '../widgets/room/whole_house.dart';
import '../widgets/room/ink_name.dart';
import '../widgets/room/majlis.dart';
import '../providers/next_step_provider.dart';
import '../services/paper_sounds.dart';
import '../services/start_times.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/family/gamiya_page.dart';
import '../widgets/family/gamiya_scene.dart';
import '../widgets/family/season_page.dart';
import '../widgets/money/tile_scene.dart';
import '../widgets/money/tile_view.dart' show tileBack;
import '../data/docs/library.dart' show libraryProvider;
import '../widgets/ai/next_step_card.dart';
import '../widgets/companion/companion_card.dart' show openToday;
import '../logic/farm.dart';
import '../widgets/garden/farm_card.dart';
import '../widgets/garden/garden_card.dart' show StepDots, gardenColor;
import 'garden_screen.dart';
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/flipbook.dart';
import '../widgets/illustrations/room.dart';
import '../widgets/illustrations/sheep_pet.dart';
import '../widgets/journal/decor.dart' show OnPage;
import '../widgets/periods/period_views.dart';
import '../logic/pin_idea.dart';
import '../logic/tab_layout.dart';
import '../widgets/room/room_door.dart';
import '../widgets/room/day_page.dart';
import '../widgets/room/tabs_sheet.dart';
import '../widgets/room/index_page.dart';
import '../widgets/room/journal_page.dart';
import '../widgets/room/nook_card.dart';
import '../widgets/room/notebook.dart';
import '../widgets/room/page_marks.dart';
import '../widgets/room/pop_up.dart';
import '../widgets/room/calm_eye.dart';
import '../widgets/room/room_beyond.dart';
import '../widgets/room/window_seat.dart';
import '../widgets/sky/coach_stage.dart' show answerTo, worshipIn;
import '../widgets/sky/page_scene.dart';
import '../widgets/sky/sky_strip.dart' show SkySpeech, coachFigure;
import '../widgets/ui/motion.dart';
import 'doodle_screen.dart';
import 'together_screen.dart';
import 'wardrobe_screen.dart';
import '../data/home_words.dart' show wearChange;

/// Whether the notebook's cover has been turned since the app started.
final bookOpenProvider = StateProvider<bool>((ref) => false);

/// Away for longer than this, the user comes back to the seat by the window.
const awhile = Duration(minutes: 10);

/// Whether today is shown as a list, rather than as the room.
final dayListProvider = StateProvider<bool>((ref) => false);

/// The page the room is asked to open from outside it, such as 'prayer' from a
/// tapped notification, or 'book' and 'room' for the window seat and the whole
/// room; null once it's open.
final roomPageProvider = StateProvider<String?>((ref) => null);

/// Where the user is: on the seat by the window with the day's page, at a
/// corner of the room with its page, or looking around with the notebook down.
/// The rooms of the house.
enum _Hall { room, library, majlis }

enum _Place { window, corner, around }

/// The home: sitting beside the coach by the window over the garden, with the
/// notebook open. Its tabs lead to the corners of the room, and the eye goes
/// along; put down, the room is all around. What is done together is done right
/// there.
class RoomHome extends ConsumerStatefulWidget {
  final VoidCallback onInsights, onSettings;
  const RoomHome({super.key, required this.onInsights, required this.onSettings});

  /// The app has opened, on the whole room; set back to open it afresh.
  static bool opened = false;

  @override
  ConsumerState<RoomHome> createState() => _RoomHomeState();
}

class _RoomHomeState extends ConsumerState<RoomHome> with TickerProviderStateMixin, FlipbookState {
  static const _whole = Offset(192, 166), _close = 1.85, _around = 1.8, _coach = 112.0;
  static final _spot = roomAt(3.9, 6.0); // where the coach is when nothing's going on

  late final _cover = AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));
  late final _turn = AnimationController(vsync: this, duration: const Duration(milliseconds: 850)); // of the head: 0 the window, 1 the room
  late final _cam = AnimationController(vsync: this, duration: const Duration(milliseconds: 950), value: 1);
  late final _walk = AnimationController(vsync: this, value: 1)..addStatusListener((_) => _redraw());
  late final _fly = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));

  /// The rooms of the house: the one the app is in, and the library beside it.
  static const _wholeLib = Offset(160, 153), _shelvesLook = Offset(118, 126), _filmsLook = Offset(236, 128), _aroundLib = 1.5, _closeLib = 1.62;
  late final _cross = AnimationController(vsync: this, duration: const Duration(milliseconds: 720), value: 1); // from one to the other
  _Hall _in = _Hall.room;
  bool _crossed = true;

  /// «تحت البلاطة»: the tile goes up, and then the floor is seen from close.
  late final _tile = AnimationController(vsync: this, duration: const Duration(milliseconds: 1250), value: 1);
  String? _shown; // the section whose page is open
  bool get _onTile => _place == _Place.corner && (_page ?? _shown) == 'money' && ref.read(pagePartProvider('money')) == 'tile';
  final _houseKey = GlobalKey<WholeHouseState>();
  bool _far = false; // the whole house is seen, from outside
  bool get _lib => _in == _Hall.library;
  bool get _sitting => _in == _Hall.majlis;
  static final _wholeMajlis = Offset(197, 158), _tableLook = Offset(186, 190), _majlisDoor = roomAt(9.3, 4.4);
  _Place _place = _Place.window;
  Offset _from = _spot, _to = _spot, _lookFrom = _whole, _lookTo = _whole;
  double _zoomFrom = _around, _zoomTo = _around;
  RoomNook? _at;
  String? _page; // the section that's open in the corner
  bool _wide = false; // the whole section, rather than its short page
  bool _index = false; // the contents page
  String? _seen; // the page last counted as opened
  bool _lifted = false; // the notebook slid up over the room, by scrolling its page
  bool _writing = false;
  Deed? _with; // being done together now
  String? _fard; // the prayer it is
  DateTime _since = DateTime(0), _told = DateTime(0);
  CoachMood? _now;
  String? _says;
  int? _lighting, _petted; // the lantern a spark is flying to; the page the cat was stroked on
  int _said = 0;
  final _pen = FocusNode(); // the day's writing line
  Timer? _opening, _hush, _then, _sound;
  bool _paced = false; // what it does now has a sound, and keeps its pace
  int _plays = 0;

  bool get _still => MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  Offset get _feet => Offset.lerp(_from, _to, Curves.easeInOut.transform(_walk.value))!;
  double get _near => Curves.easeInOutCubic.transform(_cam.value);
  Offset get _lookSet => Offset.lerp(_lookFrom, _lookTo, _near)!;
  double get _zoomSet => _zoomFrom + (_zoomTo - _zoomFrom) * _near;

  /// Where the eye is: where it was sent, and as far as a finger moved it.
  Offset get _look => _lookSet + _hand.at;
  double get _zoom => _zoomSet * _hand.zoom;
  late final _hand = CalmEye(this)..reach = _reach;
  (Offset, DateTime) _tap = (Offset.zero, DateTime(0));
  Timer? _once; // a touch from close by, waiting for a second one
  bool _farField = false; // come out through the window, on to the land
  late final _out = AnimationController(vsync: this, duration: const Duration(milliseconds: 560)); // to the glass
  late final _radio = AnimationController(vsync: this, duration: const Duration(milliseconds: 3000), value: 1); // the radio, as it comes
  bool _farOpen = false; // stepped back with two fingers: the country house is still open

  /// How far a finger may move the eye in the room it is in.
  Rect _reach(double zoom) {
    final set = _lookSet, more = 1 - 1 / zoom;
    if (_place != _Place.around) return const Rect.fromLTRB(-26, -18, 26, 18);
    final all = _sitting ? const Rect.fromLTRB(150, 110, 236, 210) : _lib ? const Rect.fromLTRB(118, 110, 246, 210) : const Rect.fromLTRB(96, 120, 266, 252);
    final r = Rect.fromLTRB(all.left - 90 * more, all.top - 80 * more, all.right + 90 * more, all.bottom + 50 * more).shift(-set);
    return Rect.fromLTRB(math.min(0, r.left), math.min(0, r.top), math.max(0, r.right), math.max(0, r.bottom));
  }

  /// Let go of: it glides on. By an open page it goes back to what it's about.
  void _letGo(ScaleEndDetails d, double z) {
    final around = _place == _Place.around;
    if (around && _hand.away && ref.read(userRoleProvider) != UserRole.child && !_index && _crossed) {
      _hand.goHome(still: _still);
      return _seeHouse(open: true);
    }
    _hand.free(-d.velocity.pixelsPerSecond / z, home: !around, still: _still);
  }

  /// The whole room is there to be looked at, and lives on a while longer
  /// than a page that is read.
  bool _watched = false;
  void _watch(bool on) {
    if (on == _watched) return;
    _watched = on;
    on ? Flipbook.watch() : Flipbook.unwatch();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  void _run(AnimationController c) => _still ? c.value = 1 : c.forward(from: 0);

  /// Back after a while, it's the seat by the window again.
  late final AppLifecycleListener _life;
  DateTime? _gone;

  @override
  void initState() {
    super.initState();
    // The app opens on the whole room, as if it had already turned to it;
    // back from the statistics or the settings, it is the day's page again.
    if (!RoomHome.opened) {
      RoomHome.opened = true;
      _place = _Place.around;
      _turn.value = 1;
    }
    _life = AppLifecycleListener(
      onHide: () => _gone = DateTime.now(),
      onShow: () {
        // back after a while, the app opens on the room again
        if (_gone != null && _with == null && DateTime.now().difference(_gone!) > awhile) _place == _Place.around ? null : _move(_Place.around);
      },
    );
    if (ref.read(bookOpenProvider)) _cover.value = 1;
    _cover.addStatusListener((s) => s == AnimationStatus.completed ? StartTimes.mark('open') : null);
    _cover.addListener(() {
      if (_cover.value > 0.45 && !ref.read(bookOpenProvider)) {
        ref.read(bookOpenProvider.notifier).state = true;
        _redraw();
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!DateUtils.isSameDay(ref.read(currentDateProvider), ref.read(timeProvider))) openToday(ref);
      setPeriod(ref, Period.day);
      scheduleCoachNote(ref, AppLocalizations.of(context));
      _asked(ref.read(roomPageProvider));
    });
  }

  /// Opens [page] at its corner, past the cover.
  void _asked(String? page) {
    if (!mounted || page == null) return;
    ref.read(roomPageProvider.notifier).state = null;
    if (page == 'majlis' || page == 'knock') return _toMajlis(knock: page == 'knock');
    final place = switch (page) { 'book' => _Place.window, 'room' => _Place.around, _ => null };
    if (place == null && !_sections().any((s) => s.id == pageHome(page))) return;
    _opening?.cancel();
    _cover.value = 1;
    if (place != null) return place == _place ? null : _move(place);
    _go(RoomNook.of(page), page);
  }

  @override
  void dispose() {
    _life.dispose();
    _pen.dispose();
    if (_with != null) Flipbook.leave();
    _watch(false);
    for (final t in [_opening, _hush, _then, _sound, _once]) {
      t?.cancel();
    }
    _hand.dispose();
    for (final c in [_cover, _turn, _cam, _walk, _fly, _cross, _tile, _out, _radio]) {
      c.dispose();
    }
    super.dispose();
  }

  void _open() {
    _opening?.cancel();
    if (!mounted || _cover.value > 0) return;
    if (!_still) PaperSounds.play(PaperSound.page);
    _run(_cover);
  }

  // ------------------------------------------------------- what the coach says

  /// On the day's page: the answer to what was just done, a question of its
  /// own, or the next thing to do.
  PageSays? _pageSays(AppLocalizations l10n) {
    if (_says case final said?) return (text: said, answers: const []);
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    if (!DateUtils.isSameDay(ref.watch(currentDateProvider), ref.watch(timeProvider))) return null;
    if (ref.watch(asksNameProvider)) return (text: l10n.get('companionAskName', her: her), answers: [(l10n.get('deskAnswer'), _pen.requestFocus)]);
    // a share of theirs is near: a word here, to nobody else, and once a month
    if (_shareDue() case final due?) {
      final g = due.gamiya, on = g.dueOn(due.month, g.mine.firstWhere((s) => !g.hasPaid(due.month, s.id)).id);
      void heard() {
        final box = Hive.box('settings');
        box.put('gamiyaHeard', [gamiyaHeardKey(g, due.month, on), ...(box.get('gamiyaHeard', defaultValue: const []) as List).take(20)]);
        setState(() {});
      }

      return (
        text: l10n.fmt('gmDue_${due.days}', {'g': g.name}),
        answers: [
          (l10n.get('gmOk'), heard),
          (l10n.get('gmHard'), () {
            heard();
            ref.read(gamiyaViewProvider.notifier).state = GamiyaView(id: g.id, page: GamiyaPageOf.hard);
            _go(RoomNook.counter, 'gamiya');
          }),
        ]
      );
    }
    // the jar on the shelf: the night it's opened, and Fridays where they chose them
    if (_jarSays(l10n) case final says?) return says;
    if (ref.watch(openingProvider)?.of(lang, her: her) case final line?) return (text: line, answers: [(l10n.get('deskAnswer'), _pen.requestFocus)]);
    final step = ref.watch(nextStepsProvider).firstOrNull;
    if (step == null) {
      // nothing due: it may ask about a page that is opened most days
      final page = ref.watch(pinIdeaProvider), def = page == null ? null : _sections().where((s) => s.id == page).firstOrNull;
      if (def == null) return null;
      final idea = ref.read(pinIdeaProvider.notifier);
      return (
        text: l10n.fmt('pinAsk', {'page': def.title}, her: her),
        answers: [
          (
            l10n.get('pinYes', her: her),
            () {
              _pin(def.id);
              idea.answered(def.id);
            }
          ),
          (l10n.get('pinNo', her: her), () => idea.answered(def.id)),
        ]
      );
    }
    final text = stepText(l10n, step, her: her, tone: ref.watch(coachToneProvider(step.id)), name: ref.watch(companionPrefsProvider).name);
    final act = step.lead ?? step.action;
    return (
      text: text,
      answers: [
        if (act != null) (l10n.get(act.label, her: her), () => _follow(step)),
        (l10n.get(act == null ? 'nsOk' : 'nsLater'), () => ref.read(stepSnoozeProvider.notifier).snooze(step, DateTime.now())),
      ]
    );
  }

  PageSays? _jarSays(AppLocalizations l10n) {
    final shown = ref.watch(shownJarProvider), now = ref.watch(timeProvider), today = dayKey(now), box = Hive.box('settings');
    if (shown == null || box.get('seasonHeard') == today) return null;
    void heard() {
      box.put('seasonHeard', today);
      setState(() {});
    }

    final jar = shown.jar;
    if (shown.stage == JarStage.night && _sections().any((s) => s.id == 'family')) {
      return (
        text: l10n.get(ref.watch(ramadanNightProvider) ? 'sjNightSay' : 'sjWaits'),
        answers: [
          (l10n.get('sjGo'), () {
            heard();
            ref.read(jarViewProvider.notifier).state = const JarView();
            _go(RoomNook.counter, 'jar');
          }),
          (l10n.get('sjLater'), heard),
        ]
      );
    }
    if (shown.stage != JarStage.filling || jar.pace != JarPace.friday || now.weekday != DateTime.friday || jar.on(now)) return null;
    return (
      text: l10n.fmt('sjFriday', {'j': jarName(l10n, jar)}),
      answers: [
        (l10n.get('sjPut'), () {
          HapticFeedback.lightImpact();
          PaperSounds.play(PaperSound.check);
          ref.read(seasonJarProvider.notifier).put(jar.id, now, true);
        }),
        (l10n.get('sjNotToday'), heard),
      ]
    );
  }

  ({Gamiya gamiya, int month, int days})? _shareDue() {
    final said = Hive.box('settings').get('gamiyaHeard', defaultValue: const []) as List;
    return gamiyaDue(ref.watch(gamiyaProvider), ref.watch(timeProvider), heard: said.contains);
  }

  /// Goes to what a suggestion is about.
  void _follow(NextStep step) {
    final page = pageOfStep(step);
    if (page != null && _sections().any((s) => s.id == pageHome(page))) return _go(RoomNook.of(page), page);
    if ((step.lead ?? step.action) case final action?) runStep(context, ref, step, instead: action);
  }

  void _say(String? text, CoachMood mood, {Duration hold = const Duration(milliseconds: 6500)}) {
    if (!mounted) return;
    setState(() {
      _says = text;
      _now = mood;
      _dress = false;
      _paced = false;
    });
    _sound?.cancel();
    _hush?.cancel();
    _hush = Timer(hold, () {
      if (mounted) setState(() => _says = _now = null);
    });
  }

  void _act(CoachMood mood, [List<Say>? lines]) => _say(lines == null ? null : PageSceneState.line(ref, lines, _said++), mood);

  /// [_act] from its beginning, with the light sound of [mood] if it has one.
  void _actHeard(CoachMood mood, List<Say>? lines) {
    final does = soundOf(mood);
    if (does == null || _still || _walk.isAnimating) return _act(mood, lines);
    _say(lines == null ? null : PageSceneState.line(ref, lines, _said++), mood, hold: heardPace * 0.95);
    if (!mounted) return;
    setState(() {
      _paced = true;
      _plays++;
    });
    _sound = Timer(heardPace * does.at, () {
      if (mounted && _paced && _now == mood) PaperSounds.play(does.sound);
    });
  }

  void _recorded(DailyEntry? before, DailyEntry after) {
    if (!mounted || !TickerMode.valuesOf(context).enabled) return;
    if (before != null && before.id == after.id && _place != _Place.window) {
      final lit = fardPrayers.indexWhere((k) => after.prayerStatus[k]?.fard == true && before.prayerStatus[k]?.fard != true);
      if (lit >= 0 && !_still) {
        setState(() => _lighting = lit);
        _fly.forward(from: 0).then((_) {
          if (mounted) setState(() => _lighting = null);
        });
      }
    }
    final answer = answerTo(ref, before, after, turn: _said);
    if (answer == null) return;
    // what was written on the page is answered under it
    scheduleMicrotask(() {
      if (DateTime.now().difference(_told) > const Duration(milliseconds: 600)) (worshipIn(before!, after) ? _act : _actHeard)(answer.mood, answer.lines);
    });
  }

  void _heard(TalkLine line) {
    _told = DateTime.now();
    // whatever it had asked is answered by now
    if (ref.read(noteVisitProvider) case final visit?) {
      ref.read(talkNowProvider.notifier).state = false;
      ref.read(visitsProvider.notifier).close(visit, _told);
    }
    _say(null, line.mood == '😔' ? CoachMood.hug : (line.question ? CoachMood.think : CoachMood.happy), hold: const Duration(seconds: 5));
  }

  // -------------------------------------------------------- around the room

  /// Turns to the window or the room, and moves the eye there.
  void _move(_Place place, {RoomNook? at, String? page, _Hall? hall}) {
    _then?.cancel();
    if (_with != null) _leave();
    _closeJournal();
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.page);
    FocusScope.of(context).unfocus();
    if (ref.read(periodProvider) != Period.day) setPeriod(ref, Period.day);
    final look = _look, zoom = _zoom, feet = _feet, wasAway = _place == _Place.window;
    _hand.reset();
    final next = hall ?? (at == RoomNook.shelves && (page ?? 'knowledge') == 'knowledge' ? _Hall.library : (at == RoomNook.counter && _sitting ? _Hall.majlis : _Hall.room));
    final through = place != _Place.window && next != _in;
    if (at == null) ref.read(libraryPickProvider.notifier).state = null;
    if (_sitting && through) ref.read(majlisTouchProvider.notifier).state = const MajlisTouch();
    setState(() {
      _far = false;
      _lifted = false;
      _index = false;
      _place = place;
      _at = at;
      _page = page;
      _wide = at == RoomNook.rug && (page ?? 'prayer') == 'prayer' && ref.read(ambienceProvider).resting; // days of rest have their own page there
      _says = _now = null;
      if (place == _Place.window) return;
      _lookFrom = look;
      _zoomFrom = zoom;
      if (through && !wasAway && !_still) {
        // to the way through first, and then into the other room
        _crossed = false;
        _lookTo = _lib ? LibPlaces.door + const Offset(0, -34) : (_sitting || next == _Hall.majlis ? const Offset(236, 170) : const Offset(138, 128));
        _zoomTo = zoom * 1.35;
        _from = feet;
        _to = _lib ? LibPlaces.door : (_sitting ? _majlisDoor : (next == _Hall.majlis ? roomAt(7.4, 5.6) : roomAt(1.6, 3.0)));
        return;
      }
      final from = _in;
      _in = next;
      _arrive(at, feet: through ? null : feet, from: from);
    });
    if (through && !wasAway && !_still) {
      _cam.duration = const Duration(milliseconds: 380);
      _cam.forward(from: 0);
      _walk.duration = const Duration(milliseconds: 380);
      _walk.forward(from: 0);
      _cross.forward(from: 0);
      _then = Timer(const Duration(milliseconds: 370), () {
        if (!mounted) return;
        setState(() {
          _crossed = true;
          final from = _in;
          _in = next;
          _arrive(at, feet: null, from: from);
          _lookFrom = _lookTo;
          _zoomFrom = _zoomTo * 1.3;
        });
        _cam.duration = const Duration(milliseconds: 950);
        _cam.forward(from: 0);
        _walk.duration = Duration(milliseconds: (450 + (_to - _from).distance * 8).round());
        _walk.forward(from: 0);
      });
      return;
    }
    if (place == _Place.window) {
      _still ? _turn.value = 0 : _turn.reverse();
      return;
    }
    _still ? _turn.value = 1 : _turn.forward();
    wasAway || _still ? _cam.value = 1 : _cam.forward(from: 0);
    if (_still) {
      _walk.value = 1;
    } else {
      _walk.duration = Duration(milliseconds: (450 + (_to - _from).distance * 8).round());
      _walk.forward(from: 0);
    }
  }

  /// Where the eye and the coach go in the room they are in now; with no
  /// [feet] the coach has just come through the door.
  void _arrive(RoomNook? at, {Offset? feet, _Hall? from}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(hallOpenProvider.notifier).state = at == null ? _in.name : '';
      final house = ref.read(houseProvider.notifier);
      if (_lib) house.grow(LibPlaces.grownFor(ref.read(libraryProvider).length));
      // flowers already on the wall the first time aren't news
      if (_sitting && ref.read(majlisProvider).family && ref.read(houseProvider).khatmas == null) house.sawKhatmas(ref.read(majlisProvider).khatmas);
    });
    if (_lib) {
      final places = ref.read(libraryPlacesProvider), pick = ref.read(libraryPickProvider), near = places.lookAt(pick);
      _lookTo = at == null ? _wholeLib : near == null ? (pick == 'films' ? _filmsLook : _shelvesLook) : Offset(near.dx.clamp(96.0, 286.0), near.dy.clamp(84.0, 156.0));
      _zoomTo = at == null ? _aroundLib : (near == null ? _closeLib : _closeLib * 1.28);
      _to = places.seat;
      _from = feet ?? LibPlaces.door;
      return;
    }
    if (_sitting) {
      _lookTo = at == null ? _wholeMajlis : _tableLook;
      _zoomTo = at == null ? 1.38 : 1.5;
      _to = MajlisPlaces.you;
      _from = feet ?? _majlisDoor;
      return;
    }
    _lookTo = at?.look ?? _whole;
    if (_onTile) {
      // the eye goes down to the loose tile, and the coach stays where it is
      _lookTo = roomTile + const Offset(0, -6);
      _zoomTo = _close * 1.75;
      _to = _from = feet ?? _spot;
      _still || !roomTileClear(ref.read(ambienceProvider)) ? _tile.value = 1 : _tile.forward(from: 0);
      return;
    }
    _zoomTo = at == null ? _around : _close;
    _to = at?.feet ?? _spot;
    _from = feet ?? (from == _Hall.majlis ? roomAt(7.4, 5.6) : roomAt(1.9, 3.3));
  }

  /// A thing touched in the library: the eye goes to it, and its card comes up.
  void _pick(String id) {
    ref.read(libraryPickProvider.notifier).state = id;
    if (_place != _Place.corner || _at != RoomNook.shelves) return _move(_Place.corner, at: RoomNook.shelves, page: 'knowledge');
    HapticFeedback.selectionClick();
    final look = _look, zoom = _zoom, feet = _feet;
    _hand.reset();
    setState(() {
      _arrive(_at, feet: feet);
      _lookFrom = look;
      _zoomFrom = zoom;
    });
    _still ? _cam.value = 1 : _cam.forward(from: 0);
  }

  /// What was being written in the journal is kept; the page is read again.
  void _closeJournal() => ref.read(journalWritingProvider.notifier).state = null;

  void _sit() => _place == _Place.window ? null : _move(_Place.window);

  void _go(RoomNook to, [String? page]) {
    // a page merged into another opens there, on its own part
    if (page != null) page = openPart(ref, page);
    if (to != _at || _place != _Place.corner) return _move(_Place.corner, at: to, page: page);
    _closeJournal();
    setState(() {
      _index = false;
      if (page != null) _page = page;
    });
  }

  /// Opens the contents page over whatever is open, or closes it again.
  void _contents() {
    if (_with != null) _leave();
    _closeJournal();
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.page);
    FocusScope.of(context).unfocus();
    setState(() {
      _index = !_index;
      _lifted = false;
    });
  }

  /// A page pinned to the top row opens at its corner.
  void _tab(String id) {
    if (id == 'index') return _contents();
    if (_index) setState(() => _index = false);
    if (TabLayout.pageOf(id) case final page?) return _go(RoomNook.of(page), page);
    if (id == 'day') {
      if (ref.read(periodProvider) != Period.day) setPeriod(ref, Period.day);
      return _sit();
    }
    if (id == 'room') return _place == _Place.around ? null : _move(_Place.around, hall: _in);
    if (id == 'journal') return _go(RoomNook.of(id), id);
    // back from the journal, the desk's own page
    if (_at == RoomNook.of('journal') && _page == 'journal' && id == _at!.name) return setState(() => _page = null);
    _go(RoomNook.values.byName(id));
  }

  /// One step back, towards the seat by the window.
  void _back() {
    if (_index) return setState(() => _index = false);
    if (_with != null) return _leave();
    if (ref.read(journalWritingProvider) != null) return _closeJournal();
    if (_onTile && tileBack(ref)) return;
    // from one plan's papers, or the drawer, to all of them
    if (_place == _Place.corner && _at == RoomNook.desk && _page == 'plans' && ref.read(planOpenProvider) != null) return ref.read(planOpenProvider.notifier).state = null;
    if (_wide && !ref.read(ambienceProvider).resting) return setState(() => _wide = false);
    if (_place == _Place.window && ref.read(periodProvider) != Period.day) return setPeriod(ref, Period.day);
    if (_far) return _houseKey.currentState?.enter(HousePlace.room);
    // the room is home: back from any page goes there
    if (_place != _Place.around || _in != _Hall.room) return _move(_Place.around, hall: _place == _Place.corner ? _in : _Hall.room);
  }

  void _raise() {
    if (_index) return;
    if (_place == _Place.around) return _lib ? _go(RoomNook.shelves, 'knowledge') : (_sitting ? _go(RoomNook.counter, 'parents') : _sit());
    if (_place == _Place.corner && _with == null) setState(() => _wide = true);
  }

  /// Scrolling the page down slides the notebook up over the room; pulling
  /// it down again at the top of the page brings the room back.
  bool _scrolled(ScrollNotification n) {
    if (n.metrics.axis != Axis.vertical || _place == _Place.around || _index || !mounted) return false;
    final dragging = switch (n) { ScrollUpdateNotification(:final dragDetails) => dragDetails != null, OverscrollNotification(:final dragDetails) => dragDetails != null, _ => false };
    if (!dragging) return false;
    if (n is ScrollUpdateNotification) {
      final d = n.scrollDelta ?? 0;
      if (!_lifted && d > 1 && n.metrics.pixels > 8) setState(() => _lifted = true);
      if (_lifted && d < 0 && n.metrics.pixels <= 0) setState(() => _lifted = false);
    } else if (n is OverscrollNotification && n.overscroll < -1 && _lifted) {
      setState(() => _lifted = false);
    }
    return false;
  }

  void _lower() {
    if (_index) return setState(() => _index = false);
    if (_lifted) return setState(() => _lifted = false);
    if (_writing) return FocusScope.of(context).unfocus();
    if (ref.read(journalWritingProvider) != null) return _closeJournal();
    if (_wide) return setState(() => _wide = false);
    if (_place == _Place.window && ref.read(periodProvider) != Period.day) return setPeriod(ref, Period.day);
    if (_place != _Place.around && _with == null) _move(_Place.around, hall: _place == _Place.corner ? _in : _Hall.room);
  }

  /// Does it with the user, here.
  void _begin(Deed deed) {
    final fard = ref.read(scheduleProvider).currentFard(ref.read(timeProvider));
    if (deed == Deed.water || deed == Deed.iftar) {
      TogetherScreen.open(context, ref, deed);
      return;
    }
    if (deed == Deed.prayer && fard == null) return;
    if (_with == null) Flipbook.stay(); // nobody touches the phone meanwhile
    _hush?.cancel();
    setState(() {
      _with = deed;
      _fard = fard;
      _since = DateTime.now();
      _wide = false;
      _says = _now = null;
    });
  }

  void _leave({bool done = false}) {
    final deed = _with;
    if (deed == null) return;
    Flipbook.leave();
    setState(() => _with = null);
    if (done) TogetherScreen.record(context, ref, deed, DateTime.now().difference(_since), fard: _fard);
  }

  void _tapped(Offset at, List<SectionDef> sections) {
    if (!_crossed) return;
    // two touches: the eye goes back to the whole room. From close by, where
    // there is a thing under every finger, one touch waits to see if it's two
    final (was, last) = _tap;
    final now = DateTime.now(), twice = _once != null || now.difference(last).inMilliseconds < 340 && (at - was).distance < 16;
    _tap = (at, now);
    _once?.cancel();
    _once = null;
    if (!_hand.isHome && twice) return _hand.goHome(still: _still);
    if (_hand.zoom > 1.05) {
      _once = Timer(const Duration(milliseconds: 260), () {
        _once = null;
        if (mounted) _touch(at, sections);
      });
      return;
    }
    _touch(at, sections);
  }

  void _touch(Offset at, List<SectionDef> sections) {
    if (_sitting) {
      if (_place != _Place.around) return;
      final m = ref.read(majlisProvider);
      if (ref.read(majlisTouchProvider).slip != MajlisSlip.none) return _slip(MajlisSlip.none);
      if (m.tea != null && (at - MajlisPlaces.cup).distance < 17) return _slip(MajlisSlip.tea);
      if (m.letter != null && (at - MajlisPlaces.letter).distance < 17) return _slip(MajlisSlip.letter);
      if ((at - MajlisPlaces.tray).distance < 34) return _slip(!m.family ? MajlisSlip.start : m.alone ? MajlisSlip.invite : MajlisSlip.leave);
      if (MajlisPlaces.wall.contains(at)) return _slip(m.family ? MajlisSlip.wall : MajlisSlip.start);
      if (m.knock != null && MajlisPlaces.doorHit.inflate(8).contains(at)) return _slip(MajlisSlip.knock);
      if (MajlisPlaces.doorHit.contains(at)) return _move(_Place.around, hall: _Hall.room);
      if (majlisLive && m.family && Rect.fromLTWH(_feet.dx - 24, _feet.dy - 84, 48, 84).contains(at)) return _slip(MajlisSlip.me);
      return;
    }
    if (_lib) {
      if (_with != null) return;
      if (ref.read(libraryPlacesProvider).touched(at) case final b?) return _pick(b.id);
      if (LibPlaces.arch.contains(at)) return _move(_Place.around, hall: _Hall.room);
      if (Rect.fromLTWH(_feet.dx - 24, _feet.dy - 84, 48, 84).contains(at) && !_walk.isAnimating) return _greet();
      return;
    }
    if (Rect.fromCenter(center: roomCat + const Offset(0, -5), width: 40, height: 28).contains(at)) {
      HapticFeedback.lightImpact();
      return setState(() => _petted = page.value);
    }
    if (_with != null) return;
    if (Rect.fromLTWH(_feet.dx - 24, _feet.dy - 96, 48, 96).contains(at) && !_walk.isAnimating) return _greet();
    if ((at - roomTile).distance < 15 && sections.any((s) => s.id == 'money')) return _go(RoomNook.desk, 'tile');
    if (_radioSeen && RadioPainter.place.deflate(26).contains(at)) return _radioTouched();
    if (_window.contains(at)) return _throughWindow();
    final jar = roomJar(ref.read(ambienceProvider), ref.read(roomOwnProvider));
    if (Rect.fromCenter(center: jar - const Offset(0, 8), width: 22, height: 24).contains(at) && sections.any((s) => s.id == 'family')) {
      if (ref.read(roomOwnProvider).season != null) ref.read(jarViewProvider.notifier).state = JarView(page: JarPageOf.ideas, day: dayKey(ref.read(timeProvider)));
      return _go(RoomNook.counter, 'jar');
    }
    if (ref.read(roomOwnProvider).season != null && sections.any((s) => s.id == 'family')) {
      final season = roomSeasonJar(ref.read(ambienceProvider), ref.read(roomOwnProvider));
      if (Rect.fromCenter(center: season - const Offset(0, 12), width: 24, height: 30).contains(at)) {
        ref.read(jarViewProvider.notifier).state = const JarView();
        return _go(RoomNook.counter, 'jar');
      }
    }
    if (roomWall.contains(at)) return unawaited(_draw());
    final near = [
      for (final n in RoomNook.values)
        if (n.hit.contains(at) && sections.any((s) => RoomNook.of(s.id) == n)) n
    ]..sort((a, b) => (a.hit.center - at).distance.compareTo((b.hit.center - at).distance));
    if (near.isNotEmpty) _go(near.first);
  }

  /// The wall of drawings, close by: the sheet and the crayons.
  Future<void> _draw() async {
    if (await DoodleScreen.open(context) && mounted) {
      final look = _look, zoom = _zoom;
      _hand.reset();
      setState(() {
        _lookFrom = look;
        _zoomFrom = zoom;
        _lookTo = Offset(roomWall.center.dx, 124);
        _zoomTo = _around * 1.2;
      });
      _still ? _cam.value = 1 : _cam.forward(from: 0);
      _act(CoachMood.happy);
    }
  }

  static const _window = Rect.fromLTRB(205, 30, 262, 95);

  bool _dress = false; // the coach was touched: its clothes are one word away

  /// The coach, tapped, says something of the place or the season, and while it
  /// does, the word that leads to the wardrobe is at its feet.
  void _greet() {
    HapticFeedback.lightImpact();
    final around = ref.read(ambienceProvider), season = seasonSays(around), about = pageLines[_page ?? ''] ?? anyPageLines;
    final moods = around.resting ? const [CoachMood.flower, CoachMood.cat, CoachMood.hug] : const [CoachMood.happy, CoachMood.wave, CoachMood.cat];
    _act(moods[_said % 3], season.isNotEmpty && _said.isOdd ? season : about);
    _dress = true;
  }

  /// What the coach says on a corner's page, a different line each day.
  /// A line that tells how to use the page shows on the first visit, then
  /// never again; the others take turns by the day.
  String _about(String page, Ambience around) {
    final all = pageLines[page] ?? anyPageLines;
    final help = helpLines[page];
    if (help == null) return PageSceneState.line(ref, all, ref.read(currentDateProvider).day);
    final box = Hive.box('settings'), seen = List<String>.from(box.get('helpSeen', defaultValue: const <String>[]) as List);
    if (_helpNow.contains(page) || !seen.contains(page)) {
      if (_helpNow.add(page)) box.put('helpSeen', [...seen, page]);
      return PageSceneState.line(ref, [all[help]], 0);
    }
    return PageSceneState.line(ref, [for (var i = 0; i < all.length; i++) if (i != help) all[i]], ref.read(currentDateProvider).day);
  }

  final _helpNow = <String>{}; // shown on this visit, so it stays until the next

  List<SectionDef> _sections() => SectionFactoryProvider.getFactory(ref.read(userRoleProvider)).sections(context, ref, ref.read(dailyEntryProvider));

  // ------------------------------------------------------------- the page

  /// A pinned page's name on its tab, short enough to read beside the others.
  String _short(AppLocalizations l10n, SectionDef s) {
    final key = 'short_${s.id}', word = l10n.get(key, her: ref.read(speaksToHerProvider));
    if (word != key) return word;
    return s.title.length <= 8 ? s.title : s.title.split(' ').first;
  }

  /// The top row as the user has it, the tabs put away in their places too.
  List<String> _row(List<String> all) {
    final mine = ref.read(tabLayoutProvider).order['top'] ?? const <String>[];
    int at(String id) => id == 'day' ? -1 : (mine.contains(id) ? mine.indexOf(id) : mine.length + all.indexOf(id));
    return [...all]..sort((a, b) => at(a).compareTo(at(b)));
  }

  static const _tabsInOrder = [RoomNook.rug, RoomNook.mat, RoomNook.seat, RoomNook.counter, RoomNook.desk, RoomNook.shelves, RoomNook.middle];

  void _pin(String page) {
    final sections = _sections(), pins = ref.read(tabLayoutProvider).pins;
    final all = ['day', for (final n in _tabsInOrder) if (sections.any((s) => RoomNook.of(s.id) == n)) n.name, for (final p in pins) TabLayout.pinId(p)];
    ref.read(tabLayoutProvider.notifier).pin(page, _row(all));
  }

  /// The contents page: every corner with its pages.
  Widget _contentsPage(List<PageTab> all, List<SectionDef> sections, TabLayout layout, double below) {
    final notes = ref.read(tabLayoutProvider.notifier), hidden = layout.hidden['top'] ?? const <String>{};
    final row = _row([for (final t in all) t.id]), corners = [for (final t in all) if (!t.pinned) t.id];
    List<PageTab> pages(String id) {
      final n = RoomNook.values.asNameMap()[id];
      if (n == null) return const [];
      final here = [for (final s in sections) if (RoomNook.of(s.id) == n) s]..sort((a, b) => n.pages.indexOf(a.id).compareTo(n.pages.indexOf(b.id)));
      final mine = layout.order['side_$id'] ?? const <String>[];
      final order = [for (final m in mine) ...here.where((s) => s.id == m), for (final s in here) if (!mine.contains(s.id)) s];
      return [for (final s in order) PageTab(s.id, s.title, Color.lerp(s.color, const Color(0xFFFFF8E6), 0.45)!)];
    }

    final shape = layout.shape(corners);
    return IndexPage(
      key: const ValueKey('index'),
      entries: [
        for (final id in row)
          for (final t in all.where((t) => t.id == id)) IndexEntry(t.id, t.label, t.color, pages(t.id), pinned: t.pinned, rest: layout.hidden['side_$id'] ?? const {}),
      ],
      away: hidden,
      pins: layout.pins.toSet(),
      pinsFull: layout.pins.length >= TabLayout.mostPins,
      fixed: const {'day'},
      shape: shape,
      her: ref.watch(speaksToHerProvider),
      onToggle: (id) {
        // a pinned page goes back to its corner
        if (TabLayout.pageOf(id) case final page?) return notes.unpin(page);
        notes.save('top', row, hidden.contains(id) ? ({...hidden}..remove(id)) : {...hidden, id});
      },
      onOrder: (ids) => notes.save('top', ids, hidden),
      onOpen: _tab,
      onPage: (_, page) => _go(RoomNook.of(page), page),
      onRest: (corner, page) {
        final group = 'side_$corner', rest = layout.hidden[group] ?? const <String>{}, every = [for (final t in pages(corner)) t.id];
        // the last one in its corner stays
        if (!rest.contains(page) && every.every((x) => x == page || rest.contains(x))) return;
        notes.save(group, every, rest.contains(page) ? ({...rest}..remove(page)) : {...rest, page});
      },
      onPin: (page) => layout.pins.contains(page) ? notes.unpin(page) : notes.pin(page, row),
      onShape: (to) => notes.use(to, corners),
      onMine: shape != TabShape.mine && notes.canReturn ? notes.giveBack : null,
      below: below,
    );
  }

  /// Counts a page as opened today, for [pinIdeaProvider]; not one that its
  /// own corner's tab opens anyway.
  void _count(SectionDef? open, List<SectionDef> shown, TabLayout layout) {
    final page = _place == _Place.corner && !_index && open != null && (open != shown.firstOrNull || layout.isHidden('top', _at!.name)) ? open.id : null;
    if (page == _seen) return;
    _seen = page;
    if (page == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(pinIdeaProvider.notifier).opened(page, ref.read(timeProvider));
    });
  }

  static const _colors = {
    RoomNook.rug: Color(0xFFA9CDB6),
    RoomNook.shelves: Color(0xFFE7A79B),
    RoomNook.desk: Color(0xFFCDB6DA),
    RoomNook.counter: Color(0xFFA8CBE0),
    RoomNook.seat: Color(0xFFF0B8C4),
    RoomNook.mat: Color(0xFFB9D08B),
    RoomNook.middle: Color(0xFFE8C39A),
  };

  /// A tab moved along its row: the ones put away keep their places after it.
  void _moveTabs(String group, List<String> ids) {
    final layout = ref.read(tabLayoutProvider), hidden = layout.hidden[group] ?? const <String>{};
    ref.read(tabLayoutProvider.notifier).save(group, [...ids, for (final id in layout.order[group] ?? const <String>[]) if (!ids.contains(id)) id], hidden);
  }

  /// A tab let go on the page: put away, with a moment to take it back.
  void _hideTab(String group, String id, List<PageTab> all) {
    final notes = ref.read(tabLayoutProvider.notifier), layout = ref.read(tabLayoutProvider);
    final order = layout.order[group] ?? [for (final t in all) t.id], hidden = {...?layout.hidden[group]};
    // the last one in its row stays
    if (all.where((t) => !hidden.contains(t.id) && t.id != id).isEmpty) return;
    if (TabLayout.pageOf(id) case final page?) return notes.unpin(page);
    notes.save(group, order, {...hidden, id});
    final l10n = AppLocalizations.of(context), label = all.firstWhere((t) => t.id == id).label;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(l10n.fmt('tabsHidden', {'tab': label})),
        duration: const Duration(seconds: 5),
        action: SnackBarAction(label: l10n.get('tabsUndo'), onPressed: () => notes.save(group, order, hidden)),
      ));
  }

  @override
  Widget build(BuildContext context) {
    _watch(_place == _Place.around && !_far);
    ref.listen(dailyEntryProvider, _recorded);
    ref.listen(roomPageProvider, (_, page) => _asked(page));
    if (_cover.value == 0 && _opening == null && (ModalRoute.of(context)?.isCurrent ?? true)) {
      StartTimes.mark('room');
      // as long as it takes to see whose it is, counted from when it was first shown
      _opening = Timer(OpeningCover.left, () {
        _opening = null;
        // a page may have come over it meanwhile: it opens once that's closed
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) _open();
      });
    }
    final l10n = AppLocalizations.of(context), data = ref.watch(dailyEntryProvider), period = ref.watch(periodProvider);
    final role = ref.watch(userRoleProvider), grown = role != UserRole.child; // a child's house is one room
    final sections = SectionFactoryProvider.getFactory(role).sections(context, ref, data);
    final step = ref.watch(nextStepsProvider).firstOrNull, next = step == null ? null : pageOfStep(step);
    // in the corner's own order, so it opens on its first page
    final here = [for (final s in sections) if (_at != null && RoomNook.of(s.id) == _at) s]
      ..sort((a, b) => _at!.pages.indexOf(a.id).compareTo(_at!.pages.indexOf(b.id)));
    // the corner's pages as the user arranged them, without the ones put away
    final layout = ref.watch(tabLayoutProvider);
    final sideGroup = 'side_${_at?.name}';
    final ranged = layout.arrange(sideGroup, [for (final s in here) s.id]);
    final shownHere = [for (final id in [...ranged, if (!ranged.contains(_page) && here.any((s) => s.id == _page)) _page!]) here.firstWhere((s) => s.id == id)];
    final open = shownHere.where((s) => s.id == _page).firstOrNull ?? shownHere.firstOrNull;
    _shown = open?.id;
    _count(open, shownHere, layout);
    final nooks = [for (final n in RoomNook.values) if (sections.any((s) => RoomNook.of(s.id) == n)) n];
    final around = ref.watch(ambienceProvider), opened = ref.watch(bookOpenProvider), below = MediaQuery.viewPaddingOf(context).bottom, top = MediaQuery.viewPaddingOf(context).top;
    final long = _place == _Place.window && period != Period.day;
    final journal = _place == _Place.corner && _with == null && open?.id == 'journal', journaling = journal && ref.watch(journalWritingProvider) != null;
    final large = MediaQuery.textScalerOf(context).scale(1);
    return PopScope(
      canPop: _place == _Place.around && _in == _Hall.room && !_index && !_far,
      onPopInvokedWithResult: (popped, _) => popped ? null : _back(),
      child: QuietPlace(on: _place == _Place.corner && const {'prayer', 'quran', 'niyyah', 'hifz'}.contains(_with?.page ?? open?.id), child: LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        // a small page or large writing needs more of the screen
        final base = math.min(size.height - top - 60, size.height * (0.56 + 0.12 * (large - 1).clamp(0.0, 1.0) + (size.height < 640 ? 0.08 : 0)));
        final high = !opened
            ? 0.0
            : _writing && _place == _Place.window || journaling
                ? math.max(base, size.height - top - 110)
                : switch (_place) {
                    _ when _index => size.height - top - RoomDoor.size.height - RoomDoor.clear - 2,
                    _Place.around => 58.0 + below,
                    // slid up by the page's own scroll: the door and the tabs stay at the top
                    _ when _lifted => math.max(base, size.height - top - RoomDoor.size.height - RoomDoor.clear - 2),
                    _ when long || (_wide && _with == null) => size.height * 0.88 - top * 0.5,
                    _ => base,
                  };
        final room = _room(context, data, sections, around, open?.id);
        final allTabs = [
          PageTab('day', l10n.get('deskDay'), const Color(0xFFF3C766)),
          for (final n in [for (final o in _tabsInOrder) if (nooks.contains(o)) o]) PageTab(n.name, n == RoomNook.rug && around.resting ? l10n.get('rukhsahTitle') : l10n.get('deskNook_${n.name}'), _colors[n]!, next: next != null && RoomNook.of(next) == n),
          for (final id in layout.pins)
            for (final s in sections) if (s.id == id) PageTab(TabLayout.pinId(id), _short(l10n, s), Color.lerp(s.color, const Color(0xFFFFF8E6), 0.66)!, pinned: true),
        ];
        final atPin = open == null ? null : allTabs.where((t) => t.id == TabLayout.pinId(open.id)).firstOrNull?.id;
        // in the user's order, without the ones put away; the day stays first
        final shownTabs = layout.arrange('top', [for (final t in allTabs) t.id], fixed: const {'day'});
        final tabs = [
          for (final id in shownTabs) allTabs.firstWhere((t) => t.id == id),
          // put away, and open from the room: it stands at the end while it's open
          if (_place == _Place.corner && !_index && atPin == null && !shownTabs.contains(_at!.name)) allTabs.firstWhere((t) => t.id == _at!.name),
        ];
        final page = _content(context, l10n, shownHere, open, around, long, below, _index ? _contentsPage(allTabs, sections, layout, below) : null);
        // the corner's pages, as dividers under the open one
        final allSide = <PageTab>[
          if (_place == _Place.corner && !_index && open != null && _with == null && here.length > 1)
            for (final s in here)
              PageTab(s.id, s.title, Color.lerp(s.color, const Color(0xFFFFF8E6), 0.45)!),
        ];
        final side = [if (allSide.isNotEmpty) for (final s in shownHere) allSide.firstWhere((t) => t.id == s.id)];
        return ClipRect(
          child: TweenAnimationBuilder(
            tween: Tween(end: high),
            // put down only once the head has turned: there's nothing to see below the seat
            duration: _still ? Duration.zero : Duration(milliseconds: _place == _Place.around ? 1150 : 620),
            curve: _place == _Place.around ? const Interval(0.5, 1, curve: Curves.easeOutCubic) : Curves.easeOutCubic,
            builder: (context, up, _) => Stack(fit: StackFit.expand, clipBehavior: Clip.hardEdge, children: [
              // under the room, by the side tabs, the floor goes on down to the bottom
              if (_place == _Place.corner) Positioned(left: 0, right: 0, top: size.height - base - 2, bottom: 0, child: const ColoredBox(color: Color(0xFFE8C79A))),
              // slid up by scrolling, the notebook covers the room, which stays where it was
              _scenes(context, size, size.height - (_lifted || _index || (_place != _Place.around && !long && !_wide) ? math.min(up, math.max(base, 0.0)) : up), top, around, room, nooks, sections, next),
              Positioned.fill(
                child: AnimatedSwitcher(
                  duration: _still ? Duration.zero : const Duration(milliseconds: 320),
                  reverseDuration: _still ? Duration.zero : const Duration(milliseconds: 260),
                  child: _far && opened
                      ? WholeHouse(
                          key: _houseKey,
                          size: size,
                          edge: size.height - up,
                          top: top,
                          around: around,
                          still: _still,
                          // where each room's own view begins, for the eye to end up there
                          eye: Offset(size.width / 2, top * 0.6 + (size.height - up) * 0.52),
                          views: {HousePlace.room: (_whole, _around), HousePlace.library: (_wholeLib, _aroundLib), HousePlace.majlis: (_wholeMajlis, 1.38)},
                          inside: {
                            HousePlace.room: [_roomStill(data, around), _roomLife(data, around), Positioned(left: _spot.dx - _coach / 2, top: _spot.dy - _coach * 0.95, child: CoachWhole(style: coachFigure(ref), look: ref.watch(coachLookProvider), mood: seasonMood(around) ?? CoachMood.calm, size: _coach, sits: false, room: true))],
                            HousePlace.library: [_libraryArt(around)],
                            HousePlace.majlis: [Positioned.fill(child: MajlisRoom(around: around, dots: MediaQuery.devicePixelRatioOf(context)))],
                          },
                          library: sections.any((s) => s.id == 'knowledge'),
                          from: _lib ? HousePlace.library : _sitting ? HousePlace.majlis : HousePlace.room,
                          open: _farOpen,
                          onEnter: _enter,
                          field: _farField,
                          onFarm: () => GardenScreen.open(context),
                        )
                      : const SizedBox.shrink(),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                top: size.height - up,
                height: math.max(up, math.max(high, base)),
                child: _Sheet(
                  OpenNotebook(
                    tabs: tabs,
                    onIndex: _contents,
                    open: _index ? 'index' : switch (_place) { _Place.window => 'day', _Place.around => 'room', _ => atPin ?? _at!.name },
                    onTab: _tab,
                    side: side,
                    sideOpen: open?.id,
                    onSide: (id) {
                      // its own tab, from the papers of one plan, goes back to all of them
                      if (id == 'plans') ref.read(planOpenProvider.notifier).state = null;
                      if (id == 'money') ref.read(pagePartProvider('money').notifier).state = null;
                      setState(() => _page = id);
                    },
                    fixed: const {'day'},
                    onArrangeTabs: _contents,
                    onArrangeSide: allSide.isEmpty ? null : () => arrangeTabs(context, group: sideGroup, tabs: allSide),
                    onMoveTabs: (ids) => _moveTabs('top', ids),
                    onMoveSide: (ids) => _moveTabs(sideGroup, ids),
                    onHideTab: (id) => _hideTab('top', id, allTabs),
                    onHideSide: (id) => _hideTab(sideGroup, id, allSide),
                    onUp: _raise,
                    onDown: _lower,
                    wide: !_index && (_place == _Place.corner && _wide && !journal || long),
                    sunny: !_index && _place == _Place.window && around.light.sun != null,
                    child: AnimatedOpacity(
                      opacity: _place == _Place.around && !_index ? 0 : 1,
                      duration: AppMotion.medium,
                      child: ExcludeSemantics(excluding: _place == _Place.around && !_index, child: NotificationListener<ScrollNotification>(onNotification: _scrolled, child: page)),
                    ),
                  ),
                ),
              ),
              // the way back to the whole room, just above the tabs
              if (opened && high > 0)
                // on the right in either language, where most thumbs are
                Positioned(
                  right: 16,
                  top: size.height - up - (grown && _place == _Place.around && _in == _Hall.room && !_index ? SmallHouse.size.height - 4 : RoomDoor.size.height + RoomDoor.clear), // over the tabs, never on them: the open one stands taller, and the row curves up on the right
                  child: AnimatedOpacity(
                    opacity: _far || _place == _Place.around && _in == _Hall.room && !_index && !grown ? 0 : 1,
                    duration: AppMotion.medium,
                    child: _place == _Place.around && _in == _Hall.room && !_index
                        // the way to the rest of the house
                        ? !grown
                            ? const SizedBox.shrink()
                            : AnimatedBuilder(
                                animation: Listenable.merge([_cam, _out]),
                                builder: (context, _) => _out.value > 0 ? const SizedBox.shrink() : IgnorePointer(ignoring: _far, child: SmallHouse(night: around.light.stars, first: !ref.watch(houseProvider.select((h) => h.walked)), onTap: _seeHouse, fit: _underTheCat(size, up))),
                              )
                        : IgnorePointer(ignoring: _far, child: RoomDoor(label: roomDoorName(l10n, ref), onTap: () => _move(_Place.around, hall: _Hall.room))),
                  ),
                ),
              if (_sitting && _place == _Place.around && _crossed && opened && !_far)
                Positioned(left: 16, right: 16, bottom: up + 14, child: AnimatedSwitcher(duration: AppMotion.medium, child: MajlisSlipCard(key: ValueKey(ref.watch(majlisTouchProvider.select((t) => (t.slip, t.to)))), onFamily: () => _go(RoomNook.counter, 'family'), onMosque: () => _toMosque(MosqueCircle.family)))),
              AnimatedBuilder(animation: _fly, builder: (context, _) => _spark(_eye(size, size.height - up, top))),
              TurningCover(open: _cover, name: ref.watch(companionPrefsProvider).name, onTap: _open),
            ]),
          ),
        );
      })),
    );
  }

  /// Into the sitting room from outside it, such as from a knock.
  void _toMajlis({bool knock = false}) {
    _opening?.cancel();
    _cover.value = 1;
    if (!_sitting || _place != _Place.around) _move(_Place.around, hall: _Hall.majlis);
    if (!knock) return;
    _hush?.cancel();
    _hush = Timer(Duration(milliseconds: _still ? 1 : 900), () => mounted && _sitting && ref.read(majlisProvider).knock != null ? _slip(MajlisSlip.knock) : null);
  }

  /// Steps back from the room until the whole house is in sight.
  void _seeHouse({bool open = false, bool field = false}) {
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.page);
    ref.read(hallOpenProvider.notifier).state = 'house';
    ref.read(houseProvider.notifier).walk();
    setState(() {
      _far = true;
      _farOpen = open;
      _farField = field;
      _says = _now = null;
    });
  }

  /// Out through the window to the land round the house: the glass comes closer,
  /// and then there's only what was behind it. The seat under the window keeps
  /// its own tab.
  void _throughWindow() {
    if (ref.read(farmProvider) == null) return _sit();
    if (_far || _out.isAnimating) return;
    _then?.cancel();
    if (_with != null) _leave();
    final seat = _place == _Place.window;
    void out() {
      if (!mounted) return;
      _seeHouse(field: true);
      if (seat) setState(() => _place = _Place.around);
      // once it's covered, the room behind is as it always is
      _then = Timer(const Duration(milliseconds: 420), () {
        if (!mounted) return;
        _out.value = 0;
        _hand.reset();
        setState(() {
          _turn.value = 1;
          _in = _Hall.room;
          _arrive(null, feet: _spot);
          _lookFrom = _lookTo;
          _zoomFrom = _zoomTo;
          _cam.duration = const Duration(milliseconds: 950);
          _cam.value = _walk.value = 1;
        });
        // after the room has said that it's the one that is open
        WidgetsBinding.instance.addPostFrameCallback((_) => mounted && _far ? ref.read(hallOpenProvider.notifier).state = 'house' : null);
      });
    }

    if (_still) return out();
    HapticFeedback.selectionClick();
    FocusScope.of(context).unfocus();
    if (seat) {
      _out.forward(from: 0);
    } else {
      final look = _look, zoom = _zoom;
      _hand.reset();
      setState(() {
        _says = _now = null;
        _lookFrom = look;
        _zoomFrom = zoom;
        _lookTo = _window.center;
        _zoomTo = 5.4;
      });
      _cam.duration = const Duration(milliseconds: 760);
      _cam.forward(from: 0);
      _out.duration = const Duration(milliseconds: 760);
      _out.forward(from: 0);
    }
    _then = Timer(_out.duration! * 0.72, out);
  }

  // ------------------------------------------------------------- the radio

  /// It stands on the bookcase, or its pencil line does, for whoever has steps
  /// that bring something.
  bool get _radioSeen {
    final farm = ref.read(farmProvider);
    return farm != null && (farm.has(FarmThing.radio) || farm.next == FarmThing.radio);
  }

  void _radioTouched() {
    final farm = ref.read(farmProvider)!, l10n = AppLocalizations.of(context), her = ref.read(speaksToHerProvider);
    HapticFeedback.lightImpact();
    if (farm.has(FarmThing.radio)) {
      _radio.forward(from: 0.62);
      return _say(null, CoachMood.happy, hold: const Duration(seconds: 3));
    }
    if (farm.coming != FarmThing.radio) return _say(l10n.get('farmRadio', her: her), CoachMood.think);
    if (!farm.ready) return _say(farmSays(l10n, farm, her: her), CoachMood.happy);
    plantStep(ref);
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.check);
    _radioComes();
    _say(l10n.get('farmCame_radio'), CoachMood.happy);
  }

  /// Coloured in, and on for a moment.
  void _radioComes() {
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? ref.read(radioNewProvider.notifier).state = false : null);
    _still ? _radio.value = 1 : _radio.forward(from: 0);
  }

  /// On it while it's on its way: a leaf for each day, or the word that brings it.
  Widget? _radioTag(Size size, Offset at, double z) {
    final farm = ref.watch(farmProvider);
    if (farm == null || farm.coming != FarmThing.radio) return null;
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), o = at + const Offset(119, 86) * z;
    return Positioned(
      left: (o.dx - 90).clamp(-60.0, size.width),
      top: o.dy - 40,
      width: 180,
      height: 40,
      child: Center(
        child: farm.ready
            ? _Name(l10n.get('stepPlant', her: her), next: true, onTap: _radioTouched)
            : Semantics(
                button: true,
                label: farmSays(l10n, farm, her: her),
                excludeSemantics: true,
                child: TapScale(
                  onTap: _radioTouched,
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: const Color(0xFFFFFBF0), borderRadius: BorderRadius.circular(8), boxShadow: const [BoxShadow(color: Color(0x40352A20), blurRadius: 3, offset: Offset(0, 1.5))]),
                    child: Padding(padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4), child: StepDots(done: farm.done, goal: farm.goal, color: gardenColor, size: farm.goal > 5 ? 10 : 15)),
                  ),
                ),
              ),
      ),
    );
  }

  /// Walks into a place of the house that was touched from outside. The eye is
  /// already where the room's own begins, so nothing jumps.
  void _enter(HousePlace to) {
    if (!mounted || !_far) return;
    if (to == HousePlace.hara) {
      HaraScreen.open(context);
      _then = Timer(const Duration(milliseconds: 600), () => mounted ? setState(() => _far = false) : null);
      return;
    }
    if (to == HousePlace.mosque) {
      _toMosque();
      // put away once the mosque covers it
      _then = Timer(const Duration(milliseconds: 600), () => mounted ? setState(() => _far = false) : null);
      return;
    }
    _hand.reset();
    setState(() {
      _far = false;
      _in = switch (to) { HousePlace.library => _Hall.library, HousePlace.majlis => _Hall.majlis, _ => _Hall.room };
      _arrive(null, feet: _in == _Hall.room ? _spot : null);
      _lookFrom = _lookTo;
      _zoomFrom = _zoomTo;
    });
    _cam.value = 1;
    if (_in == _Hall.room && ref.read(radioNewProvider)) _radioComes();
    if (_still || _in == _Hall.room) {
      _walk.value = 1;
    } else {
      _walk.duration = Duration(milliseconds: (450 + (_to - _from).distance * 8).round());
      _walk.forward(from: 0);
    }
  }

  /// Out of the house, to sit in the circle; and back to the room after.
  Future<void> _toMosque([MosqueCircle? circle]) async {
    ref.read(hallOpenProvider.notifier).state = 'mosque';
    await MosqueScreen.open(context, ref, circle ?? ref.read(mosqueCircleProvider));
    if (mounted) ref.read(hallOpenProvider.notifier).state = 'room';
  }

  /// What the notebook is open on.
  Widget _content(BuildContext context, AppLocalizations l10n, List<SectionDef> here, SectionDef? open, Ambience around, bool long, double below, Widget? index) {
    final Widget page;
    if (index != null) {
      page = index;
    } else if (_with case final deed? when _place == _Place.corner) {
      page = KeyedSubtree(key: const ValueKey('together'), child: _together(context, deed, below));
        } else if (_place == _Place.corner && open != null) {
      page = NookCard(
        key: ValueKey(_at),
        rail: false,
        sections: here,
        open: open,
        whole: _wide,
        // a plan's own papers have enough on them
        says: open.id == 'plans' && ref.watch(planOpenProvider) != null ? null : _says ?? _about(ref.watch(pagePartProvider(open.id)) ?? open.id, around),
        below: below,
        onSection: (id) => setState(() => _page = id),
        onDeed: _begin,
        onWhole: () => setState(() => _wide = !_wide),
      );
    } else if (long) {
      final week = ref.watch(periodProvider) == Period.week;
      page = OnPage(
        key: ValueKey(week),
        child: ListView(padding: EdgeInsets.only(bottom: 24 + below), children: [
          Padding(padding: const EdgeInsetsDirectional.only(start: 12, end: 10), child: PageTop(onInsights: widget.onInsights, onSettings: widget.onSettings)),
          week ? const WeekView() : const MonthView(),
        ]),
      );
    } else {
      page = DayPage(
        key: ValueKey(ref.watch(dailyEntryProvider).id),
        says: _pageSays(l10n),
        below: below,
        pen: _pen,
        onTold: _heard,
        asksName: ref.watch(asksNameProvider),
        onNamed: (name) => _say(pleased(name).of(ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider)), CoachMood.happy),
        onWriting: (w) => mounted ? setState(() => _writing = w) : null,
        onInsights: widget.onInsights,
        onSettings: widget.onSettings,
        onRest: () => _go(RoomNook.rug, 'prayer'),
        onJournal: _sections().any((s) => s.id == 'journal') ? () => _go(RoomNook.of('journal'), 'journal') : null,
      );
    }
    return AnimatedSwitcher(
      duration: _still ? Duration.zero : AppMotion.medium,
      layoutBuilder: (now, old) => Stack(fit: StackFit.expand, children: [...old.map((o) => IgnorePointer(child: ExcludeSemantics(child: o))), if (now != null) now]),
      child: page,
    );
  }

  // ------------------------------------------------------- what is around it

  /// Where the room is on the screen, over a notebook that starts at [edge].
  /// How big the small house is drawn: whole, unless the cat's basket comes
  /// down to it (on a short screen the room sits lower); then smaller, so that
  /// the house and its name stand under the basket and cover none of it.
  double _underTheCat(Size size, double up) {
    final (at, z) = _eye(size, size.height - up, MediaQuery.viewPaddingOf(context).top, moved: false);
    final right = size.width - 16, bottom = size.height - up + 4, left = right - SmallHouse.size.width - 12;
    // the cat's basket, and the loose tile beside it where there is one
    var over = at.dx + (roomCat.dx - 24) * z < right ? at.dy + (roomCat.dy + 12) * z : 0.0;
    if (ref.read(userRoleProvider) != UserRole.child && _sections().any((s) => s.id == 'money') && at.dx + (roomTile.dx + 22) * z > left) over = math.max(over, at.dy + (roomTile.dy + 11) * z);
    final nameTop = bottom - SmallHousePainter.size.height - SmallHouse.nameOverRoof;
    if (over + 2 < nameTop) return 1;
    return ((bottom - over - 2 - SmallHouse.nameOverRoof) / SmallHousePainter.size.height).clamp(0.55, 1.0);
  }

  (Offset, double) _eye(Size size, double edge, double top, {bool moved = true}) {
    final z = (moved ? _zoom : _zoomSet) * size.width / roomSize.width, breathe = _still ? 0.0 : math.sin(page.value * 0.09) * 0.6;
    return (Offset(size.width / 2, top * 0.6 + edge * 0.52 + breathe) - (moved ? _look : _lookSet) * z, z);
  }

  Widget _scenes(BuildContext context, Size size, double edge, double top, Ambience around, Widget room, List<RoomNook> nooks, List<SectionDef> sections, String? next) {
    final rtl = Directionality.of(context) == TextDirection.rtl ? 1.0 : -1.0;
    final idle = _writing ? CoachMood.listen : seasonMood(around) ?? moodForPage('mood', resting: around.resting, fasting: around.fasting);
    final garden = ref.watch(gardenGlimpseProvider);
    final window = WindowSeat(
      around: around,
      seen: edge + 6,
      garden: garden,
      windowLabel: AppLocalizations.of(context).get(garden == null ? 'deskRoom' : 'gardenOpen'),
      onWindow: (_) => garden == null ? _move(_Place.around) : _throughWindow(),
      onCoach: _greet,
      word: _dress && _says != null ? _Name(wearChange.of(ref.read(localeProvider).languageCode), next: false, onTap: _wardrobe) : null,
      coach: CoachWhole(key: ValueKey(_plays), period: _paced && _now != null ? heardPace : null, style: coachFigure(ref), look: ref.watch(coachLookProvider), mood: _place == _Place.window ? _now ?? idle : idle, size: 285, sits: true),
    );
    return AnimatedBuilder(
      animation: Listenable.merge([_turn, _cam, _cross, _tile, _hand, _out]),
      builder: (context, _) {
        final v = Curves.easeInOutCubic.transform(_turn.value), w = size.width + 46;
        final (at, z) = _eye(size, edge, top);
        return Stack(clipBehavior: Clip.none, children: [
          if (v < 1)
            Positioned(
              left: -rtl * w * v,
              top: 0,
              width: size.width,
              height: size.height,
              child: AnimatedBuilder(
                animation: _out,
                builder: (context, seat) => _out.value == 0 ? seat! : Transform.scale(scale: 1 + Curves.easeInCubic.transform(_out.value) * 1.5, alignment: Alignment((WindowSeat.pane[0].dx + WindowSeat.pane[2].dx) / 390 - 1, edge * 0.5 / size.height * 2 - 1), child: seat),
                child: window,
              ),
            ),
          if (v > 0)
            Positioned(
              left: rtl * w * (1 - v),
              top: 0,
              width: size.width,
              height: size.height,
              child: _onTile && _tile.value >= 1 ? TileScene(size: size, edge: edge) : _place == _Place.corner && _page == 'gamiya' ? GamiyaScene(size: size, edge: edge) : _place == _Place.corner && _page == 'family' && ref.watch(pagePartProvider('family')) == 'jar' && ref.watch(jarOnTableProvider) != null ? GamiyaScene(size: size, edge: edge, jar: ref.watch(jarOnTableProvider)) : ClipRect(
                child: GestureDetector(
                  onScaleStart: _onTile ? null : (_) => _hand.hold(),
                  onScaleUpdate: _onTile ? null : (d) => _hand.move(-d.focalPointDelta / z, d.scale),
                  onScaleEnd: _onTile ? null : (d) => _letGo(d, z),
                  child: EyeDrift(by: 0.7, child: Stack(clipBehavior: Clip.none, children: [
                    Positioned(left: at.dx, top: at.dy, width: roomSize.width * z, height: roomSize.height * z, child: FittedBox(child: room)),
                    if (_onTile) ...[
                      Positioned(left: at.dx, top: at.dy, width: roomSize.width * z, height: roomSize.height * z, child: IgnorePointer(child: CustomPaint(painter: TileLiftPainter(Curves.easeInOutBack.transform(((_tile.value - 0.28) / 0.5).clamp(0.0, 1.0)).clamp(0.0, 1.1), around.light.stars)))),
                      // and nearer still, into the hole
                      if (_tile.value > 0.84)
                        Opacity(
                          opacity: ((_tile.value - 0.84) / 0.12).clamp(0.0, 1.0),
                          child: Transform.scale(scale: 0.8 + 0.2 * Curves.easeOut.transform(((_tile.value - 0.84) / 0.16).clamp(0.0, 1.0)), alignment: const Alignment(0, -0.55), child: TileScene(size: size, edge: edge)),
                        ),
                    ],
                    if (_place == _Place.around && _lib && _crossed && !_index) ...[
                      _name(size, at + ref.read(libraryPlacesProvider).booksTag * z, AppLocalizations.of(context).get('roomBooks'), () => _go(RoomNook.shelves, 'knowledge')),
                      _name(size, at + ref.read(libraryPlacesProvider).filmsTag * z, AppLocalizations.of(context).get('roomFilms'), () => _pick('films')),
                      if (_look.dx > 185) _name(size, at + LibPlaces.doorTag * z, AppLocalizations.of(context).get('roomDoor'), () => _move(_Place.around, hall: _Hall.room)),
                      _speech(size, at, z, top),
                      _clothesWord(size, at, z),
                    ],
                    if (_place == _Place.around && _sitting && _crossed && !_index) ..._majlisWords(size, at, z),
                    if (_place == _Place.around && _in == _Hall.room && _crossed && !_index && _out.value == 0) ...[
                      for (final n in nooks) _name(size, at + n.tag * z, around.resting && n == RoomNook.rug ? AppLocalizations.of(context).get('rukhsahTitle') : AppLocalizations.of(context).get('deskNook_${n.name}'), () => _go(n), next: next != null && RoomNook.of(next) == n),
                      _name(size, at + const Offset(332, 95) * z, AppLocalizations.of(context).get('roomWall'), _draw),
                      if (sections.any((s) => s.id == 'knowledge') && sections.any((s) => s.id == 'quran')) _name(size, at + RoomNook.books * z, AppLocalizations.of(context).get('roomBooks'), () => _go(RoomNook.shelves, 'knowledge')),
                      _name(size, at + _window.center * z, AppLocalizations.of(context).get('deskWindow'), _throughWindow),
                      if (_radioTag(size, at, z) case final tag?) tag,
                      _speech(size, at, z, top),
                      _clothesWord(size, at, z),
                    ],
                  ])),
                ),
              ),
            ),
          // the light of the doorway, between one room and the other
          if (v > 0 && _cross.value < 1) Positioned.fill(child: IgnorePointer(child: ColoredBox(color: const Color(0xFFFFE3A6).withValues(alpha: (1 - ((_cross.value - 0.52).abs() * 2.4)).clamp(0.0, 1.0))))),
          // the curtain between the window and the room
          if (v > 0 && v < 1) Positioned(left: rtl > 0 ? size.width - w * v - 10 : w * v - 56, top: 0, width: 66, height: size.height, child: const RoomCurtain()),
        ]);
      },
    );
  }

  /// A thing's name, written beside it; at the edge while it's out of sight.
  Widget _name(Size size, Offset at, String name, VoidCallback onTap, {bool next = false}) => Positioned(
        left: at.dx.clamp(20.0 + name.length * 4.5, size.width - 20 - name.length * 4.5) - 90,
        top: at.dy - 24,
        width: 180,
        height: 48,
        child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: _Name(name, next: next, onTap: onTap))), // a long name from the family still fits
      );

  /// Opens a slip of paper in the sitting room, or puts it away.
  void _slip(MajlisSlip s, {String? to}) {
    HapticFeedback.selectionClick();
    final t = ref.read(majlisTouchProvider);
    if (t.slip == MajlisSlip.wall) ref.read(houseProvider.notifier).sawKhatmas(ref.read(majlisProvider).khatmas);
    ref.read(majlisTouchProvider.notifier).state = MajlisTouch(slip: s, to: to, left: t.left);
  }

  /// Who's here and what's been left, each by its name. Nobody who isn't here.
  List<Widget> _majlisWords(Size size, Offset at, double z) {
    final m = ref.watch(majlisProvider), l10n = AppLocalizations.of(context);
    if (_walk.isAnimating && _cam.isAnimating) return const [];
    Widget name(Offset o, String s, MajlisSlip to) => _name(size, at + o * z, s, () => _slip(to));
    return [
      for (final (i, p) in m.seats.indexed)
        if (p != null) _name(size, at + (MajlisPlaces.seats[i] + const Offset(0, 11)) * z, p.name, () => _slip(MajlisSlip.leave, to: p.id)),
      if (m.tea != null) name(MajlisPlaces.cup + const Offset(30, -18), l10n.fmt('majTea', {'name': m.teaFrom}), MajlisSlip.tea),
      if (m.letter != null) name(MajlisPlaces.letter + const Offset(4, 27), l10n.fmt('majLetter', {'name': m.letterFrom}), MajlisSlip.letter),
      if (m.fresh) name(const Offset(112, 52), l10n.get('majFresh'), MajlisSlip.wall),
      if (m.knock case final k?) ...[
        Positioned(left: (at + MajlisPlaces.door * z).dx - 34, top: (at + (MajlisPlaces.door + const Offset(0, -42)) * z).dy - 23, child: const KnockLines()),
        name(MajlisPlaces.door + const Offset(-4, -92), DoorWords(l10n, ref.watch(speaksToHerProvider)).about('knocking', k.who.avatar, {'name': k.who.name}), MajlisSlip.knock),
      ],
      if (m.family && m.alone) name(MajlisPlaces.tray + const Offset(0, -30), l10n.get('inviteTitle', her: ref.watch(speaksToHerProvider)), MajlisSlip.invite),
      if (!m.family) name(MajlisPlaces.tray + const Offset(0, -30), l10n.get('majStart'), MajlisSlip.start),
    ];
  }

  /// Under the coach while it talks to whoever touched it.
  Widget _clothesWord(Size size, Offset at, double z) => _dress && _says != null && !_walk.isAnimating
      ? _name(size, at + (_to + const Offset(14, 12)) * z + const Offset(8, 8), wearChange.of(ref.read(localeProvider).languageCode), _wardrobe)
      : const SizedBox.shrink();

  void _wardrobe() {
    setState(() => _says = _now = null);
    unawaited(WardrobeScreen.open(context, guide: true));
  }

  Widget _speech(Size size, Offset at, double z, double top) {
    final feet = at + _to * z, left = feet.dx < size.width / 2 - 1, says = _says;
    const high = 96.0;
    return Positioned(
      left: left ? feet.dx + 32 * z : 10,
      right: left ? 10 : size.width - feet.dx + 32 * z,
      top: math.max(top + 4, feet.dy - 96 * z),
      height: high,
      child: AnimatedSwitcher(
        duration: AppMotion.medium,
        child: says == null || _walk.isAnimating ? const SizedBox.shrink() : SkySpeech(key: ValueKey(says), text: says, coachOnLeft: left, onTap: () => setState(() => _says = _now = null)),
      ),
    );
  }

  /// The room itself, as it stands; and what moves in it.
  /// The clock's hands lie over it, so it is drawn again only when something in
  /// it changes, and not with every minute.
  /// What's outside the window is a picture of its own behind the glass, as far
  /// away as it is: it goes less of the way than the room does.
  Widget _roomStill(DailyEntry data, Ambience around, {bool laptop = false}) => Positioned.fill(
    child: Stack(children: [
      Positioned.fromRect(
        rect: RoomWindowView.place,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: _hand,
            builder: (context, view) => Transform.translate(offset: Offset((_hand.at.dx * 0.07).clamp(-4.0, 4.0), (_hand.at.dy * 0.06).clamp(-3.0, 3.0)), child: view),
            child: EyeDrift(by: -0.28, child: RoomStill(size: RoomWindowView.place.size, scale: (1.7 * MediaQuery.devicePixelRatioOf(context)).clamp(2.0, 5.0), painter: RoomWindowView(around: around, garden: ref.watch(gardenGlimpseProvider)))),
          ),
        ),
      ),
      Positioned.fill(child: CustomPaint(
      foregroundPainter: RoomHands(currentTime(ref).hour, currentTime(ref).minute, night: around.light.stars),
      child: RoomStill(
      scale: (1.7 * MediaQuery.devicePixelRatioOf(context)).clamp(2.0, 5.0),
      painter: RoomPainter(
        clear: true,
        around: around,
        garden: ref.watch(gardenGlimpseProvider),
        hour: 0,
        minute: 0,
        hands: false,
        water: data.waterIntake,
        work: data.mainTaskCompleted ? 1 : (data.mainTask.trim().isEmpty ? 0 : 0.4),
        reading: data.quranRead ? 1 : 0,
        own: ref.watch(roomOwnProvider),
        laptopOut: laptop,
        tile: ref.watch(userRoleProvider) != UserRole.child && _sections().any((s) => s.id == 'money'),
        radio: ref.watch(farmProvider.select((f) => f == null || f.next == null && !f.has(FarmThing.radio))),
      ),
    ))),
      if (ref.watch(farmProvider.select((f) => f == null ? null : f.has(FarmThing.radio) ? true : f.next == FarmThing.radio ? false : null)) case final here?)
        Positioned.fromRect(
          rect: RadioPainter.place,
          child: IgnorePointer(
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _radio,
                // come while the room wasn't seen, it waits in pencil until it is
                builder: (context, _) => CustomPaint(painter: RadioPainter(!here || ref.watch(radioNewProvider) && !_radio.isAnimating ? 0 : _radio.value, night: around.light.stars)),
              ),
            ),
          ),
        ),
    ]),
  );

  Widget _roomLife(DailyEntry data, Ambience around) {
    final lit = [for (final (i, k) in fardPrayers.indexed) i != _lighting && data.prayerStatus[k]?.fard == true], own = ref.watch(roomOwnProvider), plays = ref.watch(farmProvider.select((f) => f?.has(FarmThing.radio) ?? false)) && !ref.watch(radioNewProvider);
    return Positioned.fill(
      child: RepaintBoundary(
        child: FlipPaint(
          page: page,
          painter: () {
            final p = _petted == null ? null : (page.value - _petted!) / 30;
            return RoomLifePainter(
              sheep: false,
              own: own,
              radio: plays,
            grown: own.grown,
              petted: p == null || p > 1 ? null : p,
              around: around,
              lanterns: lit,
              frame: _still ? 12 : page.value,
            );
          },
        ),
      ),
    );
  }

  Widget _libraryArt(Ambience around) => Positioned.fill(
    key: const ValueKey('library'),
    child: RoomStill(
      scale: (1.7 * MediaQuery.devicePixelRatioOf(context)).clamp(2.0, 5.0),
      painter: LibraryPainter(around: around, places: ref.watch(libraryPlacesProvider), things: [for (final b in ref.watch(libraryProvider)) LibThing.of(b)], picked: ref.watch(libraryPickProvider)),
    ),
  );

  Widget _room(BuildContext context, DailyEntry data, List<SectionDef> sections, Ambience around, String? open) {
    final walking = _walk.isAnimating;
    final idle = _sitting && open == null ? CoachMood.tea : _lib && open == null ? CoachMood.read : open == null ? (seasonMood(around) ?? CoachMood.calm) : seasonMoodOn(open, around) ?? moodForPage(open, resting: around.resting, fasting: around.fasting);
    final gentle = _with == Deed.sport && around.resting;
    final mood = walking ? CoachMood.walk : (gentle ? CoachMood.stretch : _with?.move) ?? _now ?? idle;
    final stands = _in == _Hall.room && (_at?.stands ?? true), dots = MediaQuery.devicePixelRatioOf(context);
    const all = RoomBeyond.rooms;
    final coach = CoachWhole(key: ValueKey(_plays), period: _paced && _now != null ? heardPace : null, style: coachFigure(ref), look: ref.watch(coachLookProvider), mood: mood, size: _coach, sits: walking || mood == CoachMood.pray ? null : !stands, room: true);
    return SizedBox.fromSize(
      size: roomSize,
      child: ExcludeSemantics(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (d) => _tapped(d.localPosition, sections),
          child: Stack(clipBehavior: Clip.none, children: [
            if (_sitting)
              Positioned.fill(child: MajlisRoom(around: around, dots: dots))
            else if (_lib) ...[
              _libraryArt(around),
              Positioned(
                key: const ValueKey('libraryBeyond'),
                left: -roomSize.width,
                top: -roomSize.height,
                width: roomSize.width * all,
                height: roomSize.height * all,
                child: IgnorePointer(child: RoomStill(size: roomSize * all, scale: dots.clamp(1.0, 2.0), painter: LibraryBeyond(around.light.stars, around.look))),
              ),
              Positioned.fromRect(rect: LibraryHigh.place, child: IgnorePointer(child: RoomStill(size: LibraryHigh.place.size, scale: (1.7 * dots).clamp(2.0, 5.0), painter: LibraryHigh(around.light.stars)))),
            ] else ...[
            _roomStill(data, around, laptop: mood == CoachMood.laptop),
            Positioned(
              left: -roomSize.width,
              top: -roomSize.height,
              width: roomSize.width * all,
              height: roomSize.height * all,
              child: IgnorePointer(child: RoomStill(size: roomSize * all, scale: dots.clamp(1.0, 2.0), painter: RoomBeyond(around.light.stars, around.look))),
            ),
            if (around.look == RoomLook.reef)
              Positioned.fromRect(
                rect: CountryJars.place,
                child: IgnorePointer(child: RoomStill(size: CountryJars.place.size, scale: (1.7 * dots).clamp(2.0, 5.0), painter: CountryJars(around.light.stars))),
              ),
            _roomLife(data, around),
            ],
            Positioned.fill(
              child: AnimatedBuilder(
                animation: _walk,
                builder: (context, _) => Stack(clipBehavior: Clip.none, children: [
                  Positioned(left: _feet.dx - _coach / 2, top: _feet.dy - _coach * 0.95, child: coach),
                  if (around.sheep && _in == _Hall.room) Positioned(left: _feet.dx + 4, top: _feet.dy - 66, child: SheepPet(around: around, hops: walking, scale: 0.88)),
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  /// While it's being done: the coach does it above, and one word ends it.
  Widget _together(BuildContext context, Deed deed, double below) {
    final words = deedWords[deed]!, lang = ref.watch(localeProvider).languageCode;
    String say(Say s) => s.named(ref.watch(companionPrefsProvider).name).of(lang, her: ref.watch(speaksToHerProvider));
    final task = deed == Deed.task ? ref.watch(dailyEntryProvider).mainTask.trim() : '';
    return ListView(padding: EdgeInsets.only(top: 10, bottom: 12 + below), children: [
      Handwritten(say(words.title), color: context.coachInk, size: 28, writes: true),
      const SizedBox(height: 4),
      Text(task.isEmpty ? say(words.line) : task, style: context.text.bodyLarge?.copyWith(color: context.pencil, height: 1.5)),
      const SizedBox(height: 8),
      // prayer isn't timed
      if (deed != Deed.prayer)
        Flip(of: (_) => DateTime.now().difference(_since).inSeconds, builder: (context, _, __) {
          final s = DateTime.now().difference(_since).inSeconds;
          return Text('${s ~/ 60}:${(s % 60).toString().padLeft(2, '0')}', textDirection: TextDirection.ltr, textAlign: TextAlign.center, style: context.text.headlineSmall?.copyWith(color: context.myInk));
        }),
      const SizedBox(height: 8),
      Wrap(spacing: 14, crossAxisAlignment: WrapCrossAlignment.center, children: [
        InkWord(say(words.done), on: true, patch: const Color(0xFF6BAA8A), onTap: () => _leave(done: true)),
        InkWord(AppLocalizations.of(context).get('nsLater'), small: true, color: context.pencil, patch: context.pencil.withValues(alpha: 0.5), onTap: _leave),
      ]),
    ]);
  }

  /// A prayer goes up to its lantern, as a spark.
  Widget _spark((Offset, double) eye) {
    final i = _lighting;
    if (i == null || !_fly.isAnimating) return const SizedBox.shrink();
    final (at, z) = eye;
    final v = Curves.easeInOut.transform(_fly.value);
    final o = Offset.lerp(at + (_to - const Offset(0, 40)) * z, at + (roomLantern(i) + const Offset(0, 14)) * z, v)! + Offset(math.sin(v * math.pi) * 40, 0);
    return Stack(children: [
      Positioned(
        left: o.dx - 30,
        top: o.dy - 30,
        child: const IgnorePointer(
          child: SizedBox.square(
            dimension: 60,
            child: DecoratedBox(decoration: BoxDecoration(shape: BoxShape.circle, gradient: RadialGradient(colors: [Color(0xFFFFF3C4), Color(0xCCFFC94A), Color(0x00FFC24A)], stops: [0.1, 0.32, 1]))),
          ),
        ),
      ),
    ]);
  }
}

/// Keeps the notebook's painting apart from the moving scene behind it.
class _Sheet extends StatelessWidget {
  final Widget child;
  const _Sheet(this.child);

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: child);
}

/// The name of a thing in the room, handwritten on it, with a crayon line under
/// it. The one with the next thing to do sways.
class _Name extends StatelessWidget {
  final String name;
  final bool next;
  final VoidCallback onTap;
  const _Name(this.name, {required this.next, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final mark = InkName(name, next: next);
    return Semantics(
      button: true,
      label: name,
      excludeSemantics: true,
      child: TapScale(onTap: onTap, child: next ? FlipMove(move: (page) => Matrix4.rotationZ(math.sin(page * 0.5) * 0.04), child: mark) : mark),
    );
  }
}

