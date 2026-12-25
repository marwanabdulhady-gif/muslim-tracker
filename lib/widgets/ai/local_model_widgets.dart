import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../../services/local_coach.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../journal/decor.dart';
import '../journal/doodle_icons.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import 'ai_widgets.dart' show coachColor;

Widget _pencilButton(BuildContext context, String label, VoidCallback onTap) => TapScale(
      onTap: onTap,
      child: SketchBorder(
        color: coachColor,
        seed: 41,
        fill: coachColor.withValues(alpha: 0.1),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Text(label, style: context.text.labelLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800)),
      ),
    );

/// What the offline coach is doing now: progress, waking up, or an error.
/// Empty when there is nothing to say.
class LocalModelStatus extends ConsumerWidget {
  const LocalModelStatus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final state = ref.watch(localCoachProvider);
    final n = ref.read(localCoachProvider.notifier);
    final fraction = state.fraction;
    return switch (state.stage) {
      LocalStage.downloading => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
              '${n.model.name} · ${fraction == null ? l10n.get('lcDownloading') : l10n.fmt('lcDownloadingPct', {'p': (fraction * 100).floor()})}',
              style: context.text.bodyMedium?.copyWith(color: p.ink)),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
                value: fraction, minHeight: 8, color: coachColor, backgroundColor: coachColor.withValues(alpha: 0.15)),
          ),
          const SizedBox(height: 8),
          Align(alignment: AlignmentDirectional.centerStart, child: _pencilButton(context, l10n.get('cancel'), n.cancelDownload)),
        ]),
      LocalStage.loading => Row(children: [
          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: coachColor)),
          const SizedBox(width: 10),
          Expanded(child: Text(l10n.get('lcLoading'), style: context.text.bodyMedium?.copyWith(color: p.ink))),
        ]),
      LocalStage.error => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get('lcError'), style: context.text.bodyMedium?.copyWith(color: p.margin)),
          const SizedBox(height: 8),
          Align(alignment: AlignmentDirectional.centerStart, child: _pencilButton(context, l10n.get('lcRetry'), n.download)),
        ]),
      _ => const SizedBox.shrink(),
    };
  }
}

/// The note on top of the coach's page until its model is on the phone.
class LocalModelCard extends ConsumerWidget {
  const LocalModelCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final absent = ref.watch(localCoachProvider.select((s) => s.stage == LocalStage.absent));
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 4),
      // Same cream paper as the coach's daily note, so the same dark ink. This
      // line was `p.ink` and disappeared entirely at night.
      child: StickyNote(
        color: const Color(0xFFF4EBDD),
        angle: -0.008,
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: absent
            ? Row(children: [
                Expanded(
                  child: Text(l10n.get('lcTitle'),
                      style: context.text.titleMedium?.copyWith(color: NoteInk.onPaper, fontWeight: FontWeight.w800)),
                ),
                const SizedBox(width: 8),
                _pencilButton(context, l10n.get('lcDownloadAny'), () => showLocalModels(context)),
              ])
            : const LocalModelStatus(),
      ),
    );
  }
}

/// Where to find the models in Settings. Hidden on phones that can't run them.
class LocalModelsSettingsCard extends ConsumerStatefulWidget {
  const LocalModelsSettingsCard({super.key});

  @override
  ConsumerState<LocalModelsSettingsCard> createState() => _LocalModelsSettingsCardState();
}

class _LocalModelsSettingsCardState extends ConsumerState<LocalModelsSettingsCard> {
  @override
  void initState() {
    super.initState();
    if (localModelsSupported) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) ref.read(localCoachProvider.notifier).check();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!localModelsSupported) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final stage = ref.watch(localCoachProvider.select((s) => s.stage));
    final onPhone = stage == LocalStage.idle || stage == LocalStage.ready || stage == LocalStage.loading;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(AppSpace.gutterTight, 0, AppSpace.page, 26),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: coachColor.withValues(alpha: 0.07),
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: coachColor.withValues(alpha: 0.4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(l10n.get('lcTitle'),
              style: context.text.titleLarge?.copyWith(color: coachColor, fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(l10n.get('lcPitch'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.45)),
          const SizedBox(height: 10),
          const LocalModelStatus(),
          if (stage != LocalStage.downloading)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: _pencilButton(context, l10n.get(onPhone ? 'lcManage' : 'lcChoose'), () => showLocalModels(context)),
              ),
            ),
        ]),
      ),
    );
  }
}

/// The offline coach's models: download one, pick another, delete a file, or
/// add any GGUF model from a Hugging Face link.
Future<void> showLocalModels(BuildContext context) => showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: context.palette.paper,
      builder: (_) => const LocalModelsSheet(),
    );

class LocalModelsSheet extends ConsumerStatefulWidget {
  const LocalModelsSheet({super.key});

  @override
  ConsumerState<LocalModelsSheet> createState() => _LocalModelsSheetState();
}

