import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/adhkar.dart';
import '../data/docs/heart.dart';
import '../data/docs/house_jar.dart';
import '../data/docs/season_jar.dart';
import '../data/docs/kid_room.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/home_words.dart';
import '../data/kid_lines.dart';
import '../data/quran_data.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart';
import '../logic/day_score.dart';
import '../logic/family_tree.dart';
import '../logic/kid_age.dart';
import '../logic/kid_room.dart';
import '../logic/prayer_schedule.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/voice_provider.dart';
import '../services/paper_sounds.dart';
import '../services/photos/photo_store.dart';
import '../services/voice/voice_device.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/companion_card.dart' show openToday;
import '../widgets/companion/photos.dart' show photoOwner;
import '../widgets/family/face_round.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach.dart';
import '../widgets/illustrations/flipbook.dart';
import '../widgets/illustrations/room.dart' show BigRoundPainter, BigSign, WearSign;
import '../widgets/kid/kid_notes.dart';
import '../widgets/kid/own_day.dart';
import '../widgets/kid/kid_room_art.dart';
import '../widgets/kid/kid_scene.dart';
import '../widgets/room/notebook.dart';
import '../widgets/room/page_marks.dart';
import '../widgets/room/room_door.dart' show RoomDoor;
import '../widgets/ui/motion.dart';
import '../widgets/voice/speech_widgets.dart' show showMicProblem;
import 'adhkar_screen.dart';
import 'doodle_screen.dart';
import 'family_tree_screen.dart';
import 'house_jar_screen.dart';
import 'kid_keeper_screen.dart';
import 'kid_timetable_screen.dart';
import 'room_home.dart' show dayListProvider, roomPageProvider;
import '../providers/looks_provider.dart';
import 'wardrobe_screen.dart';

typedef _Answer = ({String word, bool main, String? sign, VoidCallback tap});

/// The picture that stands for each answer, for a child who doesn't read yet.
const _signs = <Say, String>{
  kidYes: 'yes', kidLater: 'later', kidBoy: 'boy', kidGirl: 'girl', kidHide: '👀', kidDidIt: 'yes', kidReadQuran: '📖', kidReadAdhkar: '🤲', kidReadStory: '📚', //
  kidTeeth: 'brush', kidFace: '🫧', kidShowerWord: '💧', kidStudyWord: '✏', kidDraw: '🎨', kidPhoto: '📷', kidJarOpen: '💡', kidSeasonYes: 'yes', kidSeasonLit: 'yes', kidPack: '🎒', treeSee: '👨‍👩‍👧‍👦',
};

/// The child's own room. Its things are the buttons: the child looks around,
/// touches one, and does it with the coach right there. One thing glows at a
/// time, and nothing is ever late or lost.
class KidRoomScreen extends ConsumerStatefulWidget {
  /// The way back to the roof, for whoever has a place up there.
  final VoidCallback? onRoof;
  const KidRoomScreen({super.key, this.onRoof});

  @override
  ConsumerState<KidRoomScreen> createState() => KidRoomScreenState();
}

class KidRoomScreenState extends ConsumerState<KidRoomScreen> with FlipbookState {
  final stage = KidStage();
  final _stills = KidStills();
  final _photos = <String, ui.Image>{};
  final _asked = <String>{}; // photos being read
  final _notNow = <KidDeed>{};
  KidRoomPainter? _painter;

  String _says = '';
  List<_Answer> _answers = const [];
  VoidCallback? _undo;
  KidDeed? _doing;
  bool _free = true; // the coach may bring something up
  int _turn = 0;

  @override
  bool get smooth => true;

  @override
  void initState() {
    super.initState();
    page.addListener(stage.tick);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      openToday(ref);
      _start();
      _called(ref.read(roomPageProvider));
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    stage.still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  }

  @override
  void dispose() {
    if (_doing != null) Flipbook.leave();
    _stills.dispose();
    for (final i in _photos.values) {
      i.dispose();
    }
    super.dispose();
    stage.dispose();
  }

  // ----------------------------------------------------------------- words

  KidAge? get _age => ref.read(kidAgeProvider);
  bool get _little => _age == KidAge.little;
  bool get _ownDay => runsOwnDay(_age);

  KidRoomDoc get _room => ref.read(kidRoomProvider);
  bool get _girl => _room.girl ?? false;
  String get _lang => ref.read(localeProvider).languageCode;
  DateTime get _now => ref.read(timeProvider);
  DailyEntry get _day => ref.read(dailyEntryProvider);
  PrayerSchedule get _times => ref.read(scheduleProvider);

  String _line(Say say, {String? prayer, int? day}) {
    var s = say.named(ref.read(kidNameProvider)).of(_lang, her: _girl);
    if (prayer != null) s = s.replaceAll('{p}', AppLocalizations.of(context).get(prayer));
    if (day != null) {
      s = s.replaceAll('{d}', kidDayName(day).of(_lang)).replaceAll('{l}', [for (final l in _room.on(day).lessons) l.word.of(_lang)].join(_lang == 'ar' ? '، ' : ', '));
    }
    return s;
  }

  _Answer _word(Say say, VoidCallback tap, {bool main = false}) => (word: _line(say), main: main, sign: _signs[say] ?? (main ? 'yes' : null), tap: tap);
  _Answer get _later => _word(kidLater, _rest);

