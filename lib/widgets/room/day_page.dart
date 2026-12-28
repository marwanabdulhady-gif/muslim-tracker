import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../dashboard/coach_room.dart' show feastLine;
import '../../l10n/app_localizations.dart';
import '../../logic/ambience.dart';
import '../../logic/day_score.dart' show fardPrayers;
import '../../logic/day_talk.dart';
import '../../logic/period_summary.dart' show Period;
import '../../logic/prayer_schedule.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/day_talk_provider.dart';
import '../../providers/voice_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../services/paper_sounds.dart';
import '../../services/voice/speech_model.dart';
import '../../services/voice/voice_device.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ai/ai_widgets.dart' show CoachAvatar, CoachScreen;
import '../ai/quick_actions.dart';
import '../dashboard/hero_header.dart' show formatGregorian, formatHijri;
import '../dashboard/overview.dart' show ZoomRoute;
import '../dashboard/prayer_widgets.dart' show setFard;
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../periods/period_views.dart';
import '../periods/print_sheet.dart' show showPrintSheet;
import '../ui/motion.dart';
import '../voice/speech_widgets.dart';
import 'notebook.dart';
import 'view_switch.dart' show showDayLooks;
import 'page_marks.dart';
import 'day_verse.dart';
import '../companion/photos.dart' show addDayPhoto;
import '../../services/photos/photo_store.dart' show photosSupportedProvider;
import '../../screens/ideas_screen.dart' show IdeaDoor;

const _marks = {
  'prayer': Color(0xFFE9A93C),
  'water': Color(0xFF5B9FCB),
  'quran': Color(0xFF6BAA8A),
  'mood': Color(0xFFD98A86),
  'money': Color(0xFFB9A24C),
  'sport': Color(0xFF9A8FCB),
};

/// What the coach is saying on the page, and what can be answered to it.
typedef PageSays = ({String text, List<(String, VoidCallback)> answers});

/// The day, on the notebook's first page: lanterns and glasses to colour in,
/// and lines where the user writes what they did, in any words. The coach
/// answers under them in green.
class DayPage extends ConsumerStatefulWidget {
  final PageSays? says;
  final ValueChanged<TalkLine> onTold;

  /// The coach is asking what to call the user, and what to do once it's told.
  final bool asksName;
  final ValueChanged<String> onNamed;
  final VoidCallback onInsights, onSettings, onRest;

  /// To the journal, for whoever has one.
  final VoidCallback? onJournal;

  /// Below the last line, for the phone's own bar.
  final double below;

  /// The writing line is being used.
  final FocusNode pen;
  final ValueChanged<bool> onWriting;
  const DayPage({super.key, required this.pen, required this.onWriting, required this.says, required this.onTold, required this.asksName, required this.onNamed, required this.onInsights, required this.onSettings, required this.onRest, this.onJournal, this.below = 0});

  @override
  ConsumerState<DayPage> createState() => _DayPageState();
}