class _LocalModelsSheetState extends ConsumerState<LocalModelsSheet> {
  final _link = TextEditingController();
  String? _error;
  Map<String, int?> _bytes = {}; // model id → size on the phone, null = not there

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _link.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    final n = ref.read(localCoachProvider.notifier);
    final found = {for (final m in allLocalModels()) m.id: await n.downloadedBytes(m)};
    if (mounted) setState(() => _bytes = found);
  }

  Future<void> _then(Future<void> work) async {
    await work;
    if (mounted) await _refresh();
  }

  Future<void> _download(LocalModelInfo m) async {
    final n = ref.read(localCoachProvider.notifier);
    await n.choose(m.id);
    if (mounted) await n.download();
  }

  Future<void> _add() async {
    final m = await ref.read(localCoachProvider.notifier).addCustom(_link.text);
    if (!mounted) return;
    if (m == null) {
      setState(() => _error = AppLocalizations.of(context).get('lcBadLink'));
      return;
    }
    _link.clear();
    setState(() => _error = null);
    await _refresh();
  }

  Future<bool> _confirm(String text, String yes) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(text),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(AppLocalizations.of(c).get('cancel'))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(yes)),
          ],
        ),
      ) ==
      true;

  Widget _row(LocalModelInfo m) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final n = ref.read(localCoachProvider.notifier);
    final stage = ref.watch(localCoachProvider.select((s) => s.stage));
    final current = m.id == n.model.id;
    final checked = _bytes.containsKey(m.id);
    final bytes = _bytes[m.id];
    final busy = current && (stage == LocalStage.downloading || stage == LocalStage.error);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SketchBorder(
        color: current && bytes != null ? coachColor : p.border,
        seed: m.id.hashCode & 0xff,
        fill: p.card,
        padding: const EdgeInsetsDirectional.fromSTEB(12, 8, 8, 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: InkWell(
                onTap: bytes == null || current ? null : () => _then(n.choose(m.id)),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (bytes != null)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 8, top: 2),
                      child: Doodle(current ? Icons.radio_button_checked : Icons.radio_button_unchecked, size: 22, color: coachColor),
                    ),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(m.name, style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
                      Text(l10n.get(m.custom ? 'lcCustom' : m.noteKey), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35)),
                      if (bytes != null)
                        Text(l10n.fmt('lcOnPhone', {'gb': (bytes / 1e9).toStringAsFixed(1)}),
                            style: context.text.labelMedium?.copyWith(color: CategoryColors.prayer)),
                    ]),
                  ),
                ]),
              ),
            ),
            if (bytes != null)
              IconButton(
                tooltip: l10n.get('lcRemove'),
                icon: Doodle(Icons.delete_outline, color: p.margin),
                onPressed: () async {
                  if (await _confirm(l10n.fmt('lcRemoveOne', {'m': m.name}), l10n.get('lcRemove'))) await _then(n.remove(m));
                },
              ),
            if (m.custom)
              IconButton(
                tooltip: l10n.get('lcForget'),
                icon: Doodle(Icons.close, color: p.muted),
                onPressed: () async {
                  if (await _confirm(l10n.fmt('lcForgetAsk', {'m': m.name}), l10n.get('lcForget'))) await _then(n.forget(m));
                },
              ),
          ]),
          if (busy) ...[const SizedBox(height: 8), const LocalModelStatus()],
          if (checked && bytes == null && !busy) ...[
            const SizedBox(height: 8),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: _pencilButton(context, m.gb > 0 ? l10n.fmt('lcDownload', {'gb': m.gb}) : l10n.get('lcDownloadAny'), () => _download(m)),
            ),
          ],
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    ref.listen(localCoachProvider.select((s) => s.stage), (before, _) {
      if (before == LocalStage.downloading) _refresh();
    });
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 16, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
          Text(l10n.get('lcChoose'), style: context.text.titleLarge?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          Text(l10n.get('lcKeepOpen'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.4)),
          const SizedBox(height: 12),
          for (final m in allLocalModels()) _row(m),
          const SizedBox(height: 4),
          Text(l10n.get('lcAddTitle'), style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w800)),
          const SizedBox(height: 2),
          Text(l10n.get('lcAddHint'), style: context.text.bodySmall?.copyWith(color: p.muted, height: 1.35)),
          const SizedBox(height: 6),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _link,
                keyboardType: TextInputType.url,
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  hintText: 'https://huggingface.co/…/model.Q4_K_M.gguf',
                  errorText: _error,
                  isDense: true,
                  filled: true,
                  fillColor: p.card,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                ),
              ),
            ),
            const SizedBox(width: 8),
            _pencilButton(context, l10n.get('lcAdd'), _add),
          ]),
          const SizedBox(height: 6),
          Text(l10n.get('lcAddWarn'), style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.35)),
          const SizedBox(height: 6),
          Text('🔒 ${l10n.get('lcPrivacy')}', style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.35)),
        ]),
      ),
    );
  }
}