  void _say(String what, {List<_Answer> answers = const [], VoidCallback? undo, bool free = false}) {
    if (!mounted) return;
    setState(() {
      _says = what;
      _answers = answers;
      _undo = undo;
      _free = free;
      _turn++;
    });
    // what a child who doesn't read has touched is said to them; what the
    // coach brings up by itself waits quietly for a tap
    if (_little && !free && VoiceDevice.supported) unawaited(ref.read(voiceProvider.notifier).speak(_says.replaceAll('\n', ' '), _lang));
  }

  // ------------------------------------------------------------- the start

  void _start() {
    if (_room.girl == null) {
      stage
        ..asking = true
        ..glows = null
        ..look(KidStage.middle);
      return _say(_line(kidWhose), answers: [_word(kidBoy, () => _mine(false)), _word(kidGirl, () => _mine(true))]);
    }
    stage.asking = false;
    stage.both(CoachMood.wave, CoachMood.calm);
    if (!_suggest()) _hello();
  }

  void _mine(bool girl) {
    ref.read(kidRoomProvider.notifier).setGirl(girl);
    PaperSounds.play(PaperSound.check);
    stage.asking = false;
    stage.both(CoachMood.hug, CoachMood.jump);
    _say(_line(kidHello[1]), free: true);
    _restAfter(6);
  }

  void _hello() {
    stage.glows = null;
    _say(_line(pickDaily(kidHello, _now, _now.hour)), free: true);
  }

  /// Brings up the best thing to do now. False when there's nothing.
  bool _suggest() {
    if (_doing != null || stage.asking || _ownDay) return false; // whoever runs their own day isn't asked
    final fasting = ref.read(ambienceProvider).fasting;
    final next = kidNext(day: _day, room: _room, schedule: _times, now: _now, fasting: fasting).where((d) => !_notNow.contains(d)).firstOrNull;
    if (next == null) return false;
    _ask(next, brought: true);
    return true;
  }

  void _ask(KidDeed deed, {bool brought = false}) {
    stage
      ..glows = _thing(deed)
      ..coach.act(CoachMood.come, stage.t, go: homeCoach, still: stage.still);
    if (_eyes[deed] case final at? when !brought || deed != KidDeed.prayer) stage.look(Offset.lerp(at, KidStage.middle, brought ? 0.6 : 0)!);
    _say(
      _line(kidWords[deed]!.ask, prayer: _times.currentFard(_now)),
      free: brought,
      answers: [
        _word(kidYes, () => _begin(deed), main: true),
        _word(kidLater, () {
          _notNow.add(deed);
          _rest();
        }),
      ],
    );
  }

  /// Back to looking around.
  void _rest() {
    _leave();
    stage
      ..home()
      ..glows = null
      ..hiding = -1;
    _hello();
  }

  /// Leaves the last word up a while, then goes on with the day.
  void _restAfter(double seconds) {
    if (stage.still) return;
    if (_ownDay) seconds = math.min(seconds, 4); // back to their list
    final turn = _turn;
    stage.later(seconds, () {
      if (!mounted || turn != _turn) return;
      stage.home();
      if (!_suggest()) _hello();
    });
  }

  void _leave() {
    if (_doing != null) Flipbook.leave();
    _doing = null;
    stage
      ..drop()
      ..doing = null
      ..end('foam')
      ..end('suds')
      ..end('water');
    if (stage.on('rugs') && !stage.on('roll')) stage.start('roll');
  }

  // --------------------------------------------------------- doing a thing

  KidTouch _thing(KidDeed deed) => (
        place: switch (deed) {
          KidDeed.prayer => KidPlace.lantern,
          KidDeed.water => KidPlace.bowl,
          KidDeed.bed || KidDeed.nap => KidPlace.bed,
          KidDeed.teethAm || KidDeed.teethPm || KidDeed.wash || KidDeed.shower => KidPlace.basin,
          KidDeed.clothes => KidPlace.basket,
          KidDeed.bag => KidPlace.bag,
          KidDeed.study || KidDeed.drawing => KidPlace.table,
          KidDeed.training => KidPlace.rug,
          KidDeed.tidy => KidPlace.box,
          KidDeed.quran => KidPlace.mushaf,
          KidDeed.adhkarAm || KidDeed.adhkarPm || KidDeed.adhkarSleep || KidDeed.story => KidPlace.tent,
          KidDeed.food || KidDeed.helping => KidPlace.coach,
        },
        at: deed == KidDeed.prayer ? math.max(0, fardPrayers.indexOf(_times.currentFard(_now) ?? '')) : 0,
      );

  static final _eyes = <KidDeed, Offset>{
    KidDeed.prayer: const Offset(156, 206),
    KidDeed.water: const Offset(186, 180),
    KidDeed.bed: const Offset(206, 192),
    KidDeed.nap: const Offset(206, 192),
    for (final d in const [KidDeed.teethAm, KidDeed.teethPm, KidDeed.wash, KidDeed.shower, KidDeed.clothes]) d: const Offset(62, 196),
    KidDeed.bag: const Offset(316, 176),
    KidDeed.study: const Offset(320, 202),
    KidDeed.training: const Offset(184, 196),
    KidDeed.tidy: const Offset(172, 214),
    for (final d in const [KidDeed.quran, KidDeed.story, KidDeed.adhkarAm, KidDeed.adhkarPm, KidDeed.adhkarSleep]) d: const Offset(196, 192),
  };

