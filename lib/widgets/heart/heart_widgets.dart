import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/heart.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../logic/dialect_profile.dart';
import '../../models/user_role.dart';
import '../../providers/app_providers.dart';
import '../../providers/preferences_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../journal/decor.dart';
import '../journal/paper.dart';
import '../journal/sketch.dart';
import '../ui/cards.dart';
import '../ui/inputs.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';

const moodColor = Color(0xFFEC4899);
const niyyahColor = Color(0xFF0E7A62);

// ---------------------------------------------------------------------------
// Mood: four check-ins across the day

/// Supportive line shown after picking a mood.
String moodReplyKey(int score) => switch (score) {
      4 => 'moodReply4',
      3 => 'moodReply3',
      2 => 'moodReply2',
      _ => 'moodReply1',
    };

class MoodCard extends ConsumerWidget {
  final int index;
  final bool kid;
  const MoodCard({super.key, this.index = 0, this.kid = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final dialect = DialectProfile.fromCity(ref.watch(cityProvider));
    final date = ref.watch(currentDateProvider);
    final day = dayKey(date);
    // Perf (flutter_performance): watch only today's mood map. Its
    // identity is preserved when niyyah/custom change, so toggling an
    // intention no longer rebuilds the four mood rows.
    final moods = ref.watch(heartProvider.select((h) => h.moodsOn(day)));
    final options = kid ? kidMoods : adultMoods;
    final isToday = DateUtils.isSameDay(date, DateTime.now());
    final now = currentMoodSlot(DateTime.now());
    final last = () {
      for (final s in moodSlots.reversed) {
        if (moods[s.id] != null) return moods[s.id];
      }
      return null;
    }();
    final lastScore = last == null ? 0 : moodScore(last);

    return SectionCard(
      index: index,
      title: l10n.get('moodTracker'),
      emoji: last ?? '🙂',
      color: moodColor,
      paper: PaperKind.dots,
      progress: moods.length / moodSlots.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(dialect.moodAsk(lang, female: ref.watch(userRoleProvider) == UserRole.adultFemale),
              style: context.text.titleMedium?.copyWith(color: p.muted)),
          const SizedBox(height: 10),
          for (var i = 0; i < moodSlots.length; i++)
            _SlotRow(
              slot: moodSlots[i],
              picked: moods[moodSlots[i].id],
              options: options,
              current: isToday && moodSlots[i].id == now.id,
              future: isToday && moodSlots[i].fromHour > DateTime.now().hour,
              onPick: (emoji) {
                HapticFeedback.selectionClick();
                ref.read(heartProvider.notifier).setMood(day, moodSlots[i].id, emoji);
                if (kid) {
                  ref.read(dailyEntryProvider.notifier).updateChildMood(emoji);
                }
              },
            ).animate(delay: (60 * i).ms).fadeIn(duration: 260.ms).slideX(begin: 0.05),
          if (last != null && !kid) ...[
            const SizedBox(height: 10),
            AnimatedSwitcher(
              duration: AppMotion.medium,
              child: StickyNote(
                key: ValueKey(lastScore),
                color: lastScore >= 3 ? const Color(0xFFFFE98A) : const Color(0xFFFFD6E2),
                angle: -0.012,
                child: Row(
                  children: [
                    AnimatedEmoji(last, motion: EmojiMotion.pulse, size: 26),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(l10n.get(moodReplyKey(lastScore)),
                          style: context.text.bodyLarge?.copyWith(color: const Color(0xFF3A3A3A), height: 1.4)),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _SlotRow extends StatelessWidget {
  final MoodSlot slot;
  final String? picked;
  final List<MoodOption> options;
  final bool current;
  final bool future;
  final ValueChanged<String> onPick;
  const _SlotRow({
    required this.slot,
    required this.picked,
    required this.options,
    required this.current,
    required this.future,
    required this.onPick,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return AnimatedContainer(
      duration: AppMotion.perhaps(context, AppMotion.medium),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: current ? moodColor.withValues(alpha: 0.08) : Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: current ? moodColor.withValues(alpha: 0.5) : Colors.transparent, width: 1.4),
      ),
      child: Opacity(
        opacity: future && picked == null ? 0.45 : 1,
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Row(children: [
                EmojiGlyph(slot.emoji, size: (18) * 1.1),
                const SizedBox(width: 4),
                Flexible(
                  // No ellipsis: at text scale 2.0 the slot name wraps
                  // instead of truncating (accessibility-as-code).
                  child: Text(l10n.get(slot.labelKey),
                      style: context.text.titleSmall?.copyWith(
                        color: current ? moodColor : p.ink,
                        fontWeight: current ? FontWeight.w800 : FontWeight.w500,
                      )),
                ),
              ]),
            ),
            for (final o in options)
              Expanded(
                // TapScale semantics carry a real onTap action for screen
                // readers (the old Semantics node had none) and minTarget
                // guarantees 48dp even before a mood is picked.
                child: TapScale(
                    semanticLabel: '${l10n.get(slot.labelKey)}: ${l10n.get(o.labelKey)}',
                    semanticSelected: picked == o.emoji,
                    minTarget: 48,
                    onTap: () => onPick(o.emoji),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AnimatedScale(
                          scale: picked == o.emoji ? 1.25 : (picked == null ? 1 : 0.85),
                          duration: AppMotion.medium,
                          curve: Curves.easeOutBack,
                          child: AnimatedOpacity(
                            duration: AppMotion.fast,
                            opacity: picked == null || picked == o.emoji ? 1 : 0.35,
                            child: picked == o.emoji
                                ? AnimatedEmoji(o.emoji, motion: EmojiMotion.bounce, size: 28, active: true)
                                : EmojiGlyph(o.emoji, size: (26) * 1.1),
                          ),
                        ),
                        if (picked == o.emoji)
                          Text(l10n.get(o.labelKey),
                                  textAlign: TextAlign.center,
                                  style: context.text.labelSmall?.copyWith(color: moodColor, fontWeight: FontWeight.w700))
                              .animate()
                              .fadeIn(duration: 200.ms),
                      ],
                    ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Niyyah: renew the intention before each action

class NiyyahCard extends ConsumerWidget {
  final int index;
  const NiyyahCard({super.key, this.index = 0});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode;
    final day = dayKey(ref.watch(currentDateProvider));
    // Perf: renewed list + custom list identities survive mood edits,
    // so a mood tap no longer rebuilds the intention chips.
    final renewedList = ref.watch(heartProvider.select((h) => h.niyyah[day]));
    final custom = ref.watch(heartProvider.select((h) => h.custom));
    final renewed = (renewedList ?? const <String>[]).toSet();
    final items = [...builtInNiyyat, ...custom];
    final done = items.where((i) => renewed.contains(i.key)).length;

    return SectionCard(
      index: index,
      title: l10n.get('niyyahTitle'),
      emoji: '🤍',
      color: niyyahColor,
      paper: PaperKind.ruled,
      progress: items.isEmpty ? 0 : done / items.length,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // the hadith, written like a quote taped in the journal
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
            decoration: BoxDecoration(
              color: niyyahColor.withValues(alpha: 0.07),
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: BorderDirectional(start: BorderSide(color: niyyahColor.withValues(alpha: 0.6), width: 4)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('«${l10n.get('niyyahHadith')}»',
                    style: context.text.titleLarge?.copyWith(color: niyyahColor, height: 1.5)),
                Text(l10n.get('niyyahHadithSrc'), style: context.text.labelMedium?.copyWith(color: p.muted)),
              ],
            ),
          ).animate().fadeIn(duration: 400.ms).slideY(begin: 0.1),
          const SizedBox(height: 10),
          Text(l10n.fmt('niyyahCount', {'n': done, 'm': items.length}),
              style: context.text.titleSmall?.copyWith(color: p.muted)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < items.length; i++)
                _NiyyahChip(
                  item: items[i],
                  lang: lang,
                  renewed: renewed.contains(items[i].key),
                  custom: !builtInNiyyat.any((b) => b.key == items[i].key),
                  onTap: () => _open(context, ref, items[i], day, renewed.contains(items[i].key), lang),
                ).animate(delay: (35 * i).ms).fadeIn(duration: 220.ms).scaleXY(begin: 0.85, end: 1, curve: Curves.easeOutBack),
              TapScale(
                semanticLabel: l10n.get('niyyahAdd'),
                minTarget: 48,
                onTap: () => _addCustom(context, ref),
                child: SketchBorder(
                  color: p.muted,
                  seed: 31,
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text('＋ ${l10n.get('niyyahAdd')}', style: context.text.titleSmall?.copyWith(color: p.muted)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _open(BuildContext context, WidgetRef ref, NiyyahItem item, String day, bool renewed, String lang) {
    final l10n = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.maybeOf(context);
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        final p = ctx.palette;
        return Container(
          decoration: BoxDecoration(color: p.paper, borderRadius: const BorderRadius.vertical(top: Radius.circular(AppRadius.lg))),
          padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.paddingOf(ctx).bottom),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: AnimatedEmoji(item.emoji, motion: EmojiMotion.float, size: 48, active: true)),
              const SizedBox(height: 6),
              Text('${l10n.get('niyyahBefore')} ${item.name(lang)}',
                  textAlign: TextAlign.center, style: ctx.text.headlineSmall?.copyWith(color: p.ink)),
              const SizedBox(height: 12),
              StickyNote(
                color: const Color(0xFFDFF3E8),
                angle: 0.01,
                child: Text('“${item.intent(lang)}”',
                    style: ctx.text.titleLarge?.copyWith(color: const Color(0xFF1F3A2E), height: 1.6)),
              ).animate().fadeIn(duration: 300.ms).scaleXY(begin: 0.95, end: 1),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: renewed ? p.muted : niyyahColor,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.sm)),
                ),
                icon: Doodle(renewed ? Icons.undo_rounded : Icons.favorite_rounded),
                label: Text(l10n.get(renewed ? 'niyyahUndo' : 'niyyahRenew'),
                    style: ctx.text.titleMedium?.copyWith(color: Colors.white)),
                onPressed: () {
                  final now = ref.read(heartProvider.notifier).toggleNiyyah(day, item.key);
                  Navigator.pop(ctx);
                  if (now) {
                    HapticFeedback.mediumImpact();
                    Celebration.burst(context, count: 40, colors: const [niyyahColor, CategoryColors.gold, Color(0xFFFFFFFF)]);
                  }
                },
              ),
              if (!builtInNiyyat.any((b) => b.key == item.key))
                TextButton(
                  onPressed: () {
                    final n = ref.read(heartProvider.notifier);
                    n.removeCustom(item.key);
                    Navigator.pop(ctx);
                    showUndoSnackBar(messenger, l10n, item.name(lang), () => n.restoreCustom(item));
                  },
                  child: Text(l10n.get('delete'), style: TextStyle(color: p.margin)),
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _addCustom(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context);
    final name = TextEditingController();
    final intent = TextEditingController();
    var emoji = '✨';
    const emojis = ['✨', '🚗', '🛒', '📞', '🧹', '✍️', '🎁', '🌱'];
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('🤍 ${l10n.get('niyyahAdd')}', style: ctx.text.headlineSmall),
                  const SizedBox(height: 10),
                  Wrap(spacing: 6, children: [
                    for (final e in emojis)
                      ChoiceChip(label: Text(e, style: const TextStyle(fontSize: 18)), selected: emoji == e, onSelected: (_) => setState(() => emoji = e)),
                  ]),
                  TextField(
                    controller: name,
                    autofocus: true,
                    textInputAction: TextInputAction.next,
                    decoration: InputDecoration(labelText: l10n.get('niyyahAction')),
                  ),
                  TextField(
                    controller: intent,
                    minLines: 2,
                    maxLines: 3,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      if (name.text.trim().isEmpty) return;
                      ref.read(heartProvider.notifier).addCustom(name.text.trim(), intent.text.trim(), emoji);
                      Navigator.pop(ctx);
                    },
                    decoration: InputDecoration(labelText: l10n.get('niyyahIntent')),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: () {
                      if (name.text.trim().isEmpty) return;
                      ref.read(heartProvider.notifier).addCustom(name.text.trim(), intent.text.trim(), emoji);
                      Navigator.pop(ctx);
                    },
                    child: Text(l10n.get('save')),
                  ),
                ],
              ),
            ),
          ),
        );
      }),
    );
  }
}

class _NiyyahChip extends StatelessWidget {
  final NiyyahItem item;
  final String lang;
  final bool renewed;
  final bool custom;
  final VoidCallback onTap;
  const _NiyyahChip({required this.item, required this.lang, required this.renewed, required this.custom, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TapScale(
      semanticLabel: item.name(lang),
      semanticSelected: renewed,
      minTarget: 48,
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppMotion.perhaps(context, AppMotion.medium),
        curve: AppMotion.emphasized,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: renewed ? niyyahColor.withValues(alpha: 0.14) : p.card,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          border: Border.all(color: renewed ? niyyahColor : p.border, width: renewed ? 1.8 : 1),
          boxShadow: renewed ? [BoxShadow(color: niyyahColor.withValues(alpha: 0.25), blurRadius: 10)] : null,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            EmojiGlyph(item.emoji, size: (17) * 1.1),
            const SizedBox(width: 5),
            // Flexible so a long custom name wraps inside the chip at
            // text scale 2.0 instead of overflowing the Wrap.
            Flexible(
              child: Text(item.name(lang),
                  style: context.text.titleSmall?.copyWith(
                    color: renewed ? niyyahColor : p.ink,
                    fontWeight: renewed ? FontWeight.w800 : FontWeight.w500,
                  )),
            ),
            if (renewed) ...[
              const SizedBox(width: 4),
              const Doodle(Icons.favorite_rounded, size: 14, color: niyyahColor).animate().scale(curve: Curves.elasticOut, duration: 600.ms),
            ],
          ],
        ),
      ),
    );
  }
}
