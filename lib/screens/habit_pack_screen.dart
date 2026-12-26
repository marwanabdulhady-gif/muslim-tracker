import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/habit_pack.dart';
import '../l10n/app_localizations.dart';
import '../providers/app_providers.dart';
import '../providers/companion_provider.dart';
import '../providers/my_habits_provider.dart';
import '../providers/preferences_provider.dart';
import '../theme/app_palette.dart';
import '../widgets/companion/coach_moment.dart';
import '../widgets/habits/my_habits_card.dart' show clockOf, habitsColor;
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/coach_pose.dart' show coachLoop;
import '../widgets/illustrations/coach_scenes.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/journal/cover.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/sky/page_air.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/paper_button.dart';

/// Ready habits to pick from. Only the ticked ones join the day.
class HabitPackScreen extends ConsumerWidget {
  const HabitPackScreen({super.key});

  static Future<void> open(BuildContext context) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const HabitPackScreen()));

  Future<void> _remove(BuildContext context, WidgetRef ref, MyHabit h, String name) async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.fmt('packRemove', {'h': name}, her: ref.read(speaksToHerProvider))),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l10n.get('cancel'))),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l10n.get('delete'))),
        ],
      ),
    );
    if (sure != true) return;
    if (ref.read(habitsProvider).contains(h.id)) ref.read(habitsProvider.notifier).toggle(h.id);
    ref.read(habitPrefsProvider.notifier).remove(h.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final lang = ref.watch(localeProvider).languageCode, her = ref.watch(speaksToHerProvider);
    final on = ref.watch(habitsProvider);
    final all = ref.watch(allHabitsProvider);
    final count = all.where((h) => on.contains(h.id)).length;

    return Scaffold(
      backgroundColor: p.paper,
      body: Airy(child: PaperBackground(
        child: SafeArea(
          child: Column(children: [
            Row(children: [
              const BackButton(),
              Expanded(child: Text(l10n.get('packTitle', her: her), textAlign: TextAlign.center, style: bigTitle(context, size: 24))),
              const SizedBox(width: 48),
            ]),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 18),
                children: [
                  Text(l10n.get('packHint', her: her),
                      textAlign: TextAlign.center, style: context.text.titleMedium?.copyWith(color: p.muted, height: 1.5)),
                  const SizedBox(height: 16),
                  LayoutBuilder(builder: (context, box) {
                    final across = (box.maxWidth / 170).floor().clamp(2, 5);
                    final w = (box.maxWidth - 12.0 * (across - 1)) / across;
                    return Wrap(spacing: 12, runSpacing: 12, children: [
                      for (final (i, h) in all.indexed)
                        SizedBox(
                          width: w,
                          child: Semantics(
                            button: true,
                            checked: on.contains(h.id),
                            child: GestureDetector(
                              onLongPress: h.own ? () => _remove(context, ref, h, h.name.of(lang, her: her)) : null,
                              child: TapScale(
                                onTap: () {
                                  HapticFeedback.selectionClick();
                                  ref.read(habitsProvider.notifier).toggle(h.id);
                                },
                                child: SketchBorder(
                                  color: on.contains(h.id) ? h.color : p.border,
                                  width: on.contains(h.id) ? 2.2 : 1.3,
                                  seed: i + 3,
                                  fill: on.contains(h.id) ? h.color.withValues(alpha: 0.12) : p.card,
                                  padding: const EdgeInsets.fromLTRB(10, 12, 10, 12),
                                  child: Stack(clipBehavior: Clip.none, children: [
                                    SizedBox(
                                      width: double.infinity,
                                      child: Column(children: [
                                        Illustration(painter: h.painter, color: h.color, size: 92, done: on.contains(h.id)),
                                        const SizedBox(height: 8),
                                        Text(h.name.of(lang, her: her),
                                            textAlign: TextAlign.center,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: context.text.titleSmall?.copyWith(color: p.ink, height: 1.2)),
                                        Text(clockOf(context, h.from), style: context.text.labelMedium?.copyWith(color: p.muted)),
                                      ]),
                                    ),
                                    PositionedDirectional(
                                      top: -4,
                                      end: -2,
                                      child: SketchCheckbox(
                                          checked: on.contains(h.id), color: h.color, boxColor: p.ink.withValues(alpha: 0.5), size: 26, seed: i + 5),
                                    ),
                                  ]),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ]);
                  }),
                  const SizedBox(height: 18),
                  Center(child: PaperButton(label: '✏️ ${l10n.get('ownHabit', her: her)}', color: habitsColor, onTap: () => showOwnHabitSheet(context))),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 6, 24, 14),
              child: InkButton(label: count == 0 ? l10n.get('packLater') : l10n.fmt('packDone', {'n': count}), onPressed: () => Navigator.pop(context)),
            ),
          ]),
        ),
      )),
    );
  }
}

/// A habit of the user's own: its name, its drawing, and the coach's move.
Future<void> showOwnHabitSheet(BuildContext context) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: context.palette.paper,
      builder: (_) => const _OwnHabitSheet(),
    );

class _OwnHabitSheet extends ConsumerStatefulWidget {
  const _OwnHabitSheet();

  @override
  ConsumerState<_OwnHabitSheet> createState() => _OwnHabitSheetState();
}

class _OwnHabitSheetState extends ConsumerState<_OwnHabitSheet> {
  final _name = TextEditingController();
  String _icon = 'target';
  var _move = habitMoves.first;
  int _at = 18 * 60;
  bool _missing = false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return setState(() => _missing = true);
    final h = OwnHabit('habit:own_${DateTime.now().microsecondsSinceEpoch}', name, _icon, _move.name);
    ref.read(habitPrefsProvider.notifier)
      ..add(h)
      ..setTime(h.id, _at);
    ref.read(habitsProvider.notifier).toggle(h.id);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final her = ref.watch(speaksToHerProvider), look = ref.watch(coachLookProvider);
    final style = her ? FigureStyle.woman : FigureStyle.man;
    final icons = habitIcons(her: her);

    Widget pick({required bool on, required Color color, required VoidCallback onTap, required Widget child, required int seed}) => Padding(
          padding: const EdgeInsetsDirectional.only(end: 10),
          child: Semantics(
            button: true,
            selected: on,
            child: TapScale(
              onTap: onTap,
              child: SketchBorder(
                color: on ? color : p.border,
                width: on ? 2.4 : 1.2,
                seed: seed,
                fill: on ? color.withValues(alpha: 0.14) : p.card,
                padding: const EdgeInsets.all(6),
                child: child,
              ),
            ),
          ),
        );

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(l10n.get('ownHabit', her: her), style: bigTitle(context, size: 24)),
            TextField(
              controller: _name,
              maxLength: 40,
              onChanged: (_) => _missing ? setState(() => _missing = false) : null,
              decoration: InputDecoration(
                labelText: l10n.get('ownName'),
                hintText: l10n.get('ownNameHint'),
                errorText: _missing ? l10n.get('ownNoName', her: her) : null,
              ),
            ),
            Text(l10n.get('ownIcon'), style: context.text.titleMedium?.copyWith(color: p.ink)),
            const SizedBox(height: 8),
            SizedBox(
              height: 88,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final (i, e) in icons.entries.indexed)
                  pick(
                    on: _icon == e.key,
                    color: e.value.$2,
                    seed: i,
                    onTap: () => setState(() => _icon = e.key),
                    child: Illustration(painter: e.value.$1, color: e.value.$2, size: 70),
                  ),
              ]),
            ),
            const SizedBox(height: 14),
            Text(l10n.get('ownMove', her: her), style: context.text.titleMedium?.copyWith(color: p.ink)),
            const SizedBox(height: 8),
            SizedBox(
              height: 116,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final (i, m) in habitMoves.indexed)
                  pick(
                    on: _move == m,
                    color: habitsColor,
                    seed: i + 20,
                    onTap: () => setState(() => _move = m),
                    child: Illustration(
                        painter: coachScenePainter(CoachScene.hello, style, look, null, m), color: habitsColor, size: 98, smooth: true, period: coachLoop, still: coachStill),
                  ),
              ]),
            ),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(
                onPressed: () async {
                  final t = await showTimePicker(context: context, initialTime: TimeOfDay(hour: _at ~/ 60, minute: _at % 60));
                  if (t != null && mounted) setState(() => _at = t.hour * 60 + t.minute);
                },
                child: Text('⏰ ${l10n.get('ownWhen')} ${clockOf(context, _at)}', style: context.text.titleMedium?.copyWith(color: p.pen)),
              ),
            ),
            const SizedBox(height: 8),
            InkButton(label: l10n.get('ownSave', her: her), onPressed: _save),
          ]),
        ),
      ),
    );
  }
}