class _DayPageState extends ConsumerState<DayPage> {
  final _input = TextEditingController(), _scroll = ScrollController();
  FocusNode get _focus => widget.pen;
  late final VoiceNotifier _voice = ref.read(voiceProvider.notifier);
  bool _listening = false;
  String? _fresh; // the line being written now
  int _turn = 0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(_writes);
  }

  void _writes() {
    widget.onWriting(_focus.hasFocus);
    if (_focus.hasFocus) _toEnd();
  }

  @override
  void dispose() {
    _focus.removeListener(_writes);
    if (_listening) scheduleMicrotask(_voice.cancelTalk);
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toEnd() {
    if (!mounted) return;
    // once the new line is there, and again when the keyboard has made room
    for (final wait in const [60, 420, 1500]) {
      Timer(Duration(milliseconds: wait), () {
        if (mounted && _scroll.hasClients) _scroll.animateTo(_scroll.position.maxScrollExtent, duration: AppMotion.medium, curve: AppMotion.emphasized);
      });
    }
  }

  void _tell() {
    final said = _input.text.trim();
    if (said.isEmpty) return;
    HapticFeedback.lightImpact();
    PaperSounds.play(PaperSound.check);
    _input.clear();
    // it had asked what to call the user, so this is their name
    if (widget.asksName && said.length < 25 && !said.contains(RegExp(r'[0-9٠-٩]')) && said.split(' ').length < 3) {
      final prefs = ref.read(companionPrefsProvider.notifier), l10n = AppLocalizations.of(context);
      if (hear(said, l10n).sure.isEmpty) {
        prefs.set(ref.read(companionPrefsProvider).copyWith(name: said, met: true));
        return widget.onNamed(said);
      }
    }
    final line = tellTheDay(ref, AppLocalizations.of(context), said, turn: _turn++);
    setState(() => _fresh = line.id);
    widget.onTold(line);
    _toEnd();
  }

  Future<void> _listen() async {
    if (_listening) return;
    // From the first tap: finding the model takes a moment after the app
    // opens, and a second start would hide the first one's recording.
    setState(() => _listening = true);
    if (!await ref.read(speechProvider.notifier).ready) {
      if (!mounted) return;
      setState(() => _listening = false);
      return showSpeechModel(context);
    }
    if (!mounted) return;
    var how = VoiceStart.ok;
    String? words, problem;
    try {
      (how, words) = await _voice.listen();
      if (words == '') problem = 'talkNothing';
    } on TimeoutException {
      problem = 'voiceTooSlow';
    }
    if (!mounted) return;
    setState(() => _listening = false);
    showMicProblem(context, ref, how);
    if (problem != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get(problem))));
    // left on the line, to fix a misheard word before it's written
    if (words != null && words.isNotEmpty) _input.text = '${_input.text} $words'.trim();
  }

  void _rub(TalkLine line) {
    PaperSounds.play(PaperSound.crinkle);
    rubOut(ref, line);
    if (_input.text.trim().isEmpty) _input.text = line.said; // to write it another way
  }

  void _ask(String question) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => CoachScreen(ask: question)));

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider), lines = ref.watch(talkTodayProvider), says = widget.says;
    final around = ref.watch(ambienceProvider), water = ref.watch(habitsProvider).contains('water') && !around.fasting;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: SingleChildScrollView(controller: _scroll, padding: const EdgeInsets.only(bottom: 4), child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          PageTop(onInsights: widget.onInsights, onSettings: widget.onSettings),
          if (around.resting) Align(alignment: AlignmentDirectional.centerStart, child: InkWord(l10n.get('rukhsahTitle'), onTap: widget.onRest, patch: const Color(0xFFD98A86), on: true)) else const DayLanterns(),
          if (water) const DayGlasses(),
          const DayVerseCard(),
          const IdeaDoor(inPage: true),
          if (says != null) ...[
            const SizedBox(height: 6),
            Handwritten(says.text, key: ValueKey(says.text), color: context.coachInk, writes: true, size: 23),
            if (says.answers.isNotEmpty) Wrap(spacing: 6, children: [for (final (label, act) in says.answers) InkWord(label, small: true, color: context.coachInk, patch: const Color(0xFF6BAA8A), onTap: act)]),
          ],
          for (final l in lines) _Line(l, key: ValueKey(l.id), fresh: l.id == _fresh, onRub: () => _rub(l), onPick: (p) => answerLine(ref, l10n, l, p, turn: _turn++), onAsk: () => _ask(l.said), onGrown: _toEnd),
        ])),
      ),
      Padding(
        padding: EdgeInsets.only(bottom: widget.below + 4),
        child: _listening && ref.watch(voiceProvider.select((s) => s.mic)) == MicUse.talk
            ? RecordingBar(onDone: _voice.finishTalk, onCancel: _voice.cancelTalk, doneLabel: l10n.get('ok'), color: context.coachInk)
            : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    focusNode: _focus,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _tell(),
                    cursorColor: context.myInk,
                    style: TextStyle(fontFamily: l10n.isRtl ? 'Aref Ruqaa' : 'Caveat', fontFamilyFallback: const ['Aref Ruqaa', 'Caveat'], fontSize: 24, color: context.myInk, height: 1.36),
                    decoration: InputDecoration(
                      hintText: _listening && ref.watch(voiceProvider.select((s) => s.hearing)) ? l10n.get('companionHearing') : l10n.get('talkWrite', her: her),
                      hintStyle: TextStyle(fontFamily: l10n.isRtl ? 'Aref Ruqaa' : 'Caveat', fontSize: 23, color: context.pencil.withValues(alpha: 0.85), height: 1.36),
                      filled: false,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),
                if (ref.watch(photosSupportedProvider)) _Tap(label: l10n.get('momentsPhoto'), onTap: () => addDayPhoto(context, ref), child: Doodle(Icons.photo_camera_outlined, size: 28, color: context.pencil)),
                if (speechSupported) _Tap(label: l10n.get('talk'), onTap: _listening ? null : _listen, child: PageMark.mic()),
                ValueListenableBuilder(
                  valueListenable: _input,
                  builder: (context, v, _) => _Tap(label: l10n.get('talkSend', her: her), onTap: v.text.trim().isEmpty ? _focus.requestFocus : _tell, child: PageMark.pen(ready: v.text.trim().isNotEmpty)),
                ),
              ]),
      ),
    ]);
  }
}

