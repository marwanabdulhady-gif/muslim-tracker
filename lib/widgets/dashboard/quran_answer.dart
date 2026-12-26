import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:share_plus/share_plus.dart';

import '../../data/docs/heart.dart';
import '../../data/docs/synced_doc.dart' show dayKey;
import '../../logic/quran_answer.dart';
import '../../providers/app_providers.dart';
import '../../providers/quran_answer_provider.dart';
import '../../theme/app_palette.dart';
import '../ui/motion.dart';

/// «الإجابة القرآنية» entry under the day room: one calm wide button,
/// tied to the prayer corner. One tap on a state = one curated verse
/// for reflection in that باب — a topical index, not a random draw.
class QuranAnswerEntry extends StatelessWidget {
  const QuranAnswerEntry({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    final title = ar ? 'الإجابة القرآنية' : 'Quranic answer';
    final sub = ar
        ? 'كيف قلبك الآن؟ آية للتدبر على قد حالتك'
        : 'How is your heart now? A verse for your state';
    return Semantics(
      container: true,
      button: true,
      label: '$title. $sub',
      child: TapScale(
        onTap: () => showQuranAnswerSheet(context),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: p.card.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(16),
            border:
                Border.all(color: p.accent.withValues(alpha: 0.65), width: 1.4),
            boxShadow: [
              BoxShadow(
                  color: p.shadow.withValues(alpha: 0.16),
                  blurRadius: 8,
                  offset: const Offset(0, 3)),
              BoxShadow(
                  color: p.accent.withValues(alpha: 0.22), blurRadius: 14),
            ],
          ),
          child: Row(
            children: [
              Icon(Icons.menu_book_outlined, color: p.accent, size: 24),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: context.text.titleSmall?.copyWith(
                            color: p.ink,
                            fontWeight: FontWeight.w800,
                            height: 1.15)),
                    Text(sub,
                        style: context.text.bodySmall
                            ?.copyWith(color: p.muted, height: 1.15)),
                  ],
                ),
              ),
              Icon(Icons.chevron_left_rounded, color: p.muted),
            ],
          ),
        ),
      ),
    );
  }
}

void showQuranAnswerSheet(BuildContext context) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const QuranAnswerSheet(),
  );
}

/// State picker + verse + «آياتي المحفوظة». Radical simplicity: tap a
/// state, read the verse, then «آية أخرى» / save / share — or open the
/// saved list and delete from it. The picker folds after picking so
/// the verse stays on screen with 17 states (impeccable_critique).
class QuranAnswerSheet extends ConsumerStatefulWidget {
  /// Injectable for tests/screenshots.
  final QuranStateId? initialState;
  final bool initialSaved;

  /// Injectable share action for tests; defaults to the system share
  /// sheet via share_plus, with a clipboard fallback.
  final Future<void> Function(String text)? onShare;
  const QuranAnswerSheet(
      {super.key, this.initialState, this.initialSaved = false, this.onShare});

  @override
  ConsumerState<QuranAnswerSheet> createState() => _QuranAnswerSheetState();
}

class _QuranAnswerSheetState extends ConsumerState<QuranAnswerSheet> {
  QuranStateId? _state;
  int _index = 0;
  bool _pickerOpen = true;
  bool _showSaved = false;

  @override
  void initState() {
    super.initState();
    _state = widget.initialState;
    _pickerOpen = widget.initialState == null;
    _showSaved = widget.initialSaved;
  }

  void _pick(QuranStateId s) => setState(() {
        _state = s;
        _index = 0;
        _pickerOpen = false;
      });