  /// They go there and do it, until the child says it's done.
  void _begin(KidDeed deed) {
    _leave();
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.rustle);
    if (deed == KidDeed.drawing) {
      _draw();
      return;
    }
    if (_adhkar[deed] case final time?) {
      _readAdhkar(deed, time);
      return;
    }
    final fard = _times.currentFard(_now);
    if (deed == KidDeed.prayer && fard == null) return _rest();
    _doing = deed;
    Flipbook.stay();
    stage
      ..glows = null
      ..hiding = -1
      ..doing = deed.name;
    if (_eyes[deed] case final at?) stage.look(at);
    final fasting = ref.read(ambienceProvider).fasting;
    switch (deed) {
      case KidDeed.prayer:
        stage
          ..end('roll')
          ..start('rugs')
          ..both(CoachMood.pray, CoachMood.pray, coachTo: prayCoach, kidTo: prayKid, slope: 0.5);
      case KidDeed.water:
        stage.both(fasting ? CoachMood.happy : CoachMood.water, CoachMood.water, coachTo: homeCoach, kidTo: homeKid);
      case KidDeed.bed:
        stage.both(CoachMood.clap, CoachMood.hug, coachTo: bedCoach, kidTo: bedKid);
      case KidDeed.teethAm || KidDeed.teethPm:
        stage
          ..both(CoachMood.brush, CoachMood.brush, coachTo: washCoach, kidTo: washKid)
          ..later(2.4, () => stage.start('foam'));
      case KidDeed.wash || KidDeed.shower:
        stage
          ..both(CoachMood.clap, CoachMood.laugh, coachTo: washCoach, kidTo: washKid)
          ..later(1.6, () => stage
            ..start('suds')
            ..start('water'));
      case KidDeed.clothes:
        stage.both(CoachMood.clap, CoachMood.strong, coachTo: washCoach, kidTo: washKid);
      case KidDeed.bag:
        stage
          ..both(CoachMood.point, CoachMood.listen, coachTo: planCoach, kidTo: planKid)
          ..start('today');
      case KidDeed.study:
        stage.both(CoachMood.read, CoachMood.write, coachTo: deskCoach, kidTo: deskKid, sits: true);
      case KidDeed.training:
        stage.both(CoachMood.run, CoachMood.run, coachTo: gymCoach, kidTo: gymKid);
      case KidDeed.quran || KidDeed.story:
        stage.both(CoachMood.listen, CoachMood.read, coachTo: readCoach, kidTo: readKid, sits: true);
      case KidDeed.nap:
        stage.both(CoachMood.hush, CoachMood.sleepy, coachTo: bedCoach, kidTo: readKid, kidSits: true);
      case KidDeed.tidy || KidDeed.food || KidDeed.helping || KidDeed.drawing || KidDeed.adhkarAm || KidDeed.adhkarPm || KidDeed.adhkarSleep:
        stage.both(CoachMood.come, CoachMood.listen, coachTo: homeCoach, kidTo: homeKid);
    }
    final w = kidWords[deed]!;
    _say(_line(w.during, day: bagDay(_now)), answers: [
      if (deed != KidDeed.tidy) _word(w.end, () => _finish(deed), main: true),
      if (deed == KidDeed.quran) (word: _room.surah.isEmpty ? _line(kidSurah) : _room.surah, main: false, sign: null, tap: _pickSurah),
      _later,
    ]);
  }

  static const _adhkar = {KidDeed.adhkarAm: AdhkarTime.morning, KidDeed.adhkarPm: AdhkarTime.evening, KidDeed.adhkarSleep: AdhkarTime.sleep};

  Future<void> _readAdhkar(KidDeed deed, AdhkarTime time) async {
    final was = _day.azkar[time.name] == true, stars = kidStars(_day);
    await AdhkarScreen.open(context, time);
    if (!mounted) return;
    if (was || _day.azkar[time.name] != true) return _rest();
    _celebrate(deed, stars, () => ref.read(dailyEntryProvider.notifier).updateAzkar(time.name, false));
  }

  Future<void> _finish(KidDeed deed) async {
    final day = ref.read(dailyEntryProvider.notifier), before = _day, stars = kidStars(before), room = ref.read(kidRoomProvider.notifier);
    VoidCallback undo;
    switch (deed) {
      case KidDeed.prayer:
        final fard = _times.currentFard(_now);
        if (fard == null) return _rest();
        return _prayed(fard);
      case KidDeed.water:
        day.updateWaterIntake(before.waterIntake + 1);
        stage.start('fish');
        undo = () => day.updateWaterIntake(math.max(0, _day.waterIntake - 1));
      case KidDeed.quran:
        day.updateQuranRead(true);
        if (_room.surah.isNotEmpty) day.updateQuranSurah(_room.surah);
        undo = () => day.updateQuranRead(false);
      case KidDeed.story:
        final name = _little ? _line(kidReadStory) : await _storyName();
        if (!mounted || name == null) return;
        room.addStory(name);
        stage.start('story');
        final was = before.roleSpecificTasks[deed.key] == true;
        day.updateRoleTask(deed.key!, true);
        undo = () {
          if (_room.stories.isNotEmpty) room.removeStory(_room.stories.length - 1);
          if (!was) day.updateRoleTask(deed.key!, false);
        };
      default:
        if (deed == KidDeed.bed) stage.start('quilt');
        if (deed == KidDeed.bag) stage.start('pack');
        if (deed == KidDeed.clothes) stage.start('shirt');
        day.updateRoleTask(deed.key!, true);
        undo = () {
          day.updateRoleTask(deed.key!, false);
          if (deed == KidDeed.tidy) stage.put.clear();
        };
    }
    _celebrate(deed, stars, undo);
  }

  void _prayed(String fard) {
    final day = ref.read(dailyEntryProvider.notifier), stars = kidStars(_day), was = _day.prayerStatus[fard] ?? PrayerDetails(), i = fardPrayers.indexOf(fard);
    PrayerDetails of(bool done) => PrayerDetails(sunnahBefore: was.sunnahBefore, fard: done, sunnahAfter: was.sunnahAfter, onTime: done && _times.isOnTime(fard, _now));
    stage.start('lamp$i');
    day.updatePrayer(fard, of(true));
    _celebrate(KidDeed.prayer, stars, () => day.updatePrayer(fard, of(false)), from: lampAt(i) + const Offset(0, 14));
  }

  /// It's done: they're glad, and if it's a new good thing its star flies up
  /// to the wall.
  void _celebrate(KidDeed deed, int before, VoidCallback undo, {Offset? from}) {
    _leave();
    PaperSounds.play(PaperSound.check);
    HapticFeedback.lightImpact();
    final sits = deed == KidDeed.quran || deed == KidDeed.story || deed == KidDeed.study;
    stage
      ..glows = null
      ..coach.act(sits ? CoachMood.happy : (_turn.isEven ? CoachMood.clap : CoachMood.highFive), stage.t, still: true, sits: sits ? true : null)
      ..kid.act(sits || _turn.isEven ? CoachMood.cheer : CoachMood.jump, stage.t, still: true, sits: sits ? true : null);
    if (kidStars(_day) > before) stage.newStar(from ?? _painter?.placeOf(_thing(deed)) ?? homeKid);
    if (deed == KidDeed.adhkarSleep) stage.look(const Offset(184, 150));
    final after = kidWords[deed]!.after;
    _say(_line(after[_turn % after.length]), undo: () {
      undo();
      PaperSounds.play(PaperSound.crinkle);
      _rest();
    });
    _restAfter(9);
  }

  // --------------------------------------------------------- what's touched

  void touch(KidTouch what) {
    HapticFeedback.selectionClick();
    if (stage.hiding >= 0) {
      if (what.place == KidPlace.coach) return _foundIt();
      stage.kid.act(CoachMood.search, stage.t, still: true);
      return _say(_line(kidHideCold[_turn % kidHideCold.length]), answers: [_later]);
    }
    // in the middle of something, only the thing itself answers
    if (_doing == KidDeed.tidy && what.place == KidPlace.toy) return _putAway(what.at);
    if (_doing case final deed?) {
      if (_thing(deed).place == what.place && deed != KidDeed.tidy) _finish(deed);
      return;
    }
    stage.glows = null;
    final now = _now, morning = now.hour < 15;
    bool done(KidDeed d) => d.done(_day, _times, now);
    switch (what.place) {
      case KidPlace.boy || KidPlace.girl:
        _mine(what.place == KidPlace.girl);
      case KidPlace.kid:
        stage.kid.act(CoachMood.jump, stage.t, still: true);
        _wear(guide: false);
      case KidPlace.coach:
        _chat();
      case KidPlace.toy:
        _begin(KidDeed.tidy);
        _putAway(what.at);
      case KidPlace.box:
        done(KidDeed.tidy) ? _again(KidDeed.tidy) : _begin(KidDeed.tidy);
      case KidPlace.lantern:
        _lantern(what.at);
      case KidPlace.bowl:
        _begin(KidDeed.water);
      case KidPlace.mushaf:
        _begin(KidDeed.quran);
      case KidPlace.stories:
        _say(_line(kidStories), answers: [_word(kidWords[KidDeed.story]!.end, () => _finish(KidDeed.story), main: true), _word(kidReadStory, () => _begin(KidDeed.story)), _later]);
      case KidPlace.tent:
        stage.look(_eyes[KidDeed.quran]!);
        _say(_line(kidTent), answers: [
          _word(kidReadQuran, () => _begin(KidDeed.quran)),
          _word(kidReadAdhkar, () => _begin(now.isBefore(_times.asr) ? KidDeed.adhkarAm : (now.isBefore(_times.isha) ? KidDeed.adhkarPm : KidDeed.adhkarSleep))),
          _word(kidReadStory, () => _begin(KidDeed.story)),
        ]);
      case KidPlace.basin:
        stage.look(_eyes[KidDeed.wash]!);
        _say(_line(kidBasin), answers: [
          _word(kidTeeth, () => _begin(morning ? KidDeed.teethAm : KidDeed.teethPm)),
          _word(kidFace, () => _begin(KidDeed.wash)),
          _word(kidShowerWord, () => _begin(KidDeed.shower)),
        ]);
      case KidPlace.basket:
        _begin(KidDeed.clothes);
      case KidPlace.bed:
        done(KidDeed.bed) ? _say(_line(kidBed), answers: [_word(kidWords[KidDeed.nap]!.ask, () => _begin(KidDeed.nap)), _later]) : _begin(KidDeed.bed);
      case KidPlace.bag:
        _room.on(bagDay(now)).lessons.isEmpty ? _plan() : _begin(KidDeed.bag);
      case KidPlace.jar:
        _say(_line(kidJar), answers: [_word(kidJarOpen, () => HouseJarScreen.open(context), main: true), _later]);
      case KidPlace.seasonJar:
        final shown = ref.read(shownJarProvider);
        if (shown == null) return;
        final jar = shown.jar, lit = jar.season == Season.ramadan;
        stage.look(kidSeasonAt + const Offset(60, -90));
        if (shown.stage != JarStage.filling) return _say(_line(kidSeasonFull), free: true);
        if (jar.on(now)) return _say(_line(kidSeasonDone), free: true);
        _say(_line(kidSeason[jar.season] ?? kidSeasonAny), answers: [
          _word(lit ? kidSeasonLit : kidSeasonYes, () {
            final jars = ref.read(seasonJarProvider.notifier)..put(jar.id, now, true);
            stage.start('season');
            PaperSounds.play(PaperSound.check);
            _say(_line(lit ? kidSeasonLitIn : kidSeasonIn), free: true, undo: () {
              jars.put(jar.id, now, false);
              PaperSounds.play(PaperSound.crinkle);
              _rest();
            });
          }, main: true),
          _later,
        ]);
      case KidPlace.timetable:
        _plan();
      case KidPlace.table:
        stage.look(_eyes[KidDeed.study]!);
        _say(_line(kidTable), answers: [_word(kidStudyWord, () => _begin(KidDeed.study)), _word(kidDraw, _draw), _later]);
      case KidPlace.wall:
        stage.look(const Offset(32, 176));
        _say(_line(kidMyWall), answers: [_word(kidDraw, _draw, main: true), _word(kidPhoto, () => _draw(photo: true)), _later]);
      case KidPlace.rug:
        _begin(KidDeed.training);
      case KidPlace.teddy:
        _mood();
      case KidPlace.tree:
        if (_little) {
          _faces();
        } else {
          stage.look(kidTreeAt + const Offset(0, 40));
          _say(_line(treeAsk), answers: [_word(treeSee, () => FamilyTreeScreen.open(context), main: true), _later]);
        }
    }
  }

  /// Everyone as a large face that says who they are when it's touched.
  void _faces() => FamilyFacesScreen.open(context, onTap: (c, kin) {
        final tree = ref.read(familyTreeProvider), name = kin.person?.name.trim() ?? '', tie = tree.tie(FamilyTree.kidOf(tree, _room), kin.id)?.of(_lang) ?? '';
        if (VoiceDevice.supported) unawaited(ref.read(voiceProvider.notifier).speak({tie, name}.where((s) => s.isNotEmpty).join(' '), _lang));
      });

  void _again(KidDeed deed) => _say(_line(kidSame), free: true, undo: () {
        ref.read(dailyEntryProvider.notifier).updateRoleTask(deed.key!, false);
        stage.put.clear();
        _rest();
      });

  void _putAway(int toy) {
    if (_doing != KidDeed.tidy || stage.tidied(toy)) return;
    PaperSounds.play(PaperSound.rustle);
    stage.put[toy] = stage.t;
    if (!stage.kid.walking) stage.kid.act(CoachMood.cheer, stage.t, still: true);
    if (stage.put.length < KidStage.toys.length) return;
    final turn = _turn;
    stage.later(0.8, () => mounted && turn == _turn ? _finish(KidDeed.tidy) : null);
  }

  void _lantern(int i) {
    final fard = fardPrayers[i], state = _times.stateOf(fard, _now);
    if (_day.prayerStatus[fard]?.fard == true) {
      return _say(_line(kidLit, prayer: fard), free: true, undo: () {
        final was = _day.prayerStatus[fard]!;
        ref.read(dailyEntryProvider.notifier).updatePrayer(fard, PrayerDetails(sunnahBefore: was.sunnahBefore, sunnahAfter: was.sunnahAfter));
        _rest();
      });
    }
    switch (state) {
      case PrayerState.current:
        _begin(KidDeed.prayer);
      case PrayerState.upcoming:
        _say(_line(kidNotYet, prayer: fard), free: true);
      case PrayerState.passed:
        _say(_line(kidDidPray, prayer: fard), answers: [_word(kidDidIt, () => _prayed(fard), main: true), _later]);
    }
  }

  void _chat() {
    stage.coach.act(CoachMood.wave, stage.t, still: true);
    _say(_line(kidChat), answers: [
      (word: _line(wearCoach), main: false, sign: 'wear', tap: () => _wear(guide: true)),
      if (!_ownDay) _word(kidHide, _hide),
      for (final d in const [KidDeed.helping, KidDeed.food])
        if (!d.done(_day, _times, _now)) (word: _line(kidWords[d]!.end), main: false, sign: d == KidDeed.food ? '🍽' : '🤝', tap: () => _finish(d)),
    ]);
  }

  /// To the wardrobe, once whoever was touched has had their hop.
  void _wear({required bool guide}) {
    final turn = _turn;
    stage.later(0.55, () {
      if (!mounted || turn != _turn || _doing != null) return;
      WardrobeScreen.open(context, guide: guide).then((_) {
        if (!mounted) return;
        (guide ? stage.coach : stage.kid).act(CoachMood.happy, stage.t, still: true);
        if (guide) _rest();
      });
    });
  }

  void _mood() {
    stage.look(const Offset(190, 200));
    final l10n = AppLocalizations.of(context);
    _say(_line(kidMoodAsk), answers: [
      for (final m in kidMoods)
        (
          word: '${m.emoji} ${l10n.get(m.labelKey)}',
          main: false,
          sign: m.emoji,
          tap: () {
            final now = _now, heart = ref.read(heartProvider.notifier), slot = currentMoodSlot(now).id;
            // asked again, the same answer stays
            if (ref.read(heartProvider).moodsOn(dayKey(now))[slot] != m.emoji) heart.setMood(dayKey(now), slot, m.emoji);
            final low = m.score == 1;
            stage.both(low ? CoachMood.hug : (m.score > 2 ? CoachMood.happy : CoachMood.care), low ? CoachMood.hug : (m.score > 2 ? CoachMood.jump : CoachMood.sleepy));
            _say(_line(low ? kidMoodLow : (m.score > 2 ? kidMoodGlad : kidMoodTired)), free: true);
            _restAfter(9);
          },
        ),
    ]);
  }

  void _hide() {
    _leave();
    stage
      ..glows = null
      ..look(const Offset(182, 196))
      ..both(CoachMood.hush, CoachMood.listen, coachTo: homeCoach, kidTo: homeKid);
    _say(_line(kidHideCount), answers: [_later]);
    final turn = _turn;
    stage.later(3.4, () {
      if (!mounted || turn != _turn) return;
      stage
        ..hide(_now.minute.isEven ? 0 : 1)
        ..kid.act(CoachMood.search, stage.t, still: true);
      _say(_line(kidHideSeek), answers: [_later]);
    });
  }

  void _foundIt() {
    stage
      ..found()
      ..kid.act(CoachMood.jump, stage.t, still: true);
    PaperSounds.play(PaperSound.check);
    _say(_line(kidHideFound), answers: [_word(kidHide, _hide), _later]);
    _restAfter(9);
  }

  void _plan() {
    final now = _now, today = _room.on(now.weekday);
    stage
      ..look(const Offset(312, 150))
      ..start('today')
      ..coach.act(CoachMood.point, stage.t, go: planCoach, still: stage.still)
      ..kid.act(CoachMood.listen, stage.t, go: planKid, still: stage.still);
    _say(_line(!_room.planned ? kidNoPlan : (today.lessons.isEmpty ? kidDayOff : kidToday), day: now.weekday), answers: [
      if (_room.on(bagDay(now)).lessons.isNotEmpty) _word(kidPack, () => _begin(KidDeed.bag), main: true),
      _word(kidEditPlan, () async {
        await KidTimetableScreen.open(context);
        if (mounted) _plan();
      }, main: !_room.planned),
      _later,
    ]);
  }

  Future<void> _draw({bool photo = false}) async {
    final stars = kidStars(_day);
    final hung = await DoodleScreen.open(context, kid: true, photo: photo);
    if (!mounted) return;
    if (!hung) return _rest();
    stage
      ..look(const Offset(32, 176))
      ..both(CoachMood.proud, CoachMood.jump, coachTo: wallCoach, kidTo: wallKid);
    final day = ref.read(dailyEntryProvider.notifier);
    day.updateRoleTask(KidDeed.drawing.key!, true);
    final hangs = ref.read(kidDoodlesProvider).where((d) => d.hung).length;
    if (kidStars(_day) > stars && hangs > 0) stage.newStar(hungPath(hangs - 1).getBounds().center);
    PaperSounds.play(PaperSound.check);
    _say(_line(kidWords[KidDeed.drawing]!.after.first), free: true);
    _restAfter(9);
  }

  Future<void> _pickSurah() async {
    final picked = await _pick(_line(kidSurah), QuranData.getSurahsForJuz(30, _lang));
    if (!mounted || picked == null) return;
    ref.read(kidRoomProvider.notifier).setSurah(picked);
    if (_doing == KidDeed.quran) _begin(KidDeed.quran);
  }

  Future<String?> _storyName() => _pick(_line(kidStoryName), [for (final s in kidStoryNames) s.of(_lang)], own: true);

  Future<String?> _pick(String title, List<String> from, {bool own = false}) => showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        backgroundColor: const Color(0xFFFFF8E6),
        builder: (context) => Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
          child: SafeArea(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(title, style: context.text.headlineSmall?.copyWith(color: context.coachInk)),
                  if (own)
                    TextField(
                      maxLength: 24,
                      textInputAction: TextInputAction.done,
                      textAlign: TextAlign.center,
                      style: context.text.titleLarge?.copyWith(color: context.myInk),
                      decoration: const InputDecoration(counterText: '', filled: false, border: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFD9BE94), width: 2)), enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Color(0xFFD9BE94), width: 2))),
                      onSubmitted: (s) => s.trim().isEmpty ? null : Navigator.pop(context, s.trim()),
                    ),
                  const SizedBox(height: 8),
                  Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 4, children: [
                    for (final s in from) InkWord(s, onTap: () => Navigator.pop(context, s)),
                  ]),
                ]),
              ),
            ),
          ),
        ),
      );

  /// Asked for from outside the room, such as by the adhan.
  void _called(String? page) {
    if (page == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(roomPageProvider.notifier).state = null;
    });
    if (page == 'prayer' && !stage.asking && !KidDeed.prayer.done(_day, _times, _now)) {
      _leave();
      _ask(KidDeed.prayer);
    }
  }

  Future<void> _hear() async {
    final voice = ref.read(voiceProvider.notifier);
    if (ref.read(voiceProvider).speaking) return voice.stopSpeaking();
    final how = await voice.speak(_says.replaceAll('\n', ' '), _lang);
    if (mounted) showMicProblem(context, ref, how);
  }

  Future<void> _photo(String name) async {
    if (!_asked.add(name)) return;
    final bytes = await ref.read(photoStoreProvider).read(photoOwner(ref), name);
    if (bytes == null || !mounted) return;
    final image = (await (await ui.instantiateImageCodec(bytes, targetWidth: 480)).getNextFrame()).image;
    if (!mounted) return image.dispose();
    setState(() => _photos[name] = image);
  }

  /// Some answers are best shown by someone doing them.
  Widget? _face(String sign, bool plaits) => switch (sign) {
        'boy' => FaceRound(kidLook(false), her: false, size: 74),
        'girl' => FaceRound(kidLook(true, plaits: plaits), her: true, size: 74),
        'brush' => FaceRound(ref.read(kidWearsProvider), her: _girl, size: 74, mood: CoachMood.brush, seed: 0.5),
        'wear' => const SizedBox.square(dimension: 62, child: CustomPaint(painter: WearSign(0))),
        _ => null,
      };

  String _name(KidTouch what) {
    final say = kidPlaceNames[what.place.name];
    return say == null ? '' : _line(say, prayer: what.place == KidPlace.lantern ? fardPrayers[what.at] : null);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(roomPageProvider, (_, page) => _called(page));
    ref.listen(timeProvider, (before, now) {
      if (before != null && before.hour != now.hour) _notNow.clear();
      if (_free && _doing == null && stage.hiding < 0 && before != null && before.minute != now.minute && _undo == null) _suggest();
    });
    final age = ref.watch(kidAgeProvider), own = runsOwnDay(age), little = age == KidAge.little, hasTree = ref.watch(kidHasTreeProvider);
    ref.watch(kidNameProvider);
    final room = ref.watch(kidRoomProvider), day = ref.watch(dailyEntryProvider), now = ref.watch(timeProvider), times = ref.watch(scheduleProvider), lang = ref.watch(localeProvider).languageCode;
    // each stays where it was hung when a new one comes
    final hangs = [for (final d in ref.watch(kidDoodlesProvider).reversed) if (d.hung) d];
    for (final d in hangs) {
      if (d.photo case final name? when !_photos.containsKey(name)) _photo(name);
    }
    final fard = times.currentFard(now), packs = bagDay(now);
    bool did(KidDeed d) => day.roleSpecificTasks[d.key] == true;
    final past = HistoryRepo.forRole(UserRole.child).where((e) => e.id != day.id).fold(0, (n, e) => n + kidStars(e));
    final shows = KidRoomShows(
      around: ref.watch(ambienceProvider),
      rows: room.rows(lang),
      today: room.days.indexOf(_doing == KidDeed.bag ? packs : now.weekday),
      ar: lang == 'ar',
      girl: room.girl ?? false,
      plaits: room.plaits,
      age: age,
      tree: hasTree,
      look: ref.watch(coachLookProvider),
      mine: ref.watch(kidWearsProvider),
      lit: [for (final k in fardPrayers) day.prayerStatus[k]?.fard == true],
      due: fard == null ? -1 : fardPrayers.indexOf(fard),
      glasses: day.waterIntake,
      stars: past + kidStars(day),
      bedMade: did(KidDeed.bed),
      tidy: did(KidDeed.tidy),
      packed: did(KidDeed.bag),
      surah: room.surah,
      stories: room.stories,
      ideas: ref.watch(houseJarProvider).ideas.length.clamp(0, 5),
      season: ref.watch(roomSeasonProvider),
      hangs: hangs,
      photos: Map.of(_photos),
    );
    final painter = _painter = KidRoomPainter(stage, shows, _stills, MediaQuery.devicePixelRatioOf(context), name: _name, onTouch: touch);
    return PopScope(
      canPop: _doing == null && stage.hiding < 0,
      onPopInvokedWithResult: (popped, _) => popped ? null : _rest(),
      child: LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final idle = own && _answers.isEmpty && _undo == null && _doing == null && stage.hiding < 0 && !stage.asking;
        stage.fit(size, (little ? 76 : (own ? (size.height < 700 ? 264 : 190) : 114)) + MediaQuery.viewPaddingOf(context).bottom);
        return Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapUp: (d) {
                stage.ring(stage.toRoom(d.localPosition));
                if (painter.touchAt(d.localPosition) case final what?) touch(what);
              },
              onPanUpdate: (d) => stage.drag(d.delta),
              onPanEnd: (_) => setState(() {}),
              child: RepaintBoundary(child: CustomPaint(painter: painter, isComplex: true, willChange: true, size: size)),
            ),
          ),
          PositionedDirectional(
            top: MediaQuery.viewPaddingOf(context).top + 8,
            end: 10,
            // nothing to read in there for a small one: that page is their
            // parents' now, behind the grown-ups' door
            child: little
                ? BigRound(size: 50, sign: BigSign.key, color: BigRoundPainter.sand, label: _line(grownDoor), onTap: () => KeeperScreen.open(context, ref))
                : _Cards(onTap: () {
                    PaperSounds.play(PaperSound.page);
                    ref.read(dayListProvider.notifier).state = true;
                  }),
          ),
          if (widget.onRoof case final up?) PositionedDirectional(top: MediaQuery.viewPaddingOf(context).top + 8, start: 12, child: RoomDoor(label: _line(roofBack), onTap: up)),
          PositionedDirectional(
            start: 0,
            end: 0,
            bottom: 0,
            child: little
                ? LittleNote(
                    says: _says,
                    hears: VoiceDevice.supported,
                    speaking: ref.watch(voiceProvider.select((v) => v.speaking)),
                    hearLabel: _line(kidHear),
                    undoLabel: _line(kidUndo),
                    undo: _undo,
                    onHear: _hear,
                    // what has no picture is for whoever reads
                    answers: [for (final a in _answers) if (a.sign != null) (word: a.word, main: a.main, sign: a.sign, face: _face(a.sign!, room.plaits), tap: a.tap)],
                  )
                : idle
                    ? Padding(
                        padding: EdgeInsets.fromLTRB(14, 0, 14, 12 + MediaQuery.viewPaddingOf(context).bottom),
                        child: Center(
                          heightFactor: 1,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: OwnDaySlip(onLamp: (i) => stage.start('lamp$i'), onTimetable: _plan),
                          ),
                        ),
                      )
                    : _Note(says: _says, answers: _answers, undo: _undo, undoLabel: _line(kidUndo), hearLabel: _line(kidHear), onHear: _hear, still: stage.still, wide: age == KidAge.small),
          ),
        ]);
      }),
    );
  }
}