class _Tap extends StatelessWidget {
  final String label;
  final VoidCallback? onTap, onLongPress;
  final Widget child;
  const _Tap({required this.label, required this.onTap, required this.child, this.onLongPress});

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        child: TapScale(onTap: onTap, onLongPress: onLongPress, child: SizedBox(width: 46, height: 46, child: Center(child: child))),
      );
}

/// The top of the day's page: its date, the ways to the coach's talk, the
/// statistics and the settings, and the day, week and month.
class PageTop extends ConsumerWidget {
  final VoidCallback onInsights, onSettings;
  const PageTop({super.key, required this.onInsights, required this.onSettings});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), lang = ref.watch(localeProvider).languageCode, day = ref.watch(currentDateProvider), period = ref.watch(periodProvider);
    final her = ref.watch(speaksToHerProvider), today = DateUtils.isSameDay(day, ref.watch(timeProvider));
    final feast = feastLine(ref.watch(ambienceProvider).feast, l10n);
    void to(Period p) {
      HapticFeedback.selectionClick();
      setPeriod(ref, p);
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            FittedBox(fit: BoxFit.scaleDown, child: Text(formatGregorian(day, lang), style: context.text.headlineSmall?.copyWith(color: context.myInk, height: 1.25))),
            FittedBox(fit: BoxFit.scaleDown, child: Text(formatHijri(day, lang), style: context.text.labelLarge?.copyWith(color: context.pencil, height: 1.3))),
          ]),
        ),
        Builder(
          builder: (context) => _Tap(
            label: l10n.get('coachTitle'),
            onLongPress: () => showQuickActions(context, ref),
            onTap: () {
              final box = context.findRenderObject() as RenderBox;
              Navigator.of(context).push(ZoomRoute(origin: box.localToGlobal(Offset.zero) & box.size, builder: (_) => const CoachScreen()));
            },
            child: const ClipOval(child: CoachAvatar(size: 38)),
          ),
        ),
        _Tap(label: l10n.get('dayLooksTitle'), onTap: () => showDayLooks(context), child: Doodle(Icons.auto_stories_outlined, size: 25, color: context.myInk)),
        _Tap(label: l10n.get('print'), onTap: () => showPrintSheet(context, ref), child: Doodle(Icons.print_outlined, size: 25, color: context.myInk)),
        _Tap(label: l10n.get('insights'), onTap: onInsights, child: EmojiGlyph('📊', size: 27, color: context.myInk)),
        _Tap(label: l10n.get('settings'), onTap: onSettings, child: EmojiGlyph('⚙️', size: 27, color: context.myInk)),
      ]),
      if (feast != null && today && period == Period.day)
        Text(feast, maxLines: 2, overflow: TextOverflow.ellipsis, style: context.text.labelLarge?.copyWith(color: context.pencil, height: 1.35)),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: AlignmentDirectional.centerStart,
        child: Row(children: [
          InkWord(l10n.get('deskDay'), small: true, on: period == Period.day, onTap: () => to(Period.day)),
          const SizedBox(width: 4),
          InkWord(l10n.get('deskWeek'), small: true, on: period == Period.week, patch: const Color(0xFF6BAA8A), onTap: () => to(Period.week)),
          const SizedBox(width: 4),
          InkWord(l10n.get('deskMonth'), small: true, on: period == Period.month, patch: const Color(0xFF9A8FCB), onTap: () => to(Period.month)),
          const SizedBox(width: 4),
          if (today || period != Period.day)
            _Tap(
              label: l10n.get('deskPast'),
              onTap: () async {
                final now = DateTime.now(), picked = await showDatePicker(context: context, firstDate: DateTime(2024), lastDate: now, initialDate: day.isAfter(now) ? now : day);
                if (picked != null && context.mounted) openDay(ref, picked);
              },
              child: EmojiGlyph('🗓️', size: 24, color: context.pencil),
            )
          else
            InkWord(l10n.get('deskToday', her: her), small: true, patch: const Color(0xFFD98A86), onTap: () => openDay(ref, DateTime.now())),
        ]),
      ),
      // the day has one look: the notebook (the room is under it)
    ]);
  }
}

