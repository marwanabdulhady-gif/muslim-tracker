import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/synced_doc.dart' show dayKey;
import '../../l10n/app_localizations.dart';
import '../../logic/voice_audio.dart';
import '../../providers/app_providers.dart';
import '../../providers/voice_provider.dart';
import '../../services/local_coach.dart';
import '../../services/voice/speech_model.dart';
import '../../services/voice/voice_files.dart';
import '../../theme/app_palette.dart';
import '../ai/ai_widgets.dart' show CoachScreen;
import '../ai/local_model_widgets.dart' show showLocalModels;
import '../journal/ink_text.dart';
import '../journal/doodle_icons.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/motion.dart';
import '../ui/paper_button.dart';
import 'speech_widgets.dart';

/// The day's recordings: record, listen, turn into text, log, delete.
class VoiceNotesCard extends ConsumerStatefulWidget {
  final int index;
  const VoiceNotesCard({super.key, this.index = 0});

  @override
  ConsumerState<VoiceNotesCard> createState() => _VoiceNotesCardState();
}

class _VoiceNotesCardState extends ConsumerState<VoiceNotesCard> {
  late final VoiceNotifier _voice = ref.read(voiceProvider.notifier);

  @override
  void initState() {
    super.initState();
    _voice; // needed in dispose, when ref no longer works
    if (localModelsSupported) {
      final coach = ref.read(localCoachProvider.notifier);
      WidgetsBinding.instance.addPostFrameCallback((_) => coach.check());
    }
  }

  @override
  void dispose() {
    Future.microtask(_voice.leave); // saves a recording that is still going
    super.dispose();
  }

  void _say(String key) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).get(key))));

  Future<void> _record() async {
    final how = await _voice.startNote(ref.read(currentDateProvider));
    if (mounted) showMicProblem(context, ref, how);
  }

  Future<void> _finish() async {
    final saved = await _voice.finishNote();
    if (mounted && !saved) _say('voiceTooShort');
  }

  Future<void> _delete(VoiceNote n, String day) async {
    final l10n = AppLocalizations.of(context);
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        content: Text(l10n.get('voiceDeleteAsk')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('cancel'))),
          TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('voiceDeleteYes'))),
        ],
      ),
    );
    if (yes == true) await _voice.delete(n, day);
  }

  Future<void> _write(VoiceNote n, String day) async {
    if (!await ref.read(speechProvider.notifier).ready) {
      if (mounted) await showSpeechModel(context);
      return;
    }
    final problem = await _voice.write(n, day);
    if (problem != null && mounted) _say(problem);
  }

  /// The model mishears some words, so they can be put right.
  Future<void> _fix(VoiceNote n, String day) async {
    final text = await showDialog<String>(context: context, builder: (_) => _FixText(n.text!));
    if (text != null) await _voice.fixText(n, text, day);
  }

  /// The coach's model turns the words into prayers, spending and the rest,
  /// and asks before anything is saved.
  void _log(String text) {
    final stage = ref.read(localCoachProvider).stage;
    if (stage == LocalStage.idle || stage == LocalStage.ready || stage == LocalStage.loading) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => CoachScreen(log: text)));
    } else {
      showLocalModels(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final date = ref.watch(currentDateProvider);
    final day = dayKey(date);
    final notes = ref.watch(voiceNotesProvider(day)).valueOrNull ?? const [];
    final mic = ref.watch(voiceProvider.select((s) => s.mic));
    final muted = context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4);
    return SectionCard(
      index: widget.index,
      title: l10n.get('voiceTitle'),
      emoji: '🎙️',
      color: p.pen,
      paper: PaperKind.ruled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (notes.isEmpty && mic != MicUse.note) Text(l10n.get('voiceEmpty'), style: muted),
          for (final n in notes)
            _NoteRow(
              key: ValueKey(n.path),
              note: n,
              onPlay: () async {
                if (!await _voice.play(n) && mounted) _say('voicePlayFailed');
              },
              onPause: _voice.stopPlaying,
              onDelete: () => _delete(n, day),
              onWrite: speechSupported ? () => _write(n, day) : null,
              onFix: () => _fix(n, day),
              onLog: localModelsSupported && DateUtils.isSameDay(date, DateTime.now()) ? () => _log(n.text!) : null,
            ),
          const SizedBox(height: 12),
          if (mic == MicUse.note)
            RecordingBar(onDone: _finish, onCancel: _voice.discardNote, doneLabel: l10n.get('voiceSave'))
          else
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: PaperButton(label: '● ${l10n.get('voiceRecord')}', color: p.pen, filled: true, onTap: _record),
            ),
          const SizedBox(height: 10),
          Text(l10n.get('voicePrivacy'), style: context.text.labelSmall?.copyWith(color: p.muted)),
        ],
      ),
    );
  }
}

