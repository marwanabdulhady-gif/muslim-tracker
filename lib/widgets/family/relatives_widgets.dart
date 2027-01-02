import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/docs/relatives.dart';
import '../../data/home_words.dart';
import '../../data/docs/synced_doc.dart';
import '../../l10n/app_localizations.dart';
import '../../providers/app_providers.dart';
import '../../providers/companion_provider.dart';
import '../../theme/app_palette.dart';
import '../../theme/app_tokens.dart';
import '../../logic/family_look.dart';
import '../../logic/family_tree.dart' show sidedWord;
import '../../screens/coach_look_screen.dart';
import '../../screens/family_tree_screen.dart';
import '../room/notebook.dart' show InkWord;
import '../ui/paper_button.dart';
import 'meetings_widgets.dart';
import 'person_picture.dart';
import '../companion/coach_moment.dart';
import '../illustrations/coach_scenes.dart';
import '../illustrations/figures.dart';
import '../journal/sketch.dart';
import '../ui/motion.dart';
import '../journal/doodle_icons.dart';
import '../ui/undo.dart';
import '../journal/ink_text.dart';

const _c = CategoryColors.family;

String relativeLabel(AppLocalizations l10n, Relative r) => '${r.name} · ${relationWord(l10n, r)}';

/// What they are to the user: «ابن عمتي» once it's known, the plain word till then.
String relationWord(AppLocalizations l10n, Relative r) => sidedWord(r)?.of(l10n.locale.languageCode) ?? l10n.get('rel_${r.relation}');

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
            child: InkText('💞 ${l10n.get('relativesTitle')}', style: context.text.titleLarge?.copyWith(color: p.ink)),
          ),
          TapScale(
            onTap: () => showRelativeSheet(context, ref),
            child: SketchBorder(
              color: _c,
              seed: 61,
              fill: _c.withValues(alpha: 0.08),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Text('+ ${l10n.get('addRelative')}', style: context.text.labelLarge?.copyWith(color: _c, fontWeight: FontWeight.w800)),
            ),
          ),
        ]),
        if (doc.people.isNotEmpty)
          Align(alignment: AlignmentDirectional.centerStart, child: InkWord(treeSee2.of(l10n.locale.languageCode, her: ref.watch(speaksToHerProvider)), onTap: () => FamilyTreeScreen.open(context))),
        const SizedBox(height: 8),
        if (doc.people.isEmpty)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: _c.withValues(alpha: 0.06), borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const CoachPicture(CoachScene.hello, size: 96, doing: CoachMood.call),
              const SizedBox(width: 10),
              Expanded(child: Text(l10n.get('relativesEmpty'), style: context.text.bodyMedium?.copyWith(color: p.ink, height: 1.4))),
            ]),
          ).animate().fadeIn(duration: 300.ms),
        if (living.isNotEmpty) ...[
          Text(l10n.get('whoToday'), style: context.text.titleSmall?.copyWith(color: p.muted)),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, box) => Wrap(
              runSpacing: 14,
              children: [
                for (final (i, who) in living.indexed)
                  SizedBox(
                    width: box.maxWidth / 3 - 0.01,
                    child: _Portrait(
                      person: who,
                      ink: inkOf(doc, who),
                      selected: plan.contains(who.id),
                      way: reached[who.id],
                      misses: doc.misses(who.id, day),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        ref.read(relativesProvider.notifier).togglePlan(day, who.id);
                      },
                      onLongPress: () => showRelativeSheet(context, ref, existing: who),
                    ).animate(delay: (40 * i).ms).fadeIn(duration: 220.ms),
                  ),
              ],
            ),
          ),
          // today's people, with how you reached them
          for (final id in plan)
            if (doc.byId(id) case final r? when !r.passedAway)
              _TodayRow(person: r, ink: inkOf(doc, r), way: reached[id], day: day).animate().fadeIn(duration: 260.ms).slideY(begin: 0.15),
          if (plan.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: InkText(l10n.get('tapToPlan'), style: context.text.labelMedium?.copyWith(color: p.muted)),
            ),
        ],
        const MeetingsList(),
        if (remembered.isNotEmpty) ...[
          const SizedBox(height: 12),
          InkText('🤲 ${l10n.get('rememberInDuaa')}', style: context.text.titleSmall?.copyWith(color: p.muted)),
          const SizedBox(height: 6),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final r in remembered)
              TapScale(
                onTap: () {
                  final was = reached[r.id] == TieWay.duaa.name;
                  ref.read(relativesProvider.notifier).mark(day, r.id, TieWay.duaa);
                  if (!was) HapticFeedback.mediumImpact();
                },
                child: GestureDetector(
                  onLongPress: () => showRelativeSheet(context, ref, existing: r),
                  child: AnimatedContainer(
                    duration: AppMotion.medium,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    decoration: BoxDecoration(
                      color: reached[r.id] == TieWay.duaa.name ? const Color(0xFFEFF6F1) : p.card,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: reached[r.id] == TieWay.duaa.name ? CategoryColors.prayer : p.border),
                    ),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      InkText(reached[r.id] == TieWay.duaa.name ? '🤲' : '🤍', style: const TextStyle(fontSize: 15)),
                      const SizedBox(width: 5),
                      Flexible(child: Text('${r.name} — ${l10n.get('rahimahullah')}', maxLines: 2, style: context.text.labelLarge?.copyWith(color: p.ink))),
                    ]),
                  ),
                ),
              ),
          ]),
        ],
      ],
    );
  }
}