/// The day's five prayers as lanterns; a tap lights one, or puts it out again.
class DayLanterns extends ConsumerWidget {
  const DayLanterns({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context), status = ref.watch(dailyEntryProvider).prayerStatus, s = ref.watch(scheduleProvider), now = currentTime(ref);
    final current = s.currentFard(now), still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Row(children: [
      for (final k in fardPrayers)
        Expanded(
          child: Builder(builder: (context) {
            final lit = status[k]?.fard == true, come = !now.isBefore(s.timeOf(k)!);
            return Semantics(
              button: come,
              checked: lit,
              label: l10n.get(k),
              excludeSemantics: true,
              child: TapScale(
                onTap: come
                    ? () {
                        HapticFeedback.lightImpact();
                        setFard(context, ref, k, !lit);
                      }
                    : null,
                child: Column(children: [
                  TweenAnimationBuilder(
                    tween: Tween(end: lit ? 1.0 : 0.0),
                    duration: still ? Duration.zero : const Duration(milliseconds: 700),
                    builder: (context, v, _) => PageMark.lantern(v, due: k == current),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(l10n.get(k), style: context.text.labelMedium?.copyWith(color: k == current || lit ? context.myInk : context.pencil, fontWeight: k == current ? FontWeight.w800 : FontWeight.w500, height: 1.25)),
                  ),
                ]),
              ),
            );
          }),
        ),
    ]);
  }
}

/// Eight glasses; the next empty one is filled by a tap, the last full one
/// emptied.
class DayGlasses extends ConsumerWidget {
  const DayGlasses({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cups = ref.watch(dailyEntryProvider).waterIntake, l10n = AppLocalizations.of(context), still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Row(children: [
      for (var i = 0; i < 8; i++)
        Expanded(
          child: Semantics(
            button: true,
            checked: i < cups,
            label: '${l10n.get('roomGlass')} ${i + 1}',
            excludeSemantics: true,
            child: TapScale(
              onTap: () {
                HapticFeedback.lightImpact();
                ref.read(dailyEntryProvider.notifier).updateWaterIntake(i < cups ? i : i + 1);
              },
              child: SizedBox(
                height: 46,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: TweenAnimationBuilder(tween: Tween(end: i < cups ? 1.0 : 0.0), duration: still ? Duration.zero : AppMotion.slow, builder: (context, v, _) => PageMark.glass(v)),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}

/// One thing the user wrote, and what came of it.
class _Line extends StatefulWidget {
  final TalkLine line;
  final bool fresh;
  final VoidCallback onRub, onAsk, onGrown;
  final ValueChanged<int> onPick;
  const _Line(this.line, {super.key, required this.fresh, required this.onRub, required this.onPick, required this.onAsk, required this.onGrown});

  @override
  State<_Line> createState() => _LineState();
}

class _LineState extends State<_Line> {
  late int _stage = widget.fresh ? 0 : 2; // writing, then answered, then all of it

  void _to(int stage) {
    if (!mounted || _stage >= stage) return;
    setState(() => _stage = stage);
    widget.onGrown();
  }

  @override
  Widget build(BuildContext context) {
    final l = widget.line, l10n = AppLocalizations.of(context), ask = l.asks.firstOrNull, did = l.did.isNotEmpty || l.asks.isNotEmpty;
    final marks = [for (final m in understood(l.said, logged: did)) (from: m.from, to: m.to, color: _marks[m.about]!)];
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: Handwritten(l.said, color: context.myInk, size: 27, marks: marks, writes: widget.fresh, onWritten: () => _to(l.reply.isEmpty ? 2 : 1))),
          if (_stage > 0 && l.mood != null) Padding(padding: const EdgeInsets.only(top: 4), child: PageMark.face(l.mood!)),
          _Tap(label: l10n.get('talkRub'), onTap: widget.onRub, child: PageMark.eraser()),
        ]),
        if (_stage > 0) ...[
          if (l.noted.isNotEmpty)
            Wrap(spacing: 14, runSpacing: 2, children: [
              for (final n in l.noted) InkText(n.startsWith('☐') || n.startsWith('✓') ? n : '✓ $n', style: context.text.bodyMedium?.copyWith(color: context.pencil, height: 1.4)),
            ]),
          if (l.reply.isNotEmpty) Handwritten(l.reply, key: ValueKey(l.reply), color: context.coachInk, size: 23, writes: widget.fresh, onWritten: () => _to(2)),
          if (_stage > 1 && ask != null) ...[
            Handwritten(askText(ask, l10n), key: ValueKey('${ask.kind}${ask.about}'), color: context.coachInk, size: 23, writes: widget.fresh, onWritten: widget.onGrown),
            Wrap(spacing: 8, children: [for (final p in ask.picks) InkWord(pickText(ask, p, l10n), onTap: () => widget.onPick(p))]),
          ],
          if (_stage > 1 && l.question) Align(alignment: AlignmentDirectional.centerStart, child: InkWord(l10n.get('talkOpenCoach'), color: context.coachInk, onTap: widget.onAsk)),
        ],
      ]),
    );
  }
}