/// A small notebook in the corner: the day as cards, for whoever wants it.
class _Cards extends StatelessWidget {
  final VoidCallback onTap;
  const _Cards({required this.onTap});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: AppLocalizations.of(context).get('viewCards'),
        excludeSemantics: true,
        child: TapScale(
          onTap: onTap,
          child: PageMark(const Size(56, 56), (c, s, dark) {
            c
              ..translate(s.width / 2, s.height / 2)
              ..rotate(-0.12)
              ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-15, -19, 17, 21), const Radius.circular(4))), fillP(const Color(0xFFB8564B)))
              ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-13, -20, 14, 18), const Radius.circular(3))), fillP(const Color(0xFFFFFBEF)));
            for (final (i, col) in const [Color(0xFFE9A93C), Color(0xFF5B9FCB), Color(0xFF6BAA8A), Color(0xFFD98A86)].indexed) {
              final at = Offset(-6.0 + (i % 2) * 13, -10.0 + (i ~/ 2) * 15);
              c.drawPath(Path()..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: at, width: 9, height: 11), const Radius.circular(2))), fillP(col));
            }
          }),
        ),
      );
}

/// The coach's words on a torn strip of the notebook, with the answers written
/// under them.
class _Note extends StatelessWidget {
  final String says, undoLabel, hearLabel;
  final List<_Answer> answers;
  final VoidCallback? undo;
  final VoidCallback onHear;
  final bool still, wide; // wide: the main answer is one large button
  const _Note({this.wide = false, required this.says, required this.answers, required this.undo, required this.undoLabel, required this.hearLabel, required this.onHear, required this.still});

