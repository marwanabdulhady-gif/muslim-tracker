import 'package:flutter/material.dart';

import '../../data/halaqa.dart';
import '../../l10n/app_localizations.dart';
import '../../theme/app_palette.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/paper_button.dart';
import 'flags.dart';

/// The countries whose flags the halaqa draws by hand, with their names.
const halaqaFlags = <String, (String, String)>{
  'EG': ('مصر', 'Egypt'),
  'SA': ('السعودية', 'Saudi Arabia'),
  'PS': ('فلسطين', 'Palestine'),
  'JO': ('الأردن', 'Jordan'),
  'SD': ('السودان', 'Sudan'),
  'IQ': ('العراق', 'Iraq'),
  'KW': ('الكويت', 'Kuwait'),
  'AE': ('الإمارات', 'UAE'),
  'QA': ('قطر', 'Qatar'),
  'YE': ('اليمن', 'Yemen'),
  'LY': ('ليبيا', 'Libya'),
  'TN': ('تونس', 'Tunisia'),
  'DZ': ('الجزائر', 'Algeria'),
  'MA': ('المغرب', 'Morocco'),
  'TR': ('تركيا', 'Türkiye'),
  'PK': ('باكستان', 'Pakistan'),
  'BD': ('بنجلاديش', 'Bangladesh'),
  'ID': ('إندونيسيا', 'Indonesia'),
  'MY': ('ماليزيا', 'Malaysia'),
  'NG': ('نيجيريا', 'Nigeria'),
  'GB': ('بريطانيا', 'UK'),
  'FR': ('فرنسا', 'France'),
  'DE': ('ألمانيا', 'Germany'),
  'US': ('أمريكا', 'USA'),
};

String flagName(AppLocalizations l10n, String code) {
  final n = halaqaFlags[code];
  return n == null ? code : (l10n.locale.languageCode == 'ar' ? n.$1 : n.$2);
}

/// Picks the flag shown beside you in the world halaqa, or none. Returns
/// whether anything changed.
Future<bool> showFlagPicker(BuildContext context) async {
  final l10n = AppLocalizations.of(context);
  final before = halaqaCountry;
  final picked = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.palette.paper,
    builder: (c) {
      final p = c.palette;
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l10n.get('flagTitle'), style: c.text.headlineSmall?.copyWith(color: p.ink)),
            const SizedBox(height: 4),
            Text(l10n.get('flagWhy'), style: c.text.bodyMedium?.copyWith(color: p.muted, height: 1.5)),
            const SizedBox(height: 14),
            Wrap(spacing: 8, runSpacing: 10, children: [
              for (final code in halaqaFlags.keys)
                _FlagChip(code: code, label: flagName(l10n, code), on: before == code, onTap: () => Navigator.pop(c, code)),
            ]),
            const SizedBox(height: 14),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: PaperButton(label: l10n.get('flagNone'), color: p.muted, onTap: () => Navigator.pop(c, '')),
            ),
          ]),
        ),
      );
    },
  );
  if (picked == null) return false;
  halaqaCountry = picked.isEmpty ? null : picked;
  return halaqaCountry != before;
}

class _FlagChip extends StatelessWidget {
  final String code, label;
  final bool on;
  final VoidCallback onTap;
  const _FlagChip({required this.code, required this.label, required this.on, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: on,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SketchBorder(
          color: on ? p.pen : p.border,
          seed: code.codeUnitAt(0) + code.codeUnitAt(1),
          fill: on ? p.pen.withValues(alpha: 0.1) : null,
          padding: const EdgeInsets.fromLTRB(10, 6, 12, 6),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            HandFlag(code, size: 20, tall: 22),
            const SizedBox(width: 6),
            Text(label, style: context.text.labelLarge?.copyWith(color: p.ink, fontWeight: on ? FontWeight.w800 : FontWeight.w500)),
          ]),
        ),
      ),
    );
  }
}

/// In settings: the flag beside you in the world halaqa.
class HalaqaFlagCard extends StatefulWidget {
  final int index;
  const HalaqaFlagCard({super.key, required this.index});
  @override
  State<HalaqaFlagCard> createState() => _HalaqaFlagCardState();
}

class _HalaqaFlagCardState extends State<HalaqaFlagCard> {
  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final mine = halaqaCountry;
    return SectionCard(
      index: widget.index,
      title: l10n.get('flagTitle'),
      subtitle: l10n.get('flagSub'),
      emoji: '🕌',
      color: p.pen,
      child: Row(children: [
        if (mine != null) ...[HandFlag(mine, size: 26, tall: 30), const SizedBox(width: 8)],
        Expanded(child: Text(mine == null ? l10n.get('flagNoneNow') : flagName(l10n, mine), style: context.text.titleMedium?.copyWith(color: p.ink))),
        PaperButton(
          label: l10n.get(mine == null ? 'flagPick' : 'flagChange'),
          onTap: () async {
            if (await showFlagPicker(context) && mounted) setState(() {});
          },
        ),
      ]),
    );
  }
}
