import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../logic/voice_audio.dart';
import '../../providers/voice_provider.dart';
import '../../services/voice/speech_model.dart';
import '../../services/voice/voice_device.dart';
import '../../theme/app_palette.dart';
import '../journal/ink_text.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../ui/paper_button.dart';

/// Says why the microphone or the reading voice didn't start, with the way out.
void showMicProblem(BuildContext context, WidgetRef ref, VoiceStart how) {
  if (how == VoiceStart.ok) return;
  final l10n = AppLocalizations.of(context);
  final device = ref.read(voiceDeviceProvider);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    content: Text(l10n.get(switch (how) {
      VoiceStart.denied => 'voiceDenied',
      VoiceStart.noVoice => 'talkNoVoice',
      _ => 'voiceFailed',
    })),
    persist: false,
    action: switch (how) {
      VoiceStart.denied => SnackBarAction(label: l10n.get('voiceSettings'), onPressed: device.openSettings),
      VoiceStart.noVoice => SnackBarAction(label: l10n.get('talkGetVoice'), onPressed: device.getVoices),
      _ => null,
    },
  ));
}

/// What shows while the microphone is on: how loud, how long, done or cancel.
class RecordingBar extends ConsumerWidget {
  final VoidCallback onDone, onCancel;
  final String doneLabel;
  final String? title;
  final Color? color;
  const RecordingBar({super.key, required this.onDone, required this.onCancel, required this.doneLabel, this.title, this.color});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final c = color ?? p.pen;
    final (level, elapsed) = ref.watch(voiceProvider.select((s) => (s.level, s.elapsed)));
    return SketchBorder(
      color: c,
      seed: 91,
      fill: c.withValues(alpha: 0.08),
      padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
      child: Row(children: [
        AnimatedScale(
          scale: 1 + level * 0.5,
          duration: const Duration(milliseconds: 100),
          child: Doodle(Icons.mic_rounded, size: 24, color: p.margin),
        ),
        const SizedBox(width: 14),
        Expanded(
          child: Text(title == null ? clock(elapsed) : '${title!} ${clock(elapsed)}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.titleMedium?.copyWith(color: p.ink)),
        ),
        IconButton(tooltip: l10n.get('cancel'), onPressed: onCancel, icon: Doodle(Icons.close_rounded, size: 20, color: p.muted)),
        PaperButton(label: doneLabel, color: c, filled: true, onTap: onDone),
      ]),
    );
  }
}

/// Offers the speech model: a small one-time download.
Future<void> showSpeechModel(BuildContext context) => showModalBottomSheet(
      context: context,
      useSafeArea: true,
      backgroundColor: context.palette.paper,
      builder: (_) => const SpeechModelSheet(),
    );

class SpeechModelSheet extends ConsumerWidget {
  const SpeechModelSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final s = ref.watch(speechProvider);
    final n = ref.read(speechProvider.notifier);
    const mb = {'mb': speechModelMb};
    final body = context.text.bodyLarge?.copyWith(color: p.ink, height: 1.45);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.get('speechTitle'), style: context.text.headlineSmall?.copyWith(color: p.ink)),
        const SizedBox(height: 8),
        Text(l10n.fmt('speechPitch', mb), style: body),
        const SizedBox(height: 14),
        ...switch (s.stage) {
          SpeechStage.downloading => [
              Text(l10n.fmt('speechDownloading', {'p': ((s.fraction ?? 0) * 100).floor()}), style: body),
              const SizedBox(height: 6),
              LinearProgressIndicator(value: s.fraction, minHeight: 8, color: p.pen, backgroundColor: p.border),
              const SizedBox(height: 10),
              PaperButton(label: l10n.get('cancel'), onTap: n.cancelDownload),
            ],
          SpeechStage.ready => [
              InkText(l10n.get('speechReady'), style: body),
              const SizedBox(height: 10),
              Wrap(spacing: 10, children: [
                PaperButton(label: l10n.get('ok'), filled: true, onTap: () => Navigator.pop(context)),
                PaperButton(label: l10n.get('voiceDeleteYes'), color: p.margin, onTap: n.remove),
              ]),
            ],
          _ => [
              if (s.stage == SpeechStage.error)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Text(l10n.get('speechError'), style: body?.copyWith(color: p.margin)),
                ),
              PaperButton(label: l10n.fmt('speechGet', mb), filled: true, onTap: n.download),
            ],
        },
        const SizedBox(height: 14),
        Text(l10n.get('speechCredit'), style: context.text.labelSmall?.copyWith(color: p.muted)),
      ]),
    );
  }
}
