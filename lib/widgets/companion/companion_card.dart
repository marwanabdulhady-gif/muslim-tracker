import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'coach_moment.dart';
import '../illustrations/coach_scenes.dart';
import '../../data/docs/heart.dart';
import '../../data/docs/moments.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/companion.dart';
import '../../logic/prayer_schedule.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/preferences_provider.dart';
import '../../providers/voice_provider.dart';
import '../../services/notification_service.dart';
import '../../services/paper_sounds.dart';
import '../../services/photos/photo_store.dart';
import '../../services/voice/speech_model.dart';
import '../../services/voice/voice_device.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../ai/ai_widgets.dart';
import '../illustrations/figures.dart';
import '../journal/decor.dart';
import '../journal/doodle_icons.dart';
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import '../voice/speech_widgets.dart';
import 'photos.dart';

/// Reads [text] in the coach's voice. [asked]: the user tapped to hear it, so
/// a missing voice is worth explaining.
Future<void> sayAloud(BuildContext context, WidgetRef ref, String text, {bool asked = false}) async {
  if (!VoiceDevice.supported) return;
  final how = await ref.read(voiceProvider.notifier).speak(text, ref.read(localeProvider).languageCode);
  if (asked && context.mounted) showMicProblem(context, ref, how);
}

/// Makes sure what's written next lands on today's page.
void openToday(WidgetRef ref) {
  if (!DateUtils.isSameDay(ref.read(currentDateProvider), DateTime.now())) {
    ref.read(currentDateProvider.notifier).state = DateTime.now();
  }
}

/// Turns the coach's messages on, once the phone allows notifications.
/// [adhkar]: the adhkar reminders come with them.
Future<void> letItTalk(BuildContext context, WidgetRef ref, {bool adhkar = false}) async {
  final reminders = ref.read(remindersProvider.notifier);
  if (!await NotificationService.requestPermission()) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get('notifDenied'))));
    }
    return;
  }
  if (!context.mounted) return;
  reminders.set(ref.read(remindersProvider).copyWith(companion: true, azkar: adhkar ? true : null));
}

/// "What should I call you?": asked once, and fine to pass on.
class NameField extends ConsumerStatefulWidget {
  final Color ink;
  final ValueChanged<String>? onNamed;
  const NameField({super.key, required this.ink, this.onNamed});

  @override
  ConsumerState<NameField> createState() => _NameFieldState();
}

class _NameFieldState extends ConsumerState<NameField> {
  final _name = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _done() {
    final name = _name.text.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (name.isEmpty) return;
    PaperSounds.play(PaperSound.check);
    FocusScope.of(context).unfocus();
    widget.onNamed?.call(name);
    final prefs = ref.read(companionPrefsProvider.notifier);
    prefs.set(ref.read(companionPrefsProvider).copyWith(name: name, met: true));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          Expanded(
            child: TextField(
              controller: _name,
              textInputAction: TextInputAction.done,
              textCapitalization: TextCapitalization.words,
              inputFormatters: [LengthLimitingTextInputFormatter(24)],
              onSubmitted: (_) => _done(),
              style: context.text.titleMedium?.copyWith(color: widget.ink),
              decoration: InputDecoration(
                hintText: l10n.get('companionNameHint'),
                hintStyle: context.text.bodyMedium?.copyWith(color: widget.ink.withValues(alpha: 0.55)),
              ),
            ),
          ),
          IconButton(tooltip: l10n.get('save'), onPressed: _done, icon: Doodle(Icons.check_rounded, size: 22, color: widget.ink)),
        ]),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: widget.ink.withValues(alpha: 0.7)),
          onPressed: () => ref.read(companionPrefsProvider.notifier).set(ref.read(companionPrefsProvider).copyWith(met: true)),
          child: Text(l10n.get('companionNameSkip')),
        ),
      ],
    );
  }
}

/// Brings [context]'s place on the page into view, once it's laid out.
void scrollHere(BuildContext context) => WidgetsBinding.instance.addPostFrameCallback((_) {
      if (context.mounted) Scrollable.ensureVisible(context, alignment: 0.25, duration: AppMotion.medium, curve: AppMotion.emphasized);
    });