  @override
  Widget build(BuildContext context) {
    final words = (wide ? context.text.headlineSmall : context.text.titleLarge)?.copyWith(color: const Color(0xFF2C7360), height: 1.45, fontWeight: FontWeight.w700);
    return CustomPaint(
      painter: const _Torn(),
      child: Padding(
        padding: EdgeInsets.fromLTRB(14, 20, 14, 10 + MediaQuery.viewPaddingOf(context).bottom),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 104),
          child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [
            Row(children: [
              Semantics(
                button: true,
                label: hearLabel,
                child: TapScale(
                  onTap: onHear,
                  child: PageMark(const Size(50, 50), (c, s, dark) {
                    const green = Color(0xFF2C7360);
                    c
                      ..translate(s.width / 2, s.height / 2)
                      ..drawCircle(Offset.zero, 20, fillP(const Color(0xFFF6D58C)))
                      ..drawPath(Path()..addPolygon(const [Offset(-10, -4), Offset(-4, -4), Offset(3, -10), Offset(3, 10), Offset(-4, 4), Offset(-10, 4)], true), fillP(green))
                      ..drawArc(Rect.fromCircle(center: const Offset(3, 0), radius: 6), -0.9, 1.8, false, strokeP(green, 1.8))
                      ..drawArc(Rect.fromCircle(center: const Offset(3, 0), radius: 10.5), -0.9, 1.8, false, strokeP(green, 1.8));
                  }),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: AnimatedSwitcher(
                    duration: still ? Duration.zero : AppMotion.medium,
                    child: MediaQuery.withClampedTextScaling(maxScaleFactor: 1.4, child: Text(says, key: ValueKey(says), textAlign: TextAlign.center, style: words)),
                  ),
                ),
              ),
              if (undo case final rub?)
                Semantics(
                  button: true,
                  label: undoLabel,
                  child: Tooltip(message: undoLabel, excludeFromSemantics: true, child: TapScale(onTap: rub, child: SizedBox(width: 50, height: 50, child: Center(child: PageMark.eraser())))),
                )
              else
                const SizedBox(width: 26),
            ]),
            if (wide)
              for (final a in answers)
                if (a.main) Padding(padding: const EdgeInsets.fromLTRB(4, 6, 4, 0), child: WideWord(a.word, key: ValueKey(a.word), onTap: a.tap)),
            if (answers.any((a) => !wide || !a.main))
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 8, children: [
                  for (final a in answers) if (!wide || !a.main) InkWord(a.word, key: ValueKey(a.word), on: a.main, patch: a.main ? const Color(0xFF6BAA8A) : null, onTap: a.tap),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}

class _Torn extends CustomPainter {
  const _Torn();

  @override
  void paint(Canvas canvas, Size s) {
    final p = Path()..moveTo(-4, 8);
    for (var x = 0.0; x <= s.width + 10; x += 10) {
      p.lineTo(x, 8 + 4 * math.sin(x * 0.045) + 1.8 * math.sin(x * 0.9));
    }
    p
      ..lineTo(s.width + 10, s.height + 10)
      ..lineTo(-4, s.height + 10)
      ..close();
    canvas
      ..drawPath(
          p.shift(const Offset(0, -4)),
          Paint()
            ..color = const Color(0x44352A40)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 7))
      ..drawPath(p, fillP(const Color(0xFFFFF8E6)))
      ..drawPath(p, strokeP(const Color(0xFFD9BE94), 1.3));
  }

  @override
  bool shouldRepaint(_Torn old) => false;
}