  Future<void> _share(QuranVerse verse, bool ar) async {
    final text = verseShareText(verse, ar: ar);
    try {
      if (widget.onShare != null) {
        await widget.onShare!(text);
      } else {
        await SharePlus.instance.share(ShareParams(text: text));
      }
    } catch (_) {
      // Honest fallback: copied, not shared — say so (egyptian_copy).
      await Clipboard.setData(ClipboardData(text: text));
      if (!mounted) return;
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
          content: Text(ar
              ? 'المشاركة ما اشتغلتش، فنسخنا الآية. الصقها في أي مكان تحبه.'
              : 'Sharing failed, so the verse was copied instead.')));
    }
  }

  void _deleteSaved(QuranVerse verse, bool ar) {
    ref.read(savedVersesProvider.notifier).remove(verse.id);
    ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(
      content: Text(ar
          ? 'اتشالت آية سورة ${verse.surahAr} من المحفوظة.'
          : 'Removed the verse from Surah ${verse.surahEn}.'),
      action: SnackBarAction(
        label: ar ? 'تراجع' : 'Undo',
        onPressed: () =>
            ref.read(savedVersesProvider.notifier).toggle(verse.id),
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ar = Localizations.localeOf(context).languageCode == 'ar';
    // Tie to today's recorded mood: suggest (never force) a starting باب.
    QuranStateId? suggested;
    try {
      final day = dayKey(ref.watch(currentDateProvider));
      final mood = ref.watch(heartProvider.select((h) => h.lastMood(day)));
      if (mood != null) suggested = suggestedStateForMoodScore(moodScore(mood));
    } catch (_) {}
    final verses = _state == null ? const <QuranVerse>[] : versesFor(_state!);
    final verse = verses.isEmpty ? null : verses[_index % verses.length];
    final saved = ref.watch(savedVersesProvider);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(ar ? 'الإجابة القرآنية' : 'Quranic answer',
                style: context.text.titleLarge?.copyWith(
                    color: p.ink, fontWeight: FontWeight.w800, height: 1.45)),
            const SizedBox(height: 2),
            Text(
              ar
                  ? 'كيف قلبك الآن؟ اختر حالتك واقرأ آية مختارة للتدبر في بابها.'
                  : 'How is your heart now? Pick your state and read a verse chosen for reflection.',
              style: context.text.bodyMedium
                  ?.copyWith(color: p.muted, height: 1.35),
            ),
            const SizedBox(height: 12),
            _ActionButton(
              icon: _showSaved
                  ? Icons.arrow_back_rounded
                  : Icons.bookmarks_outlined,
              label: _showSaved
                  ? (ar ? 'رجوع للحالات' : 'Back to states')
                  : (ar
                      ? 'آياتي المحفوظة (${saved.length})'
                      : 'My saved verses (${saved.length})'),
              onTap: () => setState(() => _showSaved = !_showSaved),
            ),
            if (_showSaved) ...[
              const SizedBox(height: 14),
              _SavedList(
                savedIds: saved,
                ar: ar,
                onShare: (v) => _share(v, ar),
                onDelete: (v) => _deleteSaved(v, ar),
                onBrowse: () => setState(() => _showSaved = false),
              ),
            ] else ...[
              const SizedBox(height: 12),
              if (_pickerOpen)
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var i = 0; i < quranStates.length; i++)
                      _StateChip(
                        state: quranStates[i],
                        ar: ar,
                        selected: _state == quranStates[i].id,
                        suggested:
                            suggested == quranStates[i].id && _state == null,
                        sortIndex: i,
                        onTap: () => _pick(quranStates[i].id),
                      ),
                  ],
                )
              else if (_state != null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        ar
                            ? 'حالتك: ${quranStates.firstWhere((s) => s.id == _state).labelAr}'
                            : 'Your state: ${quranStates.firstWhere((s) => s.id == _state).labelEn}',
                        style: context.text.titleSmall?.copyWith(
                            color: p.ink, fontWeight: FontWeight.w800),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _ActionButton(
                        icon: Icons.swap_horiz_rounded,
                        label: ar ? 'غيّر الحالة' : 'Change state',
                        onTap: () => setState(() => _pickerOpen = true),
                      ),
                    ),
                  ],
                ),
            ],
            if (!_showSaved && verse != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
                decoration: BoxDecoration(
                  color: p.cardAlt.withValues(alpha: 0.55),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: p.accent.withValues(alpha: 0.5)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      label: ar
                          ? 'آية من سورة ${verse.surahAr}، الآية ${verse.ayah}'
                          : 'Verse from Surah ${verse.surahEn}, ayah ${verse.ayah}',
                      child: Text(
                        '﴿${verse.text}﴾',
                        textAlign: TextAlign.center,
                        textDirection: TextDirection.rtl,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 23,
                          height: 1.9,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      ar
                          ? 'سورة ${verse.surahAr} — الآية ${verse.ayah}'
                          : 'Surah ${verse.surahEn} — ayah ${verse.ayah}',
                      textAlign: TextAlign.center,
                      style: context.text.labelLarge?.copyWith(
                          color: p.accent, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      ar
                          ? 'آية ${_index % verses.length + 1} من ${verses.length} في هذا الباب'
                          : 'Verse ${_index % verses.length + 1} of ${verses.length} in this باب',
                      textAlign: TextAlign.center,
                      style: context.text.bodySmall
                          ?.copyWith(color: p.muted, height: 1.3),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      ar ? verse.reflectionAr : verse.reflectionEn,
                      style: context.text.bodyMedium
                          ?.copyWith(color: p.ink, height: 1.55),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.refresh_rounded,
                      label: ar ? 'آية أخرى' : 'Another',
                      semanticLabel:
                          ar ? 'آية أخرى في هذا الباب' : 'Another verse here',
                      onTap: () => setState(() => _index++),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionButton(
                      icon: saved.contains(verse.id)
                          ? Icons.bookmark_rounded
                          : Icons.bookmark_border_rounded,
                      label: saved.contains(verse.id)
                          ? (ar ? 'محفوظة' : 'Saved')
                          : (ar ? 'احفظها' : 'Save it'),
                      selected: saved.contains(verse.id),
                      onTap: () => ref
                          .read(savedVersesProvider.notifier)
                          .toggle(verse.id),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionButton(
                      icon: Icons.share_outlined,
                      label: ar ? 'شاركها' : 'Share',
                      semanticLabel: ar
                          ? 'شارك آية سورة ${verse.surahAr} كنص'
                          : 'Share the verse from Surah ${verse.surahEn} as text',
                      onTap: () => _share(verse, ar),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 14),
            Text(
              ar
                  ? 'آيات مختارة للتدبر في هذا الباب، ليست استخارة ولا بديلًا عن قراءة القرآن في سياقه. أنا رفيق ليومك، مش مفتي — لو محتاج فتوى اسأل عالم تثق فيه. النص القرآني حرفيًا من Tanzil (tanzil.net).'
                  : 'Verses chosen for reflection in this باب — not istikhara, and no substitute for reading the Quran in context. A companion for your day, not a mufti. Verse text verbatim from Tanzil (tanzil.net).',
              style: context.text.bodySmall
                  ?.copyWith(color: p.muted, height: 1.45),
            ),
          ],
        ),
      ),
    );
  }
}

