import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/suggested_tasks.dart';
import '../l10n/app_localizations.dart';
import '../logic/day_score.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../theme/app_palette.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/stateful_text_field.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/water_glass.dart';
import 'section_factory.dart';

/// The children's journal: a sticker book with big tiles, marker colors,
/// a mood picker and a treasure chest that fills with stars.
class ChildFactory implements SectionFactory {
  const ChildFactory();

  @override
  List<Widget> buildSections(BuildContext context, WidgetRef ref, DailyEntry data) {
    return [
      const SizedBox(height: 10),
      _treasure(context, data, 0),
      const SizedBox(height: 26),
      _prayers(context, ref, data, 1),
      const SizedBox(height: 26),
      _quran(context, ref, data, 2),
      const SizedBox(height: 26),
      _activities(context, ref, data, 3),
      const SizedBox(height: 26),
      _learnPlay(context, ref, data, 4),
      const SizedBox(height: 26),
      _mood(context, ref, data, 0),
      const SizedBox(height: 26),
      _water(context, ref, data, 1),
    ];
  }

  Widget _prayers(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const items = [
      ('fajr', '🌄', Color(0xFFF59E0B)),
      ('dhuhr', '☀️', Color(0xFFEAB308)),
      ('asr', '⛅', Color(0xFF06B6D4)),
      ('maghrib', '🌇', Color(0xFFF97316)),
      ('isha', '🌙', Color(0xFF6366F1)),
    ];
    final done = fardPrayers.where((k) => data.prayerStatus[k]?.fard == true).length;

    return SectionCard(
      index: i,
      title: l10n.get('prayerZone'),
      emoji: '🕌',
      color: const Color(0xFF8B5CF6),
      progress: done / 5,
      paper: PaperKind.dots,
      child: _grid(
        3,
        items.map((t) {
          final d = data.prayerStatus[t.$1] ?? PrayerDetails();
          return CheckTile(
            emoji: t.$2,
            label: l10n.get(t.$1),
            color: t.$3,
            checked: d.fard,
            large: true,
            seed: t.$1.length,
            onTap: () {
              notifier.updatePrayer(t.$1, d.copyWith(fard: !d.fard));
              if (!d.fard && done == 4) Celebration.burst(context, count: 90);
            },
          );
        }).toList(),
      ),
    );
  }

