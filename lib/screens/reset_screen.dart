import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/quran/quran_text.dart';
import '../data/revelation.dart';
import '../l10n/app_localizations.dart';
import '../logic/room_map.dart';
import '../providers/companion_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/dashboard/door_pill.dart';
import '../widgets/illustrations/calm_icons.dart';
import '../widgets/illustrations/coach.dart' show CoachMood;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/held_icons.dart' show mendedHeartPainter, worryPainter;
import '../widgets/journal/cover.dart';
import '../widgets/journal/paper.dart';
import '../widgets/revelation/mint_note.dart';
import '../widgets/revelation/room_round.dart';
import 'calm_screen.dart' show BreathRing, CalmScreen;

const _calm = Color(0xFF4F7F95);

/// The four doors of «خفّف عنك»: whispers and sadness, anger, a slip or a
/// pull, and worry over work and provision. Each is a few small things done
/// with the coach, one at a time. Nothing is asked, counted or kept. Each but
/// anger opens on a verse and then on what to say, before anything to do.
enum ResetDoor { whispers, anger, slip, worry, sad }

/// One thing to do: what the coach shows, the words, and the button that says
/// it's done. A step with [breathe] is the breathing circle.
class _Step {
  final CoachScene scene;
  final CoachMood? mood;
  final String title, line, done;
  final bool seek, breathe;
  const _Step(this.title, this.line, this.done, {this.scene = CoachScene.rest, this.mood, this.seek = false, this.breathe = false});

  /// Where in the room it is done.
  (RoomNook, CoachMood) get place => switch (scene) {
        CoachScene.desk => (RoomNook.desk, CoachMood.write),
        CoachScene.hello when seek => (RoomNook.rug, CoachMood.dua),
        CoachScene.hello => (RoomNook.seat, mood ?? CoachMood.care),
        CoachScene.proud => (RoomNook.seat, CoachMood.happy),
        _ => (RoomNook.seat, mood ?? CoachMood.calm),
      };
}

/// A step that is only a word of revelation on its note: to read, or to say.
class _WordStep {
  final Word word;
  final String? lead; // written small over it
  final String done;
  final RoomNook nook;
  final CoachMood mood;
  final bool bare;
  const _WordStep(this.word, this.done, {this.lead, this.nook = RoomNook.seat, this.mood = CoachMood.think, this.bare = false});
}

/// What comes first behind [door]: its verse, and then what to say. The
/// whispers have their own "seek refuge" step for that, so it isn't twice.
List<_WordStep> _wordsOf(ResetDoor door) => [
      if (doorVerses[door.name] case final verse? when verse.shows) _WordStep(verse, 'rsRead'),
      if (doorSayings[door.name] case final word? when word.shows)
        door == ResetDoor.slip
            ? _WordStep(word, 'rsWill', lead: 'rsFromHim', mood: CoachMood.calm)
            : _WordStep(word, 'calmSaid', lead: 'rsSeek', nook: RoomNook.rug, mood: CoachMood.dua, bare: true),
    ];

const _steps = {
  ResetDoor.whispers: [
    _Step('rsSeek', 'rsSeekLine', 'calmSaid', scene: CoachScene.hello, mood: CoachMood.dua, seek: true),
    _Step('rsMove', 'rsMoveLine', 'rsMoved'),
    _Step('calmBreathe', 'calmBreatheLine', 'calmEnough', breathe: true),
  ],
  // sadness is not the devil's: sitting, breathing, and someone to talk to
  ResetDoor.sad: [
    _Step('rsSadSit', 'rsSadSitLine', 'rsMoved', scene: CoachScene.rest),
    _Step('calmBreathe', 'calmBreatheLine', 'calmEnough', breathe: true),
    _Step('rsSadTell', 'rsSadTellLine', 'rsWill', scene: CoachScene.hello),
  ],
  ResetDoor.slip: [
    _Step('rsLeave', 'rsLeaveLine', 'rsLeft', scene: CoachScene.hello),
    _Step('rsWater', 'rsWaterLine', 'rsMoved'),
    _Step('rsInstead', 'rsInsteadLine', 'rsWill', scene: CoachScene.proud),
  ],
  ResetDoor.worry: [
    _Step('rsAway', 'rsAwayLine', 'rsLeft', scene: CoachScene.rest),
    _Step('calmBreathe', 'calmBreatheLine', 'calmEnough', breathe: true),
    _Step('rsFirst', 'rsFirstLine', 'rsWill', scene: CoachScene.desk),
  ],
};

