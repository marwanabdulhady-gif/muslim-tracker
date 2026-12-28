import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/family/family.dart';
import '../../data/quran/quran_text.dart' show arabicDigits;
import '../../l10n/app_localizations.dart';
import '../../logic/khatma.dart' show juzStartPage;
import '../../screens/mushaf_screen.dart';
import '../../theme/app_palette.dart';
import '../journal/doodle_icons.dart' show EmojiGlyph;
import '../journal/ink_text.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import 'family_widgets.dart' show circleOf, circleWord, familyColor;
import 'khatma_circle.dart';

const _read = Color(0xFF4F8F6E);

/// The khatma the circle reads together: thirty parts, one taken by each who
/// wants it, read in their own time.
class KhatmaTogether extends ConsumerStatefulWidget {
  final String kind;
  final FamilyState state;
  /// Everyone on the rug round the mushaf. Left out where the members already
  /// show just above, as on the family page.
  final bool circle;
  const KhatmaTogether({super.key, required this.kind, required this.state, this.circle = true});

  @override
  ConsumerState<KhatmaTogether> createState() => _KhatmaTogetherState();
}

class _KhatmaTogetherState extends ConsumerState<KhatmaTogether> {
  bool _fresh = false; // a new khatma asked for, before its first part is taken
  bool? _parts; // the thirty parts shown: open by default while you have none