/// A hand-drawn chip: the coach's one-tap answers.
class AnswerChip extends StatelessWidget {
  final String emoji, label;
  final bool selected;
  final Color ink;
  final VoidCallback onTap;
  const AnswerChip({
    super.key,
    required this.emoji,
    required this.label,
    required this.onTap,
    this.selected = false,
    this.ink = const Color(0xFF2E2614),
  });

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        selected: selected,
        child: TapScale(
          onTap: onTap,
          child: SketchBorder(
            color: ink.withValues(alpha: selected ? 0.9 : 0.45),
            width: selected ? 2 : 1.3,
            seed: label.length + emoji.length,
            fill: selected ? const Color(0x66FFE066) : const Color(0x55FFFFFF),
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              EmojiGlyph(emoji, size: 22, color: ink),
              const SizedBox(width: 6),
              Flexible(child: Text(label, style: context.text.titleSmall?.copyWith(color: ink, height: 1.2))),
            ]),
          ),
        ),
      );
}

/// The coach dropping by: it asks what the user is doing, listens, answers,
/// and writes it into the day.
class CompanionCard extends ConsumerStatefulWidget {
  const CompanionCard({super.key});

  @override
  ConsumerState<CompanionCard> createState() => _CompanionCardState();
}

class _CompanionCardState extends ConsumerState<CompanionCard> {
  final _input = TextEditingController();
  bool _writing = false;
  Say? _reply;
  bool _wantsTalk = false; // a hard day: offer the coach's page
  String? _met; // the name just given: the coach is pleased to meet them
  /// The coach keeps the user company in what they're doing.
  static const _doing = {
    'work': [CoachMood.write, CoachMood.thumb],
    'study': [CoachMood.read, CoachMood.hush],
    'family': [CoachMood.hug, CoachMood.gift, CoachMood.dates],
    'road': [CoachMood.walk],
    'sport': [CoachMood.run, CoachMood.strong],
    'rest': [CoachMood.tea, CoachMood.dates, CoachMood.laugh],
    'task_done': [CoachMood.clap, CoachMood.jump, CoachMood.thumb],
    'task_going': [CoachMood.proud, CoachMood.strong],
    'task_not': [CoachMood.come],
  };

  CoachMood _mood = CoachMood.happy;
  Timer? _leave;

  @override
  void dispose() {
    _leave?.cancel();
    _input.dispose();
    super.dispose();
  }

  void _answered(Visit visit, Say reply, {CoachMood mood = CoachMood.happy, bool talk = false}) {
    HapticFeedback.selectionClick();
    PaperSounds.play(PaperSound.check);
    _over(visit);
    setState(() {
      _reply = reply;
      _mood = mood;
      _wantsTalk = talk;
      _writing = false;
    });
    if (ref.read(companionPrefsProvider).aloud) sayAloud(context, ref, reply.of(ref.read(localeProvider).languageCode, her: ref.read(speaksToHerProvider)));
  }

  /// This part of the day was answered. A talk started from a message counts
  /// for it only if it was still waiting.
  void _over(Visit visit) {
    ref.read(talkNowProvider.notifier).state = false;
    if (ref.read(visitProvider) == visit) ref.read(visitsProvider.notifier).close(visit, DateTime.now());
  }

  void _did(Visit visit, Activity a) {
    final now = DateTime.now();
    ref.read(momentsProvider.notifier).add(now, kind: a.id, emoji: a.emoji);
    if (a.id == 'task_done') {
      openToday(ref);
      ref.read(dailyEntryProvider.notifier).updateMainTaskCompleted(true);
    }
    _answered(visit, pickReply(a.replies, now), mood: pickDaily(_doing[a.id] ?? const [CoachMood.happy], now));
  }

  void _felt(Visit visit, MoodOption m) {
    final now = DateTime.now(), day = dayKey(now);
    if (ref.read(heartProvider).moodsOn(day)['night'] != m.emoji) ref.read(heartProvider.notifier).setMood(day, 'night', m.emoji);
    ref.read(momentsProvider.notifier).add(now, kind: 'mood_${m.score}', emoji: m.emoji);
    _answered(visit, replyToMood(m.score, morning: false), mood: m.score >= 3 ? pickDaily(const [CoachMood.happy, CoachMood.flower, CoachMood.laugh], now) : (m.score == 1 ? CoachMood.hug : CoachMood.care), talk: m.score == 1);
  }