const _after = {
  ResetDoor.whispers: ('calmAfter', 'rsAfterWhispers'),
  ResetDoor.sad: ('calmAfter', 'rsAfterSad'),
  ResetDoor.slip: ('rsAfterSlip', 'rsAfterSlipLine'),
  ResetDoor.worry: ('calmAfter', 'rsAfterWorry'),
};

/// The four doors, two by two, quiet until one is opened.
class ResetDoors extends ConsumerWidget {
  const ResetDoors({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider);
    Widget door(ResetDoor d) => DoorPill(
          painter: switch (d) { ResetDoor.whispers || ResetDoor.sad => whispersPainter, ResetDoor.anger => kettlePainter, ResetDoor.slip => mendedHeartPainter, ResetDoor.worry => worryPainter },
          color: _calm,
          seed: 40 + d.index,
          label: l10n.get('rsDoor_${d.name}', her: her),
          onTap: () => d == ResetDoor.anger ? CalmScreen.open(context) : ResetScreen.open(context, d),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text(l10n.get('rsAsk', her: her), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: context.palette.muted)),
      const SizedBox(height: 10),
      Row(children: [Expanded(child: door(ResetDoor.whispers)), const SizedBox(width: 8), Expanded(child: door(ResetDoor.anger))]),
      const SizedBox(height: 8),
      Row(children: [Expanded(child: door(ResetDoor.slip)), const SizedBox(width: 8), Expanded(child: door(ResetDoor.worry))]),
    ]);
  }
}

class ResetScreen extends ConsumerStatefulWidget {
  final ResetDoor door;
  const ResetScreen(this.door, {super.key});

  static Future<void> open(BuildContext context, ResetDoor door) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => ResetScreen(door)));

  @override
  ConsumerState<ResetScreen> createState() => _ResetScreenState();
}

class _ResetScreenState extends ConsumerState<ResetScreen> {
  int _step = 0;

  /// Behind the whispers-or-sadness door, which of the two; asked first.
  late ResetDoor? _door = widget.door == ResetDoor.whispers ? null : widget.door;

  List<_WordStep> get _words => _wordsOf(_door!);
  List<_Step> get _acts => _steps[_door]!;
  int get _count => _words.length + _acts.length;

  void _next() {
    HapticFeedback.selectionClick();
    setState(() => _step = (_step + 1) % (_count + 1));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final her = ref.watch(speaksToHerProvider);
    String say(String key) => l10n.get(key, her: her);
    Text line(String key) => Text(say(key), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5));
    if (_door == null) return _choose(context, say, p);
    final words = _words, last = _step == _count;
    final w = _step < words.length ? words[_step] : null;
    final s = last || w != null ? null : _acts[_step - words.length];
    final quran = ref.watch(quranTextProvider).valueOrNull;
    // the picture makes way on a low screen, so the words are whole in sight
    final round = (MediaQuery.sizeOf(context).height * 0.27).clamp(120.0, 236.0);