class _NoteRow extends ConsumerWidget {
  final VoiceNote note;
  final VoidCallback onPlay, onPause, onDelete;
  final VoidCallback? onWrite, onFix, onLog;
  const _NoteRow(
      {super.key, required this.note, required this.onPlay, required this.onPause, required this.onDelete, this.onWrite, this.onFix, this.onLog});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final playing = ref.watch(voiceProvider.select((s) => s.playing == note.path));
    final position = ref.watch(voiceProvider.select((s) => s.playing == note.path ? s.position : null)) ??
        ref.read(voiceProvider.notifier).pausedAt(note);
    final writing = ref.watch(voiceProvider.select((s) => s.writing.contains(note.path)));
    final text = note.text;
    final small = context.text.labelMedium?.copyWith(color: p.muted);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SketchBorder(
        color: playing ? p.pen : p.border,
        seed: note.at.millisecond,
        fill: p.card,
        padding: const EdgeInsets.fromLTRB(8, 8, 4, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Semantics(
              button: true,
              label: l10n.get(playing ? 'voicePause' : 'voicePlay'),
              child: TapScale(
                onTap: playing ? onPause : onPlay,
                child: Container(
                  width: 44,
                  height: 44,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: p.pen.withValues(alpha: 0.12)),
                  child: Doodle(playing ? Icons.pause_rounded : Icons.play_arrow_rounded, size: 22, color: p.pen),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                  Text(TimeOfDay.fromDateTime(note.at).format(context), style: small),
                  Text(position == Duration.zero ? clock(note.length) : '${clock(position)} / ${clock(note.length)}', style: small),
                ]),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: position.inMilliseconds / note.length.inMilliseconds.clamp(1, 1 << 31),
                    minHeight: 5,
                    color: p.pen,
                    backgroundColor: p.border.withValues(alpha: 0.5),
                  ),
                ),
              ]),
            ),
            IconButton(
              tooltip: l10n.get('voiceDelete'),
              icon: Doodle(Icons.delete_outline_rounded, size: 20, color: p.muted),
              onPressed: onDelete,
            ),
          ]),
          if (writing)
            Padding(padding: const EdgeInsets.fromLTRB(6, 8, 6, 0), child: Text(l10n.get('voiceWriting'), style: small))
          else if (text == null && onWrite != null)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(onPressed: onWrite, child: InkText('✏ ${l10n.get('voiceWrite')}')),
            )
          else if (text != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
              child: text.isEmpty
                  ? Text(l10n.get('voiceNoWords'), style: small)
                  : SelectableText(text,
                      textDirection: TextDirection.rtl, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.6)),
            ),
            if (text.isNotEmpty)
              Wrap(children: [
                TextButton(onPressed: onFix, child: InkText('✏ ${l10n.get('voiceFix')}')),
                if (onLog != null) TextButton(onPressed: onLog, child: InkText('✓ ${l10n.get('voiceLog')}')),
              ]),
          ],
        ]),
      ),
    );
  }
}

class _FixText extends StatefulWidget {
  final String text;
  const _FixText(this.text);

  @override
  State<_FixText> createState() => _FixTextState();
}

class _FixTextState extends State<_FixText> {
  late final _text = TextEditingController(text: widget.text);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      title: Text(l10n.get('voiceFix')),
      content: TextField(controller: _text, autofocus: true, minLines: 3, maxLines: 8, textDirection: TextDirection.rtl),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(l10n.get('cancel'))),
        TextButton(onPressed: () => Navigator.pop(context, _text.text.trim()), child: Text(l10n.get('save'))),
      ],
    );
  }
}