/// A relative as they are drawn, their name over a line in their colour. They
/// are glad once you've reached them, and beckon when it's been long.
class _Portrait extends ConsumerWidget {
  final Relative person;
  final Color ink;
  final bool selected, misses;
  final String? way; // how they were reached today
  final VoidCallback onTap, onLongPress;
  const _Portrait({
    required this.person,
    required this.ink,
    required this.selected,
    required this.misses,
    required this.way,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final reached = way != null;
    final relation = relationWord(l10n, person);
    final waits = misses && !reached;
    return Semantics(
      button: true,
      selected: selected,
      label: relativeLabel(l10n, person),
      excludeSemantics: true,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: TapScale(
          onTap: onTap,
          child: Column(children: [
            PersonPicture(person, ink: ink, size: 96, mood: moodOfTie(way, waits: waits), moves: reached || waits),
            const SizedBox(height: 2),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(person.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.text.titleSmall?.copyWith(color: p.ink, fontSize: 16, height: 1.3)),
            ),
            SizedBox(width: 56, height: 7, child: CustomPaint(painter: InkLine(ink, width: selected || reached ? 5 : 2.6))),
            Text(
              waits ? l10n.get(isHer(person) ? 'sheMissesYou' : 'heMissesYou', her: ref.watch(speaksToHerProvider)) : (relation == person.name.trim() ? '' : relation),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.text.labelSmall?.copyWith(color: waits ? ink : p.muted),
            ),
          ]),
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
  final Color ink;
  const _TodayRow({required this.person, required this.ink, required this.way, required this.day});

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
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: done ? _c.withValues(alpha: 0.6) : p.border.withValues(alpha: 0.6)),
      ),
      child: Row(children: [
        PersonPicture(person, ink: ink, size: 48, close: true),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(person.name,
                style: context.text.titleMedium?.copyWith(
                  color: p.ink,
                  decoration: done ? TextDecoration.lineThrough : null,
                  decorationColor: _c,
                )),
            InkText(done ? l10n.get('tieDone_$way', her: isHer(person)) : l10n.get('howWillYouReach', her: isHer(person)), style: context.text.labelSmall?.copyWith(color: done ? _c : p.muted)),
          ]),
        ),
        for (final w in const [TieWay.call, TieWay.visit, TieWay.message])
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4),
            child: Tooltip(
              message: l10n.get('tie_${w.name}'),
              child: TapScale(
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
                  duration: AppMotion.fast,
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
                    child: EmojiGlyph(tieWayEmoji[w]!, size: 20),
                  ),
                ),
              ),
            ),
          ),
      ]),
    );
  }
}

/// What is left to say about where [r] stands: whose child, or whose parent.
(String, List<(String side, String of, String word)>) _standings(List<Relative> people, Relative r, String lang) {
  final h = isHer(r), others = [for (final p in people) if (p.id != r.id) p];
  List<(String, String, String)> named(String relation) => [for (final p in others) if (p.relation == relation) ('', p.id, p.name)];
  return switch (r.relation) {
    'cousin' => ((h ? sheetCousinHer : sheetCousin).of(lang), cousinChoices(others, lang)),
    'grandfather' || 'grandmother' => ((h ? sheetElderHer : sheetElder).of(lang), [('father', '', ofDad.of(lang)), ('mother', '', ofMum.of(lang))]),
    // one brother needs no asking
    'brotherChild' || 'sisterChild' || 'grandchild' => (
        (h ? sheetCousinHer : sheetCousin).of(lang),
        switch (named(const {'brotherChild': 'brother', 'sisterChild': 'sister', 'grandchild': 'child'}[r.relation]!)) { final l when l.length > 1 => l, _ => const [] },
      ),
    _ => ('', const []),
  };
}