  void _write(Visit? visit) {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    final now = DateTime.now();
    ref.read(momentsProvider.notifier).add(now, emoji: '✍️', text: text);
    _input.clear();
    FocusScope.of(context).unfocus();
    _answered(visit ?? visitAt(PrayerSchedule.of(ref.read(cityProvider), now), now) ?? Visit.night, pickReply(noteReplies, now));
  }

  void _close(Visit visit) {
    PaperSounds.play(PaperSound.crinkle);
    _over(visit);
    setState(() => _writing = false);
  }

  @override
  Widget build(BuildContext context) {
    final visit = ref.watch(noteVisitProvider);
    final meeting = _met != null || ref.watch(asksNameProvider);
    ref.listen(showNoteProvider, (_, __) => scrollHere(context));
    ref.listen(visitProvider, (_, next) {
      if (next != null) setState(() => _reply = null); // a new visit
    });
    ref.listen(talkNowProvider, (_, next) {
      if (next) setState(() => _reply = null);
    });
    final show = meeting || visit != null || _reply != null;
    return AnimatedSize(
      duration: AppMotion.medium,
      curve: AppMotion.emphasized,
      alignment: Alignment.topCenter,
      child: show ? (meeting ? _meet(context) : _card(context, visit)) : const SizedBox(width: double.infinity),
    );
  }

  static const _ink = Color(0xFF2E2614), _soft = Color(0xFF6B5C33);

  /// The first meeting: what's your name, then may I talk to you?
  Widget _meet(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = ref.watch(localeProvider).languageCode;
    final her = ref.watch(speaksToHerProvider);
    final name = _met;
    if (name == null) {
      return _note(context, l10n.get('companionAskName', her: her), CoachMood.wave, [
        NameField(ink: _ink, onNamed: (n) => setState(() => _met = n)),
      ]);
    }
    final offer = !ref.watch(remindersProvider).companion;
    return _note(context, pleased(name).of(lang, her: her), CoachMood.happy, [
      if (offer) Text(l10n.get('companionOffer'), style: context.text.bodyLarge?.copyWith(color: _ink)),
      if (offer) const SizedBox(height: 8),
      Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        if (offer) ...[
          PaperButton(
            label: l10n.get('companionOfferYes'),
            filled: true,
            color: const Color(0xFF9A5A3B),
            onTap: () async {
              await letItTalk(context, ref);
              if (mounted) setState(() => _met = null);
            },
          ),
          _link(l10n.get('nsLater'), _soft, () => setState(() => _met = null)),
        ] else
          _link(l10n.get('nsOk'), _soft, () => setState(() => _met = null)),
      ]),
    ]);
  }

  Widget _card(BuildContext context, Visit? visit) {
    final l10n = AppLocalizations.of(context);
    final lang = ref.watch(localeProvider).languageCode;
    final her = ref.watch(speaksToHerProvider);
    final task = ref.watch(openTaskProvider);
    final reply = _reply;
    final line = (reply ?? ref.watch(openingProvider)!).of(lang, her: her);

    return _note(context, line, reply == null ? (_writing ? CoachMood.listen : CoachMood.wave) : _mood, [
      if (reply == null) ...[
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: switch (visit!) {
            Visit.night => [
                for (final m in adultMoods) AnswerChip(emoji: m.emoji, label: l10n.get(m.labelKey), onTap: () => _felt(visit, m)),
              ],
            Visit.evening when task.isNotEmpty => [
                for (final a in taskAnswers) AnswerChip(emoji: a.emoji, label: a.name.of(lang, her: her), onTap: () => _did(visit, a)),
              ],
            _ => [
                for (final a in activities) AnswerChip(emoji: a.emoji, label: a.name.of(lang, her: her), onTap: () => _did(visit, a)),
              ],
          },
        ),
        if (_writing) ...[
          const SizedBox(height: 8),
          TellField(controller: _input, onDone: () => _write(visit), ink: _ink),
        ],
        const SizedBox(height: 4),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          children: [
            if (!_writing) _link(l10n.get('companionWrite'), _soft, () => setState(() => _writing = true)),
            _link(l10n.get('nsLater'), _soft, () => _close(visit)),
          ],
        ),
      ] else ...[
        if (_writing) TellField(controller: _input, onDone: () => _write(visit), ink: _ink),
        Wrap(
          spacing: 10,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (_wantsTalk)
              PaperButton(
                label: l10n.get('companionTalk'),
                filled: true,
                color: const Color(0xFF9A5A3B),
                onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const CoachScreen())),
              ),
            if (!_writing) _link(l10n.get('companionMore'), _soft, () => setState(() => _writing = true)),
            _link(l10n.get('nsOk'), _soft, () => setState(() => _reply = null)),
          ],
        ),
      ],
    ]);
  }

  /// The coach's note: its face, what it says, and what's under it.
  Widget _note(BuildContext context, String line, CoachMood mood, List<Widget> below) => Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.page + 30, 18, AppSpace.page + 10, 0),
        child: StickyNote(
          color: const Color(0xFFFCE3CF),
          angle: 0,
          edge: NoteEdge.torn,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CoachPicture(CoachScene.hello, size: 92, doing: mood),
                  const SizedBox(width: 12),
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: AppMotion.medium,
                      layoutBuilder: (current, previous) =>
                          Stack(alignment: AlignmentDirectional.topStart, children: [...previous, if (current != null) current]),
                      child: Padding(
                        key: ValueKey(line),
                        padding: const EdgeInsets.only(top: 6),
                        child: InkText(line, style: context.text.titleMedium?.copyWith(color: _ink, height: 1.5)),
                      ),
                    ),
                  ),
                  if (VoiceDevice.supported)
                    IconButton(
                      tooltip: AppLocalizations.of(context).get('companionHear'),
                      visualDensity: VisualDensity.compact,
                      icon: const Doodle(Icons.volume_up_rounded, size: 20, color: _soft),
                      onPressed: () => sayAloud(context, ref, line, asked: true),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              ...below,
            ],
          ),
        ),
      );

  Widget _link(String label, Color color, VoidCallback onTap) =>
      TextButton(style: TextButton.styleFrom(foregroundColor: color), onPressed: onTap, child: Text(label));
}