    final List<Widget> body;
    if (w != null) {
      body = [
        RoomRound(w.nook, w.mood, size: round),
        const SizedBox(height: 18),
        if (quran != null)
          MintNote(
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (w.lead case final lead?) Text(say(lead), textAlign: TextAlign.center, style: noteHand(context, size: 17)),
              WordText(w.word, quran, size: 24, bare: w.bare),
              Text(wordSource(l10n, w.word, quran), textAlign: TextAlign.center, style: noteHand(context)),
            ]),
          ),
      ];
    } else if (s == null) {
      final (title, words) = _after[_door]!;
      body = [
        RoomRound(RoomNook.seat, CoachMood.care, size: round),
        const SizedBox(height: 14),
        Text(say(title), textAlign: TextAlign.center, style: bigTitle(context)),
        const SizedBox(height: 6),
        line(words),
      ];
    } else if (s.breathe) {
      body = [Text(say(s.title), textAlign: TextAlign.center, style: bigTitle(context)), const SizedBox(height: 6), line(s.line), const SizedBox(height: 22), BreathRing(onDone: _next)];
    } else if (s.seek && seekWord.shows && quran != null) {
      // the same step, on the note the other words are on
      body = [
        RoomRound(s.place.$1, s.place.$2, size: round),
        const SizedBox(height: 18),
        MintNote(
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(say(s.title), textAlign: TextAlign.center, style: noteHand(context, size: 17)),
            WordText(seekWord, quran, size: 27, bare: true),
            Text(say(s.line), textAlign: TextAlign.center, style: noteHand(context)),
          ]),
        ),
      ];
    } else {
      body = [
        RoomRound(s.place.$1, s.place.$2, size: round),
        const SizedBox(height: 14),
        Text(say(s.title), textAlign: TextAlign.center, style: bigTitle(context)),
        const SizedBox(height: 6),
        if (s.seek)
          Text('أعوذ بالله من الشيطان الرجيم', textAlign: TextAlign.center, textDirection: TextDirection.rtl, style: bigTitle(context, size: 31).copyWith(fontFamily: 'Amiri', height: 1.6)),
        line(s.line),
      ];
    }

    return Scaffold(
      backgroundColor: p.paper,
      body: PaperBackground(
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              const BackButton(),
              Expanded(child: Text(say('rsDoor_${widget.door.name}'), textAlign: TextAlign.center, style: bigTitle(context, size: 24))),
              const SizedBox(width: 48),
            ]),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  child: AnimatedSwitcher(duration: AppMotion.medium, child: Column(key: ValueKey(_step), children: body)),
                ),
              ),
            ),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (var i = 0; i < _count; i++)
                Container(width: 12, height: 12, margin: const EdgeInsets.all(5), decoration: BoxDecoration(shape: BoxShape.circle, color: i <= _step ? _calm : p.border)),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 4),
              child: InkButton(label: say(last ? 'calmBetter' : w?.done ?? s!.done), onPressed: last ? () => Navigator.of(context).pop() : _next),
            ),
            SizedBox(height: 48, child: last ? TextButton(onPressed: _next, child: Text(say('calmAgain'), style: context.text.titleSmall?.copyWith(color: p.pen))) : null),
          ]),
        ),
      ),
    );
  }

  /// Whispers, or sadness: each has its own way, so a sad heart isn't told
  /// it is the devil.
  Widget _choose(BuildContext context, String Function(String) say, AppPalette p) => Scaffold(
        backgroundColor: p.paper,
        body: PaperBackground(
          child: SafeArea(
            child: Column(children: [
              Row(children: [const BackButton(), Expanded(child: Text(say('rsDoor_whispers'), textAlign: TextAlign.center, style: bigTitle(context, size: 24))), const SizedBox(width: 48)]),
              Expanded(
                child: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: Column(children: [
                      RoomRound(RoomNook.seat, CoachMood.calm, size: (MediaQuery.sizeOf(context).height * 0.27).clamp(120.0, 236.0)),
                      const SizedBox(height: 14),
                      Text(say('rsWhich'), textAlign: TextAlign.center, style: bigTitle(context)),
                      const SizedBox(height: 20),
                      InkButton(label: say('rsWhichWhispers'), onPressed: () => setState(() => _door = ResetDoor.whispers)),
                      const SizedBox(height: 10),
                      InkButton(label: say('rsWhichSad'), onPressed: () => setState(() => _door = ResetDoor.sad)),
                    ]),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
}
