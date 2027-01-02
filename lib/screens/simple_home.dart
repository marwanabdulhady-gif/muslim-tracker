import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../data/docs/relatives.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import '../data/home_words.dart';
import '../l10n/app_localizations.dart';
import '../logic/ambience.dart';
import '../logic/companion.dart' show Say;
import '../logic/day_score.dart' show fardPrayers;
import '../logic/family_look.dart';
import '../logic/family_tree.dart';
import '../logic/prayer_schedule.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/rukhsah_provider.dart' show restingProvider;
import '../providers/voice_provider.dart';
import '../services/paper_sounds.dart';
import '../services/voice/voice_device.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/companion_card.dart' show openToday, sayAloud;
import '../widgets/family/face_round.dart';
import '../widgets/family/relatives_widgets.dart' show showRelativeSheet, syncSilatFromRelatives;
import '../widgets/illustrations/base.dart' show fillP;
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/room.dart';
import '../widgets/kid/kid_notes.dart' show BigRound;
import '../widgets/room/page_marks.dart' show PageMark;
import '../widgets/sky/page_scene.dart' show RoomStill;
import '../widgets/ui/motion.dart';
import '../widgets/voice/speech_widgets.dart' show showMicProblem;
import 'family_tree_screen.dart';
import 'room_home.dart' show dayListProvider, roomPageProvider;
import '../providers/looks_provider.dart';
import 'wardrobe_screen.dart';

const _ink = Color(0xFF2A3350), _soft = Color(0xFF6B4A2E);
TextStyle _large(BuildContext c, double size, [Color color = _ink]) => TextStyle(fontFamily: Directionality.of(c) == TextDirection.rtl ? 'Aref Ruqaa' : 'Caveat', fontFamilyFallback: const ['Aref Ruqaa'], fontWeight: FontWeight.w700, fontSize: size, height: 1.2, color: color);

/// A grandparent's home: the prayer, three faces, and one thing to press to
/// tell a story. Everything else of the notebook is one touch away, for
/// whoever set it up.
class SimpleHome extends ConsumerStatefulWidget {
  final VoidCallback onSettings;
  const SimpleHome({super.key, required this.onSettings});

  @override
  ConsumerState<SimpleHome> createState() => _SimpleHomeState();
}

class _SimpleHomeState extends ConsumerState<SimpleHome> {
  late final _voice = ref.read(voiceProvider.notifier);

  @override
  void initState() {
    super.initState();
    _voice;
    WidgetsBinding.instance.addPostFrameCallback((_) => mounted ? openToday(ref) : null);
  }

  @override
  void dispose() {
    Future.microtask(_voice.leave); // a story that was being told is kept
    super.dispose();
  }