/// One line to the coach: typed, or spoken where the phone can write it out.
class TellField extends ConsumerStatefulWidget {
  final TextEditingController controller;
  final VoidCallback onDone;
  final Color ink;
  const TellField({super.key, required this.controller, required this.onDone, required this.ink});

  @override
  ConsumerState<TellField> createState() => _TellFieldState();
}

class _TellFieldState extends ConsumerState<TellField> {
  late final VoiceNotifier _voice = ref.read(voiceProvider.notifier);
  bool _listening = false;

  @override
  void dispose() {
    if (_listening) scheduleMicrotask(_voice.cancelTalk);
    super.dispose();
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
    if (problem != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get(problem))));
    }
    // Left in the field, to fix a misheard word before it's kept.
    if (words != null && words.isNotEmpty) widget.controller.text = '${widget.controller.text} $words'.trim();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final (mic, hearing) = ref.watch(voiceProvider.select((s) => (s.mic, s.hearing)));
    if (_listening && mic == MicUse.talk) {
      return RecordingBar(onDone: _voice.finishTalk, onCancel: _voice.cancelTalk, doneLabel: l10n.get('ok'), color: widget.ink);
    }
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: widget.controller,
            minLines: 1,
            maxLines: 4,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => widget.onDone(),
            style: context.text.titleMedium?.copyWith(color: widget.ink),
            decoration: InputDecoration(
              hintText: l10n.get(_listening && hearing ? 'companionHearing' : 'companionHint'),
              hintStyle: context.text.bodyMedium?.copyWith(color: widget.ink.withValues(alpha: 0.55)),
            ),
          ),
        ),
        if (speechSupported)
          IconButton(
            tooltip: l10n.get('talk'),
            onPressed: _listening ? null : _listen,
            icon: Doodle(Icons.mic_rounded, size: 22, color: widget.ink),
          ),
        IconButton(
          tooltip: l10n.get('save'),
          onPressed: widget.onDone,
          icon: Doodle(Icons.check_rounded, size: 22, color: widget.ink),
        ),
      ],
    );
  }
}

