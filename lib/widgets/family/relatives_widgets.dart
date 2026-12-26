import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/relatives.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../illustrations/animated_emoji.dart';
import '../journal/sketch.dart';
import '../ui/inputs.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';

const _c = CategoryColors.family;

String relativeLabel(AppLocalizations l10n, Relative r) => '${r.name} · ${l10n.get('rel_${r.relation}')}';

/// Keeps the day's silat-al-rahim tick and "who" line in step with the list.
void syncSilatFromRelatives(WidgetRef ref, String day) {
  final doc = ref.read(relativesProvider);
  final reached = doc.doneOn(day).entries.where((e) => e.value != TieWay.duaa.name).map((e) => doc.byId(e.key)).whereType<Relative>();
  final names = reached.map((r) => r.name).join('، ');
  final n = ref.read(dailyEntryProvider.notifier);
  n.updateSilatRahim(names.isNotEmpty);
  n.updateFamilyTiesName(names);
}

/// Your relatives, who you mean to reach today, and how you reached them.
class RelativesPanel extends ConsumerWidget {
  const RelativesPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final doc = ref.watch(relativesProvider);
    final day = dayKey(ref.watch(currentDateProvider));
    final plan = doc.planOn(day);
    final reached = doc.doneOn(day);
    final living = doc.living;
    final remembered = doc.remembered;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(children: [
          Expanded(
            child: Text('💞 ${l10n.get('relativesTitle')}', style: context.text.titleLarge?.copyWith(color: p.ink)),
          ),
          TapScale(
            onTap: () => showRelativeSheet(context, ref),
            child: SketchBorder(
              color: _c,
              seed: 61,
              fill: _c.withValues(alpha: 0.08),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Text('＋ ${l10n.get('addRelative')}', style: context.text.labelLarge?.copyWith(color: _c, fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        if (doc.people.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: _c.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(AppRadius.md)),
            child: Row(children: [
              const AnimatedEmoji('👵', motion: EmojiMotion.wiggle, size: 34, active: true),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.get('relativesEmpty'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.4))),
            ]),
          ).animate().fadeIn(duration: 300.ms),
        if (living.isNotEmpty) ...[
          Text(l10n.get('whoToday'), style: context.text.titleSmall?.copyWith(color: p.muted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (var i = 0; i < living.length; i++)
                _PersonChip(
                  person: living[i],
                  selected: plan.contains(living[i].id),
                  reached: reached.containsKey(living[i].id),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    ref.read(relativesProvider.notifier).togglePlan(day, living[i].id);
                  },
                  onLongPress: () => showRelativeSheet(context, ref, existing: living[i]),
                ).animate(delay: (40 * i).ms).fadeIn(duration: 220.ms).scaleXY(begin: 0.8, end: 1, curve: Curves.easeOutBack),
            ],
          ),
          // today's people, with how you reached them
          for (final id in plan)
            if (doc.byId(id) case final r? when !r.passedAway)
              _TodayRow(person: r, way: reached[id], day: day).animate().fadeIn(duration: 260.ms).slideY(begin: 0.15),
          if (plan.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(l10n.get('tapToPlan'), style: context.text.labelMedium?.copyWith(color: p.muted)),
            ),
        ],
        if (remembered.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('🤲 ${l10n.get('rememberInDuaa')}', style: context.text.titleSmall?.copyWith(color: p.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in remembered)
              TapScale(
                semanticLabel: '${r.name} — ${l10n.get('rahimahullah')}',
                semanticHint: l10n.get('holdToEdit'),
                semanticSelected: reached[r.id] == TieWay.duaa.name,
                onTap: () {
                  final was = reached[r.id] == TieWay.duaa.name;
                  ref.read(relativesProvider.notifier).mark(day, r.id, TieWay.duaa);
                  if (!was) HapticFeedback.mediumImpact();
                },
                onLongPress: () => showRelativeSheet(context, ref, existing: r),
                child: AnimatedContainer(
                  duration: AppMotion.perhaps(context, AppMotion.medium),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(
                    color: reached[r.id] == TieWay.duaa.name ? const Color(0xFFEFF6F1) : p.card,
                    borderRadius: BorderRadius.circular(AppRadius.lg),
                    border: Border.all(color: reached[r.id] == TieWay.duaa.name ? CategoryColors.prayer : p.border),
                  ),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Text(reached[r.id] == TieWay.duaa.name ? '🤲' : '🤍', style: const TextStyle(fontSize: 15)),
                      const SizedBox(width: 5),
                      Flexible(child: Text('${r.name} — ${l10n.get('rahimahullah')}', maxLines: 2, style: context.text.labelLarge?.copyWith(color: p.ink))),
                    ]),
                ),
              ),
          ]),
        ],
      ],
    );
  }
}