/// Add or edit a relative.
Future<void> showRelativeSheet(BuildContext context, WidgetRef ref, {Relative? existing, String? relation}) async {
  relation ??= existing?.relation ?? relations.first.$1;
  final l10n = AppLocalizations.of(context);
  final name = TextEditingController(text: existing?.name ?? '');
  var passed = existing?.passedAway ?? false;
  // drawn as they will be saved
  var draft = existing ?? Relative(id: '', name: '', relation: relation, her: relation == 'spouse' && !ref.read(speaksToHerProvider));
  // Save asks for the name when it's empty, instead of doing nothing
  var nameMissing = false;
  final nameFocus = FocusNode();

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
                InkText(existing == null ? '💞 ${l10n.get('addRelative')}' : '✎ ${existing.name}', style: ctx.text.headlineSmall),
                const SizedBox(height: 8),
                if (!passed) ...[
                  Row(children: [
                    PersonPicture(draft, ink: inkOf(ref.read(relativesProvider), draft), size: 120, mood: CoachMood.wave, moves: true),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        PaperButton(
                          label: l10n.get('dressThem'),
                          color: _c,
                          onTap: () => Navigator.of(ctx).push(MaterialPageRoute<void>(
                            builder: (_) => CoachLookScreen.of(
                              look: lookOf(draft),
                              her: isHer(draft),
                              title: name.text.trim().isEmpty ? relationWord(l10n, draft) : name.text.trim(),
                              onChanged: (look) => setState(() => draft = draft.copyWith(look: look.encode())),
                            ),
                          )),
                        ),
                        const SizedBox(height: 12),
                        Wrap(spacing: 4, runSpacing: 4, children: [
                          for (final (i, colour) in peopleInks.indexed)
                            Semantics(
                              button: true,
                              selected: inkOf(ref.read(relativesProvider), draft) == colour,
                              label: '${l10n.get('theirColour')} ${i + 1}',
                              child: TapScale(
                                onTap: () => setState(() => draft = draft.copyWith(ink: i)),
                                child: SizedBox.square(
                                  dimension: 38,
                                  child: Center(
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: colour,
                                        shape: BoxShape.circle,
                                        border: inkOf(ref.read(relativesProvider), draft) == colour ? Border.all(color: p.ink, width: 3) : null,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ]),
                      ]),
                    ),
                  ]),
                  const SizedBox(height: 8),
                ],
                TextField(
                  controller: name,
                  focusNode: nameFocus,
                  autofocus: false,
                  onChanged: (_) {
                    if (nameMissing) setState(() => nameMissing = false);
                  },
                  decoration: InputDecoration(
                    labelText: l10n.get('relativeName'),
                    errorText: nameMissing ? l10n.get('relativeNameNeeded', her: isHer(draft)) : null,
                  ),
                ),
                const SizedBox(height: 12),
                Text(l10n.get('relation'), style: ctx.text.titleSmall),
                const SizedBox(height: 6),
                Wrap(spacing: 6, runSpacing: 6, children: [
                  for (final r in relations)
                    ChoiceChip(
                      avatar: EmojiGlyph(r.$2, size: 20),
                      label: Text(l10n.get('rel_${r.$1}')),
                      selected: relation == r.$1,
                      selectedColor: _c.withValues(alpha: 0.18),
                      onSelected: (_) => setState(() {
                        relation = r.$1;
                        // the clothes of the last relation may not fit this one
                        draft = draft.copyWith(relation: relation, look: '', her: relation == 'spouse' ? !ref.read(speaksToHerProvider) : null);
                      }),
                    ),
                ]),
                if (eitherRelations.contains(relation) && relation != 'spouse') ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 6, children: [
                    for (final her in [false, true])
                      ChoiceChip(
                        label: Text(l10n.get(her ? 'isShe' : 'isHe')),
                        selected: draft.her == her,
                        selectedColor: _c.withValues(alpha: 0.18),
                        onSelected: (_) => setState(() => draft = draft.copyWith(her: her, look: '')),
                      ),
                  ]),
                ],
                // where they stand in the family, so the tree can place them
                if (_standings(ref.read(relativesProvider).people, draft, l10n.locale.languageCode) case (final ask, final choices) when choices.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(ask, style: ctx.text.titleSmall),
                  const SizedBox(height: 6),
                  Wrap(spacing: 6, runSpacing: 6, children: [
                    for (final (side, of, word) in choices)
                      ChoiceChip(
                        label: Text(word),
                        selected: draft.side == side && draft.of == of,
                        selectedColor: _c.withValues(alpha: 0.18),
                        onSelected: (on) => setState(() => draft = draft.copyWith(side: on ? side : '', of: on ? of : '')),
                      ),
                  ]),
                ],
                const SizedBox(height: 10),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: passed,
                  activeThumbColor: CategoryColors.prayer,
                  title: InkText('🤍 ${l10n.get('passedAway')}', style: ctx.text.titleSmall),
                  subtitle: Text(l10n.get('passedAwaySub'), style: ctx.text.labelSmall?.copyWith(color: p.muted)),
                  onChanged: (v) => setState(() => passed = v),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _c, padding: const EdgeInsets.symmetric(vertical: 14)),
                  onPressed: () {
                    if (name.text.trim().isEmpty) {
                      HapticFeedback.lightImpact();
                      setState(() => nameMissing = true);
                      nameFocus.requestFocus();
                      return;
                    }
                    final n = ref.read(relativesProvider.notifier);
                    if (existing == null) {
                      n.add(name.text, draft.relation, passedAway: passed, look: draft.look, ink: draft.ink, her: draft.her, side: draft.side, of: draft.of);
                    } else {
                      n.update(draft.copyWith(name: name.text.trim(), relation: relation, passedAway: passed));
                    }
                    Navigator.pop(ctx);
                  },
                  child: Text(l10n.get('save')),
                ),
                if (existing != null)
                  TextButton(
                    onPressed: () {
                      final back = ref.read(relativesProvider.notifier).remove(existing.id);
                      offerUndo(ScaffoldMessenger.of(context), l10n, l10n.fmt('removedNamed', {'what': existing.name}), back);
                      Navigator.pop(ctx);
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