  String _w(Say s) => s.of(ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider));

  Future<void> _mic() async {
    HapticFeedback.mediumImpact();
    if (ref.read(voiceProvider).mic == MicUse.note) {
      await _voice.finishNote();
      return;
    }
    final how = await _voice.startNote(ref.read(timeProvider));
    if (mounted) showMicProblem(context, ref, how);
  }

  void _pray(String fard) {
    HapticFeedback.mediumImpact();
    PaperSounds.play(PaperSound.check);
    final now = ref.read(timeProvider), was = ref.read(dailyEntryProvider).prayerStatus[fard] ?? PrayerDetails(), done = was.fard;
    ref.read(dailyEntryProvider.notifier).updatePrayer(fard, PrayerDetails(sunnahBefore: was.sunnahBefore, sunnahAfter: was.sunnahAfter, fard: !done, onTime: !done && ref.read(scheduleProvider).isOnTime(fard, now)));
  }

  void _face(Relative r) {
    HapticFeedback.selectionClick();
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SimplePerson(r.id)));
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode, l10n = AppLocalizations.of(context), media = MediaQuery.of(context);
    final doc = ref.watch(relativesProvider), now = ref.watch(timeProvider), times = ref.watch(scheduleProvider), day = ref.watch(dailyEntryProvider), night = ref.watch(ambienceProvider).light.stars, resting = ref.watch(restingProvider);
    final voice = ref.watch(voiceProvider), today = dayKey(now);
    ref.watch(speaksToHerProvider);
    ref.listen(roomPageProvider, (_, page) => page == null ? null : WidgetsBinding.instance.addPostFrameCallback((_) => ref.read(roomPageProvider.notifier).state = null));
    // the ones who haven't been heard from for longest come to the front
    final living = [...doc.living]..sort((a, b) => (doc.lastContact(a.id) ?? '').compareTo(doc.lastContact(b.id) ?? ''));
    final faces = living.take(3).toList();
    final fard = times.currentFard(now), next = fardPrayers.where((k) => times.stateOf(k, now) == PrayerState.upcoming).firstOrNull, shown = fard ?? next ?? 'fajr';
    final at = times.windowOf(shown)?.$1, prayed = fard != null && day.prayerStatus[fard]?.fard == true, telling = voice.mic == MicUse.note || voice.mic == MicUse.starting;
    final story = ref.watch(voiceNotesProvider(today)).valueOrNull?.lastOrNull;

    return LayoutBuilder(builder: (context, box) {
      final h = box.maxHeight - media.padding.top - media.padding.bottom, wide = box.maxWidth;
      final k = math.min(wide / 390, h / 800).clamp(0.66, 1.3), low = media.padding.top + h * (VoiceDevice.supported ? 0.735 : 1.1);
      final main = 196.0 * k, small = 112.0 * k;
      return MediaQuery(
        // the words are large already, and fitted to the screen
        data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(1).clamp(1.0, 1.12))),
        child: Stack(children: [
          Positioned.fill(child: RoomStill(size: box.biggest, scale: media.devicePixelRatio.clamp(1.0, 3.0), painter: FacesWallPainter(low: low, night: night))),
          Positioned(
            left: 16,
            right: 16,
            top: media.padding.top + 24,
            child: Row(children: [
              SizedBox(
                width: 52,
                child: Semantics(
                  button: true,
                  label: _w(simpleMore),
                  excludeSemantics: true,
                  child: TapScale(
                    onTap: () {
                      PaperSounds.play(PaperSound.page);
                      ref.read(dayListProvider.notifier).state = true;
                    },
                    child: PageMark(const Size(50, 54), (c, s, dark) => c
                      ..translate(s.width / 2, s.height / 2)
                      ..rotate(-0.1)
                      ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-15, -19, 17, 21), const Radius.circular(4))), fillP(const Color(0xFFB8564B)))
                      ..drawPath(Path()..addRRect(RRect.fromRectAndRadius(const Rect.fromLTRB(-13, -20, 14, 18), const Radius.circular(3))), fillP(const Color(0xFFFFFBEF)))),
                  ),
                ),
              ),
              Expanded(
                child: resting && fard != null
                    ? const SizedBox()
                    : Column(children: [
                        FittedBox(fit: BoxFit.scaleDown, child: Text(l10n.get(shown), style: _large(context, 38 * k))),
                        if (at != null) Text(DateFormat.jm(lang).format(at), style: context.text.titleLarge?.copyWith(color: _soft, fontSize: 21 * k, height: 1.2)),
                      ]),
              ),
              SizedBox(
                width: 72 * k,
                child: fard == null || resting
                    ? null
                    : Column(children: [
                        BigRound(size: 62 * k, sign: prayed ? BigSign.yes : BigSign.none, color: BigRoundPainter.green, label: '${roofPrayed.of(lang)} ${l10n.get(fard)}', lit: prayed ? 0 : 0.8, onTap: () => _pray(fard)),
                        FittedBox(fit: BoxFit.scaleDown, child: Text(roofPrayed.of(lang), style: _large(context, 21 * k))),
                      ]),
              ),
            ]),
          ),
          if (faces.isEmpty)
            Positioned(
              left: 0,
              right: 0,
              top: media.padding.top + h * 0.3,
              child: Column(children: [
                GestureDetector(onTap: () => showRelativeSheet(context, ref), child: FaceRound(lookOf(const Relative(id: '', name: '', relation: 'child')), her: false, size: main, waiting: true)),
                const SizedBox(height: 10),
                TextButton(onPressed: () => showRelativeSheet(context, ref), child: Text(_w(simpleAdd), style: _large(context, 36 * k))),
              ]),
            )
          else ...[
            Positioned(left: 0, right: 0, top: media.padding.top + h * 0.165, child: Center(child: _one(faces.first, main, 40 * k, ring: BigRoundPainter.red, light: const Color(0xFFFFE9A6), wave: true))),
            for (final (i, r) in faces.skip(1).indexed)
              Positioned(
                top: media.padding.top + h * 0.515,
                left: faces.length == 2 ? (wide - small) / 2 : (i == 0 ? null : wide * 0.27 - small / 2 - 8),
                right: faces.length == 2 || i == 1 ? null : wide * 0.27 - small / 2 - 8,
                child: _one(r, small, 27 * k, light: i == 0 ? const Color(0xFFDDE8E4) : const Color(0xFFF7E3C4)),
              ),
            if (living.length > 3)
              Positioned(
                left: 0,
                right: 0,
                top: media.padding.top + h * 0.565,
                child: Center(
                  child: TextButton(
                    onPressed: () => FamilyFacesScreen.open(context, onTap: (c, kin) => kin.person == null ? null : Navigator.of(c).push(MaterialPageRoute<void>(builder: (_) => SimplePerson(kin.id)))),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 12), maximumSize: Size(wide * 0.46 - small, 80)),
                    child: FittedBox(fit: BoxFit.scaleDown, child: Text(_w(simpleAll), style: _large(context, 25 * k, _soft).copyWith(decoration: TextDecoration.underline, decorationColor: const Color(0xFFE9A93C), decorationThickness: 1.6))),
                  ),
                ),
              ),
          ],
          if (VoiceDevice.supported)
            Positioned(
              left: 10,
              right: 10,
              top: low - 14 * k,
              bottom: media.padding.bottom + 4,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.center, children: [
                    SizedBox(
                      width: 96 * k,
                      child: telling
                          ? null
                          : Padding(
                              padding: const EdgeInsetsDirectional.only(end: 12),
                              child: Semantics(
                                button: true,
                                label: _w(wearMe),
                                excludeSemantics: true,
                                child: TapScale(
                                  key: const ValueKey('me'),
                                  onTap: () => WardrobeScreen.open(context),
                                  child: FaceRound(grownLook(ref.watch(myLookProvider), her: ref.read(speaksToHerProvider)), her: ref.read(speaksToHerProvider), size: 76 * k, ring: const Color(0xFFD9A53F), light: const Color(0xFFFFF1CF)),
                                ),
                              ),
                            ),
                    ),
                    BigRound(size: 138 * k, sign: telling ? BigSign.stop : BigSign.mic, color: telling ? BigRoundPainter.red : BigRoundPainter.teal, lit: telling ? 0.4 + voice.level * 0.6 : 0, label: _w(simpleTell), onTap: _mic),
                    SizedBox(
                      width: 96 * k,
                      child: story == null || telling
                          ? null
                          : Padding(
                              padding: const EdgeInsetsDirectional.only(start: 12),
                              child: BigRound(
                                size: 76 * k,
                                sign: voice.playing == story.path ? BigSign.stop : BigSign.play,
                                color: BigRoundPainter.red,
                                label: _w(simpleHear),
                                onTap: () => voice.playing == story.path ? _voice.stopPlaying() : unawaited(_voice.play(story)),
                              ),
                            ),
                    ),
                  ]),
                  Text(telling ? '${_w(simpleTelling)} ${_clock(voice.elapsed)}' : _w(simpleTell), style: _large(context, 36 * k)),
                  Text(_w(simpleKept), style: context.text.titleSmall?.copyWith(color: const Color(0xFF2C4842), fontSize: 15 * k)),
                ]),
              ),
            ),
        ]),
      );
    });
  }

  String _clock(Duration d) => '${d.inMinutes}:${(d.inSeconds % 60).toString().padLeft(2, '0')}';

  Widget _one(Relative r, double size, double words, {Color ring = const Color(0xFF8A6A4E), required Color light, bool wave = false}) => Semantics(
        button: true,
        label: r.name,
        excludeSemantics: true,
        child: TapScale(
          onTap: () => _face(r),
          child: SizedBox(
            width: size + 16,
            child: Column(children: [
              FaceRound(ref.watch(wornProvider).of(r), her: isHer(r), size: size, ring: ring, light: light, mood: wave ? CoachMood.wave : CoachMood.calm, seed: 0.35),
              FittedBox(fit: BoxFit.scaleDown, child: Text(r.name, maxLines: 1, style: _large(context, words))),
            ]),
          ),
        ),
      );
}