class _PersonChip extends StatelessWidget {
  final Relative person;
  final bool selected;
  final bool reached;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  const _PersonChip({required this.person, required this.selected, required this.reached, required this.onTap, required this.onLongPress});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: relativeLabel(l10n, person),
      onTap: onTap,
      onLongPress: onLongPress,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: TapScale(
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppMotion.perhaps(context, AppMotion.medium),
            curve: AppMotion.emphasized,
            padding: const EdgeInsetsDirectional.fromSTEB(6, 5, 12, 5),
            decoration: BoxDecoration(
              color: reached ? _c.withValues(alpha: 0.18) : (selected ? _c.withValues(alpha: 0.1) : p.card),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: selected || reached ? _c : p.border, width: selected ? 2 : 1),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 30,
                height: 30,
                alignment: Alignment.center,
                decoration: BoxDecoration(color: _c.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: EmojiGlyph(person.emoji, size: (17) * 1.1),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(person.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.text.titleSmall?.copyWith(color: p.ink, fontWeight: FontWeight.w700, height: 1.1)),
                  if (l10n.get('rel_${person.relation}') != person.name.trim())
                    Text(l10n.get('rel_${person.relation}'),
                        maxLines: 1, overflow: TextOverflow.ellipsis, style: context.text.labelSmall?.copyWith(color: p.muted, height: 1.1)),
                ]),
              ),
              if (reached) ...[
                const SizedBox(width: 4),
                const Doodle(Icons.favorite, size: 14, color: _c).animate().scale(curve: Curves.elasticOut, duration: 600.ms),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

/// One planned person for today: call, visit or message.
class _TodayRow extends ConsumerWidget {
  final Relative person;
  final String? way;
  final String day;
  const _TodayRow({required this.person, required this.way, required this.day});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final done = way != null;
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      decoration: BoxDecoration(
        color: done ? _c.withValues(alpha: 0.1) : p.cardAlt,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: done ? _c.withValues(alpha: 0.6) : p.border.withValues(alpha: 0.6)),
      ),
      child: Row(children: [
        AnimatedEmoji(person.emoji, motion: done ? EmojiMotion.bounce : EmojiMotion.float, size: 24, active: done),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(person.name,
                style: context.text.titleMedium?.copyWith(
                  color: p.ink,
                  decoration: done ? TextDecoration.lineThrough : null,
                  decorationColor: _c,
                )),
            Text(done ? l10n.get('tieDone_$way') : l10n.get('howWillYouReach'), style: context.text.labelSmall?.copyWith(color: done ? _c : p.muted)),
          ]),
        ),
        for (final w in const [TieWay.call, TieWay.visit, TieWay.message])
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Tooltip(
              message: l10n.get('tie_${w.name}'),
              child: TapScale(
                minTarget: 48,
                semanticLabel: l10n.get('tie_${w.name}'),
                semanticSelected: way == w.name,
                onTap: () {
                  final wasDone = way == w.name;
                  ref.read(relativesProvider.notifier).mark(day, person.id, w);
                  syncSilatFromRelatives(ref, day);
                  if (!wasDone) {
                    HapticFeedback.mediumImpact();
                    Celebration.burst(context, count: 35, colors: const [_c, CategoryColors.gold, Color(0xFFF472B6)]);
                  }
                },
                child: AnimatedContainer(
                  duration: AppMotion.perhaps(context, AppMotion.fast),
                  width: 38,
                  height: 38,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: way == w.name ? _c : p.card,
                    shape: BoxShape.circle,
                    border: Border.all(color: way == w.name ? _c : p.border),
                  ),
                  child: AnimatedScale(
                    scale: way == w.name ? 1.15 : 1,
                    duration: AppMotion.medium,
                    curve: Curves.elasticOut,
                    child: Text(tieWayEmoji[w]!, style: const TextStyle(fontSize: 17)),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// Add or edit a relative.
Future<void> showRelativeSheet(BuildContext context, WidgetRef ref, {Relative? existing}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final name = TextEditingController(text: existing?.name ?? '');
  var relation = existing?.relation ?? relations.first.$1;
  var passed = existing?.passedAway ?? false;

  await showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(builder: (ctx, setState) {
      final p = ctx.palette;
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(ctx).bottom),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(existing == null ? '💞 ${l10n.get('addRelative')}' : '✎ ${existing.name}', style: ctx.text.headlineSmall),
                const SizedBox(height: 8),
                TextField(controller: name, autofocus: existing == null, decoration: InputDecoration(labelText: l10n.get('relativeName'))),
                const SizedBox(height: 12),
                Text(l10n.get('relation'), style: ctx.text.titleSmall),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final r in relations)
                    ChoiceChip(
                      avatar: Text(r.$2),
                      label: Text(l10n.get('rel_${r.$1}')),
                      selected: relation == r.$1,
                      selectedColor: _c.withValues(alpha: 0.18),
                      onSelected: (_) => setState(() => relation = r.$1),
                    ),
                ]),
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: passed,
                  activeThumbColor: CategoryColors.prayer,
                  title: Text('🤍 ${l10n.get('passedAway')}', style: ctx.text.titleSmall),
                  subtitle: Text(l10n.get('passedAwaySub'), style: ctx.text.labelSmall?.copyWith(color: p.muted)),
                  onChanged: (v) => setState(() => passed = v),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _c, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: () {
                    if (name.text.trim().isEmpty) return;
                    final n = ref.read(relativesProvider.notifier);
                    if (existing == null) {
                      n.add(name.text, relation, passedAway: passed);
                    } else {
                      n.update(existing.copyWith(name: name.text.trim(), relation: relation, passedAway: passed));
                    }
                    Navigator.pop(ctx);
                  },
                  child: Text(l10n.get('save')),
                ),
                if (existing != null)
                  TextButton(
                    onPressed: () {
                      final n = ref.read(relativesProvider.notifier);
                      final planDays = [
                        for (final e in ref.read(relativesProvider).plan.entries)
                          if (e.value.contains(existing.id)) e.key,
                      ];
                      n.remove(existing.id);
                      Navigator.pop(ctx);
                      showUndoSnackBar(messenger, l10n, existing.name,
                          () => n.restore(existing, planDays: planDays));
                    },
                    child: Text(l10n.get('delete'), style: TextStyle(color: p.margin)),
                  ),
              ],
            ),
          ),
        ),
      );
    }),
  );
}
