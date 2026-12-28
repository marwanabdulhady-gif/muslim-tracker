import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../ui/crayon.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/voice_audio.dart';
import '../../providers/voice_provider.dart';
import '../../services/voice/coach_voice_model.dart';
import '../../services/voice/speech_model.dart';
import '../../services/voice/voice_device.dart';
import '../../theme/app_palette.dart';
import '../journal/ink_text.dart';
import '../journal/doodle_icons.dart';
import '../ui/cards.dart';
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
    return CustomPaint(
      painter: SwashPainter(c.withValues(alpha: 0.13), seed: 91),
      child: Padding(padding: const EdgeInsets.fromLTRB(14, 8, 8, 8), child: Row(children: [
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
      ])),
    );
  }
}

/// Offers the speech models: one-time downloads.
Future<void> showSpeechModel(BuildContext context) => showModalBottomSheet(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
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
    final body = context.text.bodyLarge?.copyWith(color: p.ink, height: 1.45);
    final small = context.text.bodyMedium?.copyWith(color: p.muted, height: 1.4);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.paddingOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(l10n.get('speechTitle'), style: context.text.headlineSmall?.copyWith(color: p.ink)),
        const SizedBox(height: 8),
        Text(l10n.get('speechPitch'), style: body),
        if (s.stage == SpeechStage.error)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(l10n.get('speechError'), style: body?.copyWith(color: p.margin)),
          ),
        if (s.stage == SpeechStage.downloading) ...[
          const SizedBox(height: 14),
          Text(l10n.fmt('speechDownloading', {'p': ((s.fraction ?? 0) * 100).floor()}), style: body),
          const SizedBox(height: 6),
          CrayonBar(value: s.fraction, color: p.pen),
          const SizedBox(height: 10),
          PaperButton(label: l10n.get('cancel'), onTap: n.cancelDownload),
        ] else
          for (final m in SpeechModel.values)
            if (m == SpeechModel.light || n.canBeAccurate) ...[
              const SizedBox(height: 16),
              Text(l10n.fmt(m == SpeechModel.accurate ? 'speechAccurate' : 'speechLight', {'size': _size(l10n, m.mb)}),
                  style: context.text.titleMedium?.copyWith(color: p.ink)),
              Text(l10n.get(m == SpeechModel.accurate ? 'speechAccurateSub' : 'speechLightSub'), style: small),
              const SizedBox(height: 8),
              if (s.has.contains(m))
                Wrap(spacing: 10, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  InkText(l10n.get('speechReady'), style: body),
                  PaperButton(label: l10n.get('voiceDeleteYes'), color: p.margin, onTap: () => n.remove(m)),
                ])
              else
                PaperButton(
                  label: l10n.get('speechGet'),
                  filled: m == SpeechModel.accurate || !n.canBeAccurate,
                  onTap: () => n.download(m),
                ),
            ],
        if (s.has.isNotEmpty) ...[
          const SizedBox(height: 16),
          PaperButton(label: l10n.get('ok'), filled: true, onTap: () => Navigator.pop(context)),
        ],
        const SizedBox(height: 14),
        Text(l10n.get('speechCredit'), style: context.text.labelSmall?.copyWith(color: p.muted)),
      ]),
    );
  }
}

String _size(AppLocalizations l10n, int mb) {
  final ar = l10n.locale.languageCode == 'ar';
  return mb >= 1000 ? '${(mb / 1000).toStringAsFixed(1)} ${ar ? 'جيجا' : 'GB'}' : '$mb ${ar ? 'ميجا' : 'MB'}';
}

/// Before writing out speech: false if there is no model for it yet, or the
/// first time a better one could be had. The sheet that offers it is shown.
Future<bool> speechReady(BuildContext context, WidgetRef ref) async {
  final n = ref.read(speechProvider.notifier);
  if (await n.ready && !n.offerAccurate()) return true;
  if (context.mounted) await showSpeechModel(context);
  return false;
}