/// One of them, filling the page: who they are, said aloud, and "I called".
class SimplePerson extends ConsumerStatefulWidget {
  final String id;
  const SimplePerson(this.id, {super.key});

  @override
  ConsumerState<SimplePerson> createState() => _SimplePersonState();
}

class _SimplePersonState extends ConsumerState<SimplePerson> {
  @override
  Widget build(BuildContext context) {
    final doc = ref.watch(relativesProvider), r = doc.byId(widget.id), lang = ref.watch(localeProvider).languageCode, media = MediaQuery.of(context), night = ref.watch(ambienceProvider).light.stars, me = ref.watch(speaksToHerProvider);
    if (r == null) return const Scaffold(backgroundColor: Color(0xFFE9C38E));
    final her = isHer(r), tie = ref.watch(familyTreeProvider).tie(FamilyTree.me, r.id)?.of(lang) ?? '', today = dayKey(ref.watch(timeProvider)), called = doc.doneOn(today)[r.id] == TieWay.call.name;
    final k = math.min(media.size.width / 390, media.size.height / 800).clamp(0.66, 1.3);
    return Scaffold(
      backgroundColor: const Color(0xFFE9C38E),
      body: MediaQuery(
        data: media.copyWith(textScaler: TextScaler.linear(media.textScaler.scale(1).clamp(1.0, 1.12))),
        child: Stack(children: [
          Positioned.fill(child: LayoutBuilder(builder: (c, box) => RoomStill(size: box.biggest, scale: media.devicePixelRatio.clamp(1.0, 3.0), painter: FacesWallPainter(night: night)))),
          Positioned.fill(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  child: Column(children: [
                const SizedBox(height: 24),
                Stack(clipBehavior: Clip.none, children: [
                  FaceRound(ref.watch(wornProvider).of(r), her: her, size: 260 * k, ring: BigRoundPainter.red, light: const Color(0xFFFFE9A6), mood: called ? CoachMood.happy : CoachMood.wave, seed: 0.35),
                  if (VoiceDevice.supported)
                    Positioned(right: -16 * k, bottom: -4, child: BigRound(size: 88 * k, sign: BigSign.play, color: BigRoundPainter.red, label: const Say('اسمع', 'Listen').of(lang), onTap: () => sayAloud(context, ref, {r.name, if (tie.isNotEmpty) tie}.join('، '), asked: true))),
                ]),
                const SizedBox(height: 10),
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: FittedBox(fit: BoxFit.scaleDown, child: Text(r.name, style: _large(context, 52 * k)))),
                if (tie.isNotEmpty && tie != r.name.trim()) Text(tie, style: _large(context, 31 * k, _soft)),
                SizedBox(height: 24 * k),
                BigRound(
                  size: 118 * k,
                  sign: BigSign.yes,
                  glyph: called ? null : '📞',
                  color: BigRoundPainter.green,
                  label: (her ? simpleCalledHer : simpleCalled).of(lang, her: me),
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    PaperSounds.play(called ? PaperSound.crinkle : PaperSound.check);
                    ref.read(relativesProvider.notifier).mark(today, r.id, TieWay.call);
                    syncSilatFromRelatives(ref, today);
                  },
                ),
                Text((called ? simpleDone : (her ? simpleCalledHer : simpleCalled)).of(lang, her: me), style: _large(context, 34 * k)),
                  ]),
                ),
              ),
            ),
          ),
          PositionedDirectional(top: media.padding.top + 20, start: 4, child: IconButton(iconSize: 38, tooltip: MaterialLocalizations.of(context).backButtonTooltip, icon: const Icon(Icons.arrow_back_rounded, color: _soft), onPressed: () => Navigator.of(context).maybePop())),
        ]),
      ),
    );
  }
}