class _StateChip extends StatelessWidget {
  final QuranState state;
  final bool ar;
  final bool selected;
  final bool suggested;
  final int sortIndex;
  final VoidCallback onTap;
  const _StateChip({
    required this.state,
    required this.ar,
    required this.selected,
    required this.suggested,
    required this.sortIndex,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = ar ? state.labelAr : state.labelEn;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      sortKey: OrdinalSortKey(sortIndex.toDouble()),
      label: suggested
          ? (ar
              ? '$label، مقترحة من مزاجك النهاردة'
              : '$label, suggested from today\'s mood')
          : label,
      child: TapScale(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.accent.withValues(alpha: 0.18) : p.card,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected || suggested ? p.accent : p.border,
              width: selected || suggested ? 1.6 : 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (suggested) ...[
                Icon(Icons.favorite_rounded, size: 15, color: p.accent),
                const SizedBox(width: 5),
              ],
              Text(label,
                  style: context.text.labelLarge?.copyWith(
                      color: p.ink,
                      fontWeight:
                          selected ? FontWeight.w800 : FontWeight.w600)),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionButton extends StatelessWidget {
  final IconData icon;
  final String label;

  /// Spoken label when the visible label is shortened
  /// (flutter_accessibility_as_code: name the real action).
  final String? semanticLabel;
  final bool selected;
  final VoidCallback onTap;
  const _ActionButton(
      {required this.icon,
      required this.label,
      this.semanticLabel,
      this.selected = false,
      required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: semanticLabel ?? label,
      child: TapScale(
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 52),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? p.accent.withValues(alpha: 0.18) : p.card,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
                color: selected ? p.accent : p.border,
                width: selected ? 1.6 : 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 20, color: p.accent),
              const SizedBox(width: 7),
              Flexible(
                child: Text(label,
                    style: context.text.labelLarge
                        ?.copyWith(color: p.ink, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// «آياتي المحفوظة»: saved verses (ids resolved against the curated
/// library, stale ids skipped), each shareable and deletable.
class _SavedList extends StatelessWidget {
  final List<String> savedIds;
  final bool ar;
  final void Function(QuranVerse) onShare;
  final void Function(QuranVerse) onDelete;
  final VoidCallback onBrowse;
  const _SavedList({
    required this.savedIds,
    required this.ar,
    required this.onShare,
    required this.onDelete,
    required this.onBrowse,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final verses = [
      for (final id in savedIds)
        if (verseById(id) != null) verseById(id)!,
    ];
    if (verses.isEmpty) {
      // First-use empty state: value + one next action (egyptian_copy).
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(Icons.bookmarks_outlined, size: 36, color: p.muted),
          const SizedBox(height: 8),
          Text(
            ar
                ? 'لسه ما حفظتش آيات. أي آية تعجبك اضغط «احفظها» وهتلاقيها هنا.'
                : 'No saved verses yet. Tap “Save it” on a verse and it will live here.',
            textAlign: TextAlign.center,
            style:
                context.text.bodyMedium?.copyWith(color: p.muted, height: 1.5),
          ),
          const SizedBox(height: 12),
          _ActionButton(
            icon: Icons.menu_book_outlined,
            label: ar ? 'اختار حالتك واقرأ آية' : 'Pick your state',
            onTap: onBrowse,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < verses.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          _SavedCard(
            verse: verses[i],
            ar: ar,
            onShare: () => onShare(verses[i]),
            onDelete: () => onDelete(verses[i]),
          ),
        ],
      ],
    );
  }
}

class _SavedCard extends StatelessWidget {
  final QuranVerse verse;
  final bool ar;
  final VoidCallback onShare;
  final VoidCallback onDelete;
  const _SavedCard({
    required this.verse,
    required this.ar,
    required this.onShare,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final state = stateOf(verse);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: p.cardAlt.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            ar ? 'باب: ${state.labelAr}' : 'باب: ${state.labelEn}',
            style: context.text.labelMedium
                ?.copyWith(color: p.muted, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Semantics(
            label: ar
                ? 'آية محفوظة من سورة ${verse.surahAr}، الآية ${verse.ayah}'
                : 'Saved verse from Surah ${verse.surahEn}, ayah ${verse.ayah}',
            child: Text(
              '﴿${verse.text}﴾',
              textAlign: TextAlign.center,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                color: p.ink,
                fontSize: 19,
                height: 1.85,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            ar
                ? 'سورة ${verse.surahAr} — الآية ${verse.ayah}'
                : 'Surah ${verse.surahEn} — ayah ${verse.ayah}',
            textAlign: TextAlign.center,
            style: context.text.labelLarge
                ?.copyWith(color: p.accent, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _ActionButton(
                  icon: Icons.share_outlined,
                  label: ar ? 'شاركها' : 'Share',
                  semanticLabel: ar
                      ? 'شارك آية سورة ${verse.surahAr} المحفوظة كنص'
                      : 'Share the saved verse from Surah ${verse.surahEn} as text',
                  onTap: onShare,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _ActionButton(
                  icon: Icons.delete_outline_rounded,
                  label: ar ? 'احذفها' : 'Delete',
                  semanticLabel: ar
                      ? 'احذف آية سورة ${verse.surahAr} من المحفوظة'
                      : 'Delete the verse from Surah ${verse.surahEn} from saved',
                  onTap: onDelete,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