/// The coach's voice, a woman's or a man's. Tapping one lets it be heard.
class CoachVoiceCard extends ConsumerWidget {
  final int index;
  const CoachVoiceCard({super.key, required this.index});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final woman = ref.watch(coachWomanProvider);
    final voice = ref.read(voiceProvider.notifier);
    return SectionCard(
      index: index,
      title: l10n.get('coachVoice'),
      subtitle: l10n.get('coachVoiceSub'),
      emoji: '👤',
      color: p.pen,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final w in const [false, true])
          CheckRow(
            label: l10n.get(w ? 'woman' : 'man'),
            color: p.pen,
            checked: woman == w,
            onTap: () {
              ref.read(coachWomanProvider.notifier).set(w);
              // until the voice is downloaded, the phone's own voice says it
              voice.speak(l10n.get('coachVoiceTry'), 'ar');
            },
          ),
        const SizedBox(height: 6),
        const CoachVoiceFileRow(),
        const SizedBox(height: 10),
        PaperButton(label: l10n.get('speechTitle'), onTap: () => showSpeechModel(context)),
        const SizedBox(height: 10),
        Text(l10n.get('coachVoiceCredit'), style: context.text.labelSmall?.copyWith(color: p.muted)),
      ]),
    );
  }
}

/// The coach's own voice, downloaded once when wanted: its size, Wi-Fi first,
/// how far along, stop, and delete. Until then the phone's own voice speaks.
class CoachVoiceFileRow extends ConsumerWidget {
  const CoachVoiceFileRow({super.key});

  Future<void> _get(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final n = ref.read(coachVoiceProvider.notifier);
    if (!await n.unmetered()) {
      if (!context.mounted) return;
      final go = await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(l10n.fmt('voiceFileData', {'size': _size(l10n, CoachVoiceFile.mb)})),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('voiceFileLater'))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('voiceFileAnyway'))),
          ],
        ),
      );
      if (go != true) return;
    }
    await n.download();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final s = ref.watch(coachVoiceProvider);
    final n = ref.read(coachVoiceProvider.notifier);
    final small = context.text.bodySmall?.copyWith(color: p.muted, height: 1.45);
    final body = context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45);
    switch (s.stage) {
      case VoiceFileStage.checking:
        return const SizedBox.shrink();
      case VoiceFileStage.cannot:
        return Text(l10n.get('voiceFileCannot'), style: small);
      case VoiceFileStage.ready:
        return Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          InkText(l10n.get('speechReady'), style: body),
          PaperButton(label: l10n.get('voiceDeleteYes'), color: p.margin, onTap: n.remove),
          Text(l10n.get('coachVoiceWait'), style: small),
        ]);
      case VoiceFileStage.downloading:
        final mb = s.bytes == null ? null : (s.bytes! / 1e6).round();
        return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.fmt('speechDownloading', {'p': ((s.fraction ?? 0) * 100).floor()}) + (mb == null ? '' : ' · ${_size(l10n, mb)}'), style: body),
          const SizedBox(height: 6),
          CrayonBar(value: s.fraction, color: p.pen),
          const SizedBox(height: 6),
          Row(children: [
            Expanded(child: Text(l10n.get('voiceFileGoesOn'), style: small)),
            PaperButton(label: l10n.get('cancel'), onTap: n.cancelDownload),
          ]),
        ]);
      case VoiceFileStage.absent:
      case VoiceFileStage.error:
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(l10n.fmt('voiceFilePitch', {'size': _size(l10n, CoachVoiceFile.mb)}), style: body),
          if (s.stage == VoiceFileStage.error) Text(l10n.get('voiceFileError'), style: body?.copyWith(color: p.margin)),
          const SizedBox(height: 8),
          PaperButton(label: l10n.get('speechGet'), filled: true, onTap: () => _get(context, ref)),
        ]);
    }
  }
}