/// The day as it was lived: what the user told the coach, and their photos.
class MomentsCard extends ConsumerStatefulWidget {
  final int index;
  const MomentsCard({super.key, this.index = 0});

  @override
  ConsumerState<MomentsCard> createState() => _MomentsCardState();
}

class _MomentsCardState extends ConsumerState<MomentsCard> {
  final _input = TextEditingController();
  bool _writing = false;

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _save() {
    if (_input.text.trim().isEmpty) return;
    ref.read(momentsProvider.notifier).add(DateTime.now(), emoji: '✍️', text: _input.text);
    PaperSounds.play(PaperSound.check);
    _input.clear();
    FocusScope.of(context).unfocus();
    setState(() => _writing = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final date = ref.watch(currentDateProvider);
    final today = DateUtils.isSameDay(date, DateTime.now());
    final moments = ref.watch(momentsProvider).on(dayKey(date));
    return SectionCard(
      index: widget.index,
      title: l10n.get('momentsTitle'),
      emoji: '📷',
      color: CategoryColors.streak,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (moments.isEmpty)
            Text(l10n.get(today ? 'momentsEmpty' : 'momentsNone'), style: context.text.bodyLarge?.copyWith(color: p.muted)),
          for (final m in moments) MomentTile(key: ValueKey(m.id), moment: m),
          if (today) ...[
            const SizedBox(height: 12),
            if (_writing)
              TellField(controller: _input, onDone: _save, ink: p.ink)
            else
              Wrap(spacing: 10, runSpacing: 8, children: [
                PaperButton(label: '✍️ ${l10n.get('momentsWrite')}', onTap: () => setState(() => _writing = true)),
                if (ref.watch(photosSupportedProvider)) PaperButton(label: '📷 ${l10n.get('momentsPhoto')}', onTap: () => addDayPhoto(context, ref)),
              ]),
          ],
        ],
      ),
    );
  }
}

/// How a moment reads: the user's words, or what they tapped.
String momentText(Moment m, String lang, AppLocalizations l10n, {bool her = false}) {
  if (m.text.isNotEmpty) return m.text;
  if (m.kind.startsWith('mood_')) {
    final score = int.tryParse(m.kind.substring(5));
    return l10n.get(adultMoods.firstWhere((o) => o.score == score, orElse: () => adultMoods[1]).labelKey);
  }
  for (final a in [...activities, ...taskAnswers]) {
    if (a.id == m.kind) return a.id.startsWith('task_') ? '${l10n.get('mainTask')}: ${a.name.of(lang, her: her)}' : a.name.of(lang, her: her);
  }
  return '';
}

class MomentTile extends ConsumerWidget {
  final Moment moment;
  const MomentTile({super.key, required this.moment});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final text = momentText(moment, lang, l10n, her: ref.watch(speaksToHerProvider));
    return GestureDetector(
      onLongPress: () => _remove(context, ref),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 62,
              child: Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  MaterialLocalizations.of(context).formatTimeOfDay(TimeOfDay.fromDateTime(moment.at)),
                  style: context.text.labelMedium?.copyWith(color: p.muted),
                ),
              ),
            ),
            if (moment.emoji.isNotEmpty) ...[EmojiGlyph(moment.emoji, size: 24, color: p.ink), const SizedBox(width: 10)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (text.isNotEmpty) InkText(text, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.4)),
                  if (moment.photo.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6, bottom: 4), child: KeptPhoto(name: moment.photo)),
                ],
              ),
            ),
            IconButton(
              tooltip: l10n.get('delete'),
              visualDensity: VisualDensity.compact,
              icon: Doodle(Icons.close_rounded, size: 16, color: p.muted),
              onPressed: () => _remove(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  void _remove(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        content: Text(l10n.get('momentsRemove')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.get('cancel'))),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              ref.read(momentsProvider.notifier).remove(moment);
              if (moment.photo.isNotEmpty) ref.read(photoStoreProvider).delete(photoOwner(ref), moment.photo);
            },
            child: Text(l10n.get('delete')),
          ),
        ],
      ),
    );
  }
}