  String _n(AppLocalizations l10n, int n) => l10n.isRtl ? arabicDigits(n) : '$n';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final s = widget.state, k = s.khatma, me = s.myId;
    final blank = _fresh && k.finished;
    final read = blank ? 0 : k.read;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Row(children: [
        Expanded(child: InkText('📖 ${l10n.get('khatmaTogether')}', style: context.text.titleMedium?.copyWith(color: p.ink))),
        Flexible(child: Text(l10n.fmt('khatmaRead', {'n': _n(l10n, read)}), textAlign: TextAlign.end, style: context.text.labelLarge?.copyWith(color: p.muted))),
      ]),
      const SizedBox(height: 6),
      ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(value: read / 30, minHeight: 5, color: _read, backgroundColor: p.border.withValues(alpha: 0.35)),
      ),
      const SizedBox(height: 10),
      if (k.finished && !blank) ...[
        SketchBorder(
          color: _read,
          seed: 31,
          fill: _read.withValues(alpha: 0.08),
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            Text('🤲', style: context.text.headlineSmall),
            const SizedBox(height: 4),
            Text(l10n.get('khatmaFinished'), textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.ink, height: 1.5)),
            const SizedBox(height: 8),
            OutlinedButton(
              style: OutlinedButton.styleFrom(foregroundColor: _read),
              onPressed: () => setState(() => _fresh = true),
              child: Text(l10n.get('khatmaAgain')),
            ),
          ]),
        ),
      ] else ...[
        // the circle itself: everyone on the rug round the mushaf
        if (widget.circle) Center(child: KhatmaCircle(state: s, onInvite: () => _invite(context, l10n))),
        if (widget.circle) ...[
        const SizedBox(height: 6),
        Center(
          child: TextButton.icon(
            onPressed: () => _invite(context, l10n),
            icon: const Icon(Icons.person_add_alt_rounded, size: 18, color: familyColor),
            label: Text(l10n.get('khatmaInviteSomeone'), style: context.text.labelLarge?.copyWith(color: familyColor)),
          ),
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton.icon(
            onPressed: () => setState(() => _parts = !(_parts ?? s.khatma.takenBy(me ?? '').isEmpty)),
            icon: Icon((_parts ?? s.khatma.takenBy(me ?? '').isEmpty) ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: p.muted),
            label: Text(l10n.get('khatmaAllParts'), style: context.text.labelLarge?.copyWith(color: p.ink)),
          ),
        ),
        ],
        if (!widget.circle || (_parts ?? s.khatma.takenBy(me ?? '').isEmpty)) ...[
        Text(l10n.get('khatmaHint'), style: context.text.labelMedium?.copyWith(color: p.muted)),
        const SizedBox(height: 8),
        GridView.count(
          crossAxisCount: 6,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          childAspectRatio: 0.92,
          children: [
            for (var juz = 1; juz <= 30; juz++) _part(context, l10n, blank ? null : k.of(juz), juz, me),
          ],
        ),
        ],
      ],
    ]);
  }

  Widget _part(BuildContext context, AppLocalizations l10n, KhatmaPart? part, int juz, String? me) {
    final p = context.palette;
    final mine = part != null && part.taker == me;
    final color = part == null ? p.border : (part.done ? _read : (mine ? familyColor : p.muted));
    final who = part == null ? null : widget.state.avatarOf(part.taker);
    return Semantics(
      button: true,
      label: part == null ? l10n.fmt('khatmaTakeAsk', {'n': juz}) : l10n.fmt('khatmaHas', {'n': juz, 'name': widget.state.nameOf(part.taker)}),
      child: TapScale(
        onTap: () => part == null ? _take(context, l10n, juz) : (mine ? _mine(context, l10n, part) : _theirs(context, l10n, part)),
        child: SketchBorder(
          color: color,
          seed: juz * 7,
          width: part == null ? 1.1 : 1.6,
          fill: part?.done == true ? _read.withValues(alpha: 0.16) : (mine ? familyColor.withValues(alpha: 0.07) : null),
          child: Stack(alignment: Alignment.center, children: [
            Text(_n(l10n, juz), style: context.text.titleMedium?.copyWith(color: part == null ? p.muted : p.ink, fontWeight: FontWeight.w700)),
            if (who != null) PositionedDirectional(top: 2, end: 2, child: EmojiGlyph(who, size: 15)),
            if (part?.done == true) const PositionedDirectional(bottom: 1, start: 2, child: Icon(Icons.check_rounded, color: _read, size: 14)),
          ]),
        ),
      ),
    );
  }

  Future<void> _take(BuildContext context, AppLocalizations l10n, int juz) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.fmt('khatmaTakeAsk', {'n': _n(l10n, juz)})),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: Text(l10n.get('cancel'))),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(l10n.get('khatmaTakeGo'))),
        ],
      ),
    );
    if (ok != true) return;
    final err = await ref.read(circleOf(widget.kind).notifier).takePart(juz);
    if (mounted) setState(() => _fresh = false);
    if (err != null && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.get(err.contains('duplicate') || err.contains('taken') ? 'khatmaTaken' : 'familyOffline'))));
    }
  }

  // a free place on the rug: the code to send, and a way to copy it
  Future<void> _invite(BuildContext context, AppLocalizations l10n) {
    final code = widget.state.family?.code ?? '';
    return showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l10n.get('khatmaInviteTitle'), textAlign: TextAlign.center),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(circleWord(l10n, widget.kind, 'familyInviteHint'), textAlign: TextAlign.center, style: c.text.bodyMedium?.copyWith(color: c.palette.muted, height: 1.5)),
          const SizedBox(height: 12),
          Text(code, style: c.text.headlineSmall?.copyWith(color: familyColor, fontWeight: FontWeight.w800, letterSpacing: 3)),
        ]),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: familyColor),
            icon: const Icon(Icons.copy_rounded, size: 18),
            label: Text(l10n.get('khatmaInviteCopy')),
            onPressed: () {
              Clipboard.setData(ClipboardData(text: code));
              Navigator.pop(c);
              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(circleWord(l10n, widget.kind, 'familyCodeCopied').replaceAll('{code}', code))));
            },
          ),
        ],
      ),
    );
  }

  void _theirs(BuildContext context, AppLocalizations l10n, KhatmaPart part) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(l10n.fmt('khatmaHas', {'n': _n(l10n, part.juz), 'name': widget.state.nameOf(part.taker)}))));

  Future<void> _mine(BuildContext context, AppLocalizations l10n, KhatmaPart part) => showModalBottomSheet<void>(
        context: context,
        builder: (sheet) {
          final n = ref.read(circleOf(widget.kind).notifier);
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                InkText(l10n.fmt('khatmaYours', {'n': _n(l10n, part.juz)}), style: sheet.text.headlineSmall),
                const SizedBox(height: 12),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _read, padding: const EdgeInsets.symmetric(vertical: 12)),
                  icon: Icon(part.done ? Icons.undo_rounded : Icons.check_rounded),
                  label: Text(l10n.get(part.done ? 'khatmaNotYet' : 'khatmaRead1')),
                  onPressed: () {
                    Navigator.pop(sheet);
                    n.markPart(part.juz, !part.done);
                  },
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.menu_book_rounded),
                  label: Text(l10n.get('khatmaOpen')),
                  onPressed: () {
                    Navigator.pop(sheet);
                    MushafScreen.open(context, page: juzStartPage[part.juz - 1]);
                  },
                ),
                if (!part.done)
                  TextButton(
                    onPressed: () {
                      Navigator.pop(sheet);
                      n.dropPart(part.juz);
                    },
                    child: Text(l10n.get('khatmaGiveBack'), style: sheet.text.labelLarge?.copyWith(color: sheet.palette.muted)),
                  ),
              ]),
            ),
          );
        },
      );
}
