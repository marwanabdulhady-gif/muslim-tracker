import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/docs/journal.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/day_score.dart';
import '../../logic/vault_export.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../providers/my_habits_provider.dart';
import '../../theme/app_palette.dart';
import '../dashboard/worship_extras.dart' show hiddenGoodKeys;
import '../ui/cards.dart';
import '../ui/paper_button.dart';

/// The notebook as Markdown notes for Obsidian or any notes app: the days and
/// habits always, and what is written for oneself only when turned on here.
class VaultExportCard extends ConsumerStatefulWidget {
  final int index;
  const VaultExportCard({super.key, this.index = 0});

  @override
  ConsumerState<VaultExportCard> createState() => _VaultExportCardState();
}

class _VaultExportCardState extends ConsumerState<VaultExportCard> {
  bool _busy = false;
  Box get _s => Hive.box('settings');
  bool _on(String k) => _s.get(k, defaultValue: false) as bool;

  Future<void> _export(BuildContext button) async {
    final l10n = AppLocalizations.of(context), her = ref.read(speaksToHerProvider);
    final lang = ref.read(localeProvider).languageCode, role = ref.read(userRoleProvider);
    final box = button.findRenderObject() as RenderBox?;
    setState(() => _busy = true);
    try {
      final files = buildVault(
        days: HistoryRepo.forRole(role),
        role: role,
        habits: [for (final h in ref.read(myHabitsProvider)) (id: h.id, name: h.name.of(lang, her: her))],
        journal: ref.read(journalProvider),
        choice: VaultChoice(journal: _on('vaultJournal'), reflection: _on('vaultReflection'), hidden: _on('vaultHidden')),
        ar: lang == 'ar',
        hiddenNames: {for (final k in hiddenGoodKeys) k: l10n.get(k, her: her)},
      );
      final zip = Archive();
      files.forEach((path, text) {
        final bytes = utf8.encode(text);
        zip.addFile(ArchiveFile(path, bytes.length, bytes));
      });
      final out = ZipEncoder().encode(zip);
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(Uint8List.fromList(out), mimeType: 'application/zip')],
        fileNameOverrides: const ['kurasati-vault.zip'],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ));
    } catch (e) {
      debugPrint('vault export: $e');
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get('sendFailed', her: her))));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context), her = ref.watch(speaksToHerProvider);
    final p = context.palette;
    Widget toggle(String key, String label) => Row(children: [
          Expanded(child: Text(l10n.get(label, her: her), style: context.text.titleSmall?.copyWith(color: p.ink))),
          Switch(value: _on(key), onChanged: (v) => setState(() => _s.put(key, v))),
        ]);
    return SectionCard(
      index: widget.index,
      title: l10n.get('vaultTitle'),
      emoji: '📔',
      color: p.margin,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(l10n.get('vaultLine', her: her), style: context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
        const SizedBox(height: 8),
        Text(l10n.get('vaultAlso', her: her), style: context.text.titleSmall?.copyWith(color: p.ink)),
        toggle('vaultReflection', 'vaultReflection'),
        toggle('vaultHidden', 'vaultHidden'),
        toggle('vaultJournal', 'vaultJournal'),
        Text(l10n.get('vaultOwn', her: her), style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4)),
        const SizedBox(height: 4),
        Text(l10n.get('vaultWarn', her: her), style: context.text.labelMedium?.copyWith(color: p.muted, height: 1.4)),
        const SizedBox(height: 10),
        Builder(
          builder: (button) => Align(
            alignment: AlignmentDirectional.centerStart,
            child: PaperButton(label: l10n.get(_busy ? 'vaultBusy' : 'vaultGo', her: her), onTap: _busy ? () {} : () => _export(button)),
          ),
        ),
      ]),
    );
  }
}