  Widget _quran(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final done = [data.quranRead, data.azkar['morning'] == true, data.azkar['evening'] == true].where((e) => e).length;
    const c = Color(0xFF10B981);

    return SectionCard(
      index: i,
      title: l10n.get('quranZone'),
      emoji: '📖',
      color: c,
      progress: done / 3,
      child: Column(
        children: [
          CheckTile(
            emoji: '📗',
            label: l10n.get('quranWord'),
            color: c,
            checked: data.quranRead,
            large: true,
            onTap: () => notifier.updateQuranRead(!data.quranRead),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: CheckTile(
                  emoji: '🌅',
                  label: l10n.get('morningAzkar'),
                  color: const Color(0xFFF59E0B),
                  checked: data.azkar['morning'] ?? false,
                  seed: 1,
                  onTap: () => notifier.updateAzkar('morning', !(data.azkar['morning'] ?? false)),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: CheckTile(
                  emoji: '🌙',
                  label: l10n.get('eveningAzkar'),
                  color: const Color(0xFF6366F1),
                  checked: data.azkar['evening'] ?? false,
                  seed: 2,
                  onTap: () => notifier.updateAzkar('evening', !(data.azkar['evening'] ?? false)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _activities(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = Color(0xFFF59E0B);
    const keys = [('nap', '😴', Color(0xFF8B5CF6)), ('food', '🍎', Color(0xFFEF4444)), ('helping', '🤝', Color(0xFF14B8A6))];

    return SectionCard(
      index: i,
      title: l10n.get('childTasks'),
      emoji: '✨',
      color: c,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          StickyNote(
            angle: -0.015,
            child: Row(
              children: [
                const Text('⭐', style: TextStyle(fontSize: 22)),
                const SizedBox(width: 8),
                Expanded(
                  child: StatefulTextField(
                    key: ValueKey('mainTask_${data.id}'),
                    initialValue: data.mainTask,
                    style: context.text.titleMedium?.copyWith(color: const Color(0xFF2E2614)),
                    decoration: InputDecoration(
                      labelText: l10n.get('mainTask'),
                      labelStyle: context.text.titleMedium?.copyWith(color: const Color(0xFF7A6A3A)),
                      enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0x553B3320))),
                    ),
                    onChanged: notifier.updateMainTask,
                  ),
                ),
                IconButton(
                  icon: const Text('💡', style: TextStyle(fontSize: 22)),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    builder: (context) => ListView(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      children: SuggestedTasks.childTasks
                          .map((t) => ListTile(
                                leading: const Text('⭐'),
                                title: Text(t, style: context.text.titleMedium),
                                onTap: () {
                                  notifier.updateMainTask(t);
                                  Navigator.pop(context);
                                },
                              ))
                          .toList(),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _grid(
            3,
            keys.map((t) {
              final checked = data.roleSpecificTasks[t.$1] ?? false;
              return CheckTile(
                emoji: t.$2,
                label: l10n.get(t.$1),
                color: t.$3,
                checked: checked,
                seed: t.$1.length,
                onTap: () => notifier.updateRoleTask(t.$1, !checked),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _learnPlay(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const keys = [
      ('reading', '📚', Color(0xFF0EA5E9)),
      ('homework', '✏️', Color(0xFF3B82F6)),
      ('play', '⚽', Color(0xFF84CC16)),
    ];
    return SectionCard(
      index: i,
      title: '${l10n.get('knowledgeZone')} & ${l10n.get('play')}',
      emoji: '🎒',
      color: const Color(0xFF3B82F6),
      paper: PaperKind.grid,
      child: _grid(
        3,
        keys.map((t) {
          final checked = data.roleSpecificTasks[t.$1] ?? false;
          return CheckTile(
            emoji: t.$2,
            label: l10n.get(t.$1),
            color: t.$3,
            checked: checked,
            seed: t.$1.length,
            onTap: () => notifier.updateRoleTask(t.$1, !checked),
          );
        }).toList(),
      ),
    );
  }

  Widget _mood(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const moods = ['😊', '😐', '😢', '😴'];
    const c = Color(0xFFEC4899);
    return SectionCard(
      index: i,
      title: l10n.get('moodToday'),
      emoji: '💭',
      color: c,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: moods.map((m) {
          final sel = data.childMood == m;
          return TapScale(
            onTap: () => notifier.updateChildMood(m),
            child: SizedBox(
              width: 64,
              height: 64,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // circled in pen when chosen
                  SketchRing(progress: sel ? 1 : 0, size: 64, stroke: 3, color: c, track: Colors.transparent, seed: m.codeUnitAt(0)),
                  AnimatedScale(
                    scale: sel ? 1.2 : 0.95,
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.elasticOut,
                    child: Text(m, style: const TextStyle(fontSize: 36)),
                  ),
                ],
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _treasure(BuildContext context, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final p = context.palette;
    final stars = DayScore.of(data, UserRole.child).stars;
    final full = stars >= 10;

    return SectionCard(
      index: i,
      title: l10n.get('treasureChest'),
      emoji: '🎁',
      color: p.accent,
      tint: const Color(0xFFFFF8E1),
      child: Column(
        children: [
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 2,
            children: List.generate(10, (idx) {
              final on = idx < stars;
              return AnimatedSwitcher(
                duration: const Duration(milliseconds: 450),
                transitionBuilder: (c, a) => ScaleTransition(
                  scale: CurvedAnimation(parent: a, curve: Curves.elasticOut),
                  child: c,
                ),
                child: Text(
                  on ? '⭐' : '☆',
                  key: ValueKey(on),
                  style: TextStyle(fontSize: 28, color: on ? null : p.border),
                ),
              );
            }),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(full ? '🏆' : '🧰', style: const TextStyle(fontSize: 56))
                  .animate(key: ValueKey(full), onPlay: (c) => full ? c.repeat(reverse: true) : null)
                  .shake(hz: full ? 3 : 0, rotation: 0.05, duration: 900.ms),
              const SizedBox(width: 12),
              Text('$stars ${l10n.get('stars')}', style: context.text.displaySmall?.copyWith(color: p.accent)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _water(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final p = context.palette;
    return SectionCard(
      index: i,
      title: l10n.get('waterTracker'),
      emoji: '💧',
      color: const Color(0xFF0EA5E9),
      progress: (data.waterIntake / 8).clamp(0.0, 1.0),
      child: Row(
        children: [
          Polaroid(
            tape: p.tapes[1],
            caption: '${data.waterIntake}/8',
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: WaterGlass(level: data.waterIntake / 8, width: 58, height: 78),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: List.generate(8, (idx) {
                final filled = idx < data.waterIntake;
                return TapScale(
                  onTap: () => notifier.updateWaterIntake(filled ? idx : idx + 1),
                  child: AnimatedScale(
                    scale: filled ? 1.1 : 0.9,
                    duration: const Duration(milliseconds: 400),
                    curve: Curves.elasticOut,
                    child: Opacity(
                      opacity: filled ? 1 : 0.35,
                      child: const Text('💧', style: TextStyle(fontSize: 30)),
                    ),
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  static Widget _grid(int columns, List<Widget> children) {
    return LayoutBuilder(builder: (context, c) {
      const gap = 10.0;
      final w = (c.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: children.map((ch) => SizedBox(width: w, child: ch)).toList(),
      );
    });
  }
}
