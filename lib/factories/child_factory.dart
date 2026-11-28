import 'package:flutter/material.dart';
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
import '../widgets/illustrations/animated_emoji.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/illustrations/scenes.dart';
import 'section_factory.dart';

/// The children's journal: a sticker book with big tiles, marker colors,
/// a mood picker and a treasure chest that fills with stars.
class ChildFactory implements SectionFactory {
  const ChildFactory();

  @override
  List<SectionDef> sections(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final fard = fardPrayers.where((k) => data.prayerStatus[k]?.fard == true).length;
    final quranDone = [data.quranRead, data.azkar['morning'] == true, data.azkar['evening'] == true].where((e) => e).length;
    final stars = DayScore.of(data, UserRole.child).stars;
    bool t(String k) => data.roleSpecificTasks[k] == true;
    final acts = ['nap', 'food', 'helping'].where(t).length;
    final learn = ['reading', 'homework', 'play'].where(t).length;
    const moods = ['😊', '😐', '😢', '😴'];
    return [
      SectionDef(
        id: 'treasure',
        title: l10n.get('treasureChest'),
        color: const Color(0xFFF59E0B),
        painter: chestPainter,
        progress: (stars / 10).clamp(0.0, 1.0),
        summary: '⭐ $stars ${l10n.get('stars')}',
        wide: true,
        build: (c) => _treasure(c, data, 0),
      ),
      SectionDef(
        id: 'prayer',
        title: l10n.get('prayerZone'),
        color: const Color(0xFF8B5CF6),
        painter: prayerPainter(FigureStyle.kid),
        progress: fard / 5,
        summary: '🕌 $fard / 5',
        build: (c) => _prayers(c, ref, data, 1),
      ),
      SectionDef(
        id: 'quran',
        title: l10n.get('quranZone'),
        color: const Color(0xFF10B981),
        painter: quranPainter,
        progress: quranDone / 3,
        summary: '📖 $quranDone / 3',
        build: (c) => _quran(c, ref, data, 2),
      ),
      SectionDef(
        id: 'activities',
        title: l10n.get('childTasks'),
        color: const Color(0xFFF59E0B),
        painter: targetPainter,
        progress: acts / 3,
        summary: data.mainTask.trim().isEmpty ? '✨ $acts / 3' : '⭐ ${data.mainTask}',
        build: (c) => _activities(c, ref, data, 3),
      ),
      SectionDef(
        id: 'learnPlay',
        title: '${l10n.get('knowledgeZone')} & ${l10n.get('play')}',
        color: const Color(0xFF3B82F6),
        painter: fitnessPainter(FigureStyle.kid),
        progress: learn / 3,
        summary: '🎒 $learn / 3',
        build: (c) => _learnPlay(c, ref, data, 4),
      ),
      SectionDef(
        id: 'mood',
        title: l10n.get('moodToday'),
        color: const Color(0xFFEC4899),
        emoji: moods.contains(data.childMood) ? data.childMood : '😊',
        summary: moods.contains(data.childMood) ? data.childMood : '😊',
        build: (c) => _mood(c, ref, data, 0),
      ),
      SectionDef(
        id: 'water',
        title: l10n.get('waterTracker'),
        color: const Color(0xFF0EA5E9),
        painter: waterDropPainter,
        progress: (data.waterIntake / 8).clamp(0.0, 1.0),
        summary: '💧 ${data.waterIntake} / 8',
        build: (c) => _water(c, ref, data, 1),
      ),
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
      illustration: Illustration(
        painter: prayerPainter(FigureStyle.kid),
        color: const Color(0xFF8B5CF6),
        size: 96,
        done: done == 5,
        period: const Duration(seconds: 9),
      ),
      color: const Color(0xFF8B5CF6),
      progress: done / 5,
      paper: PaperKind.dots,
      child: _grid(
        3,
        items.map((t) {
          final d = data.prayerStatus[t.$1] ?? PrayerDetails();
          return CheckTile(
            art: AnimatedEmoji(t.$2, motion: EmojiMotion.float, size: 32, active: d.fard),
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
      illustration: Illustration(painter: quranPainter, color: c, size: 90, done: done == 3, period: const Duration(seconds: 5)),
      color: c,
      progress: done / 3,
      child: Column(
        children: [
          CheckTile(
            art: AnimatedEmoji('📗', motion: EmojiMotion.wiggle, size: 32, active: data.quranRead),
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
                  art: Illustration(painter: sunrisePainter, color: const Color(0xFFF59E0B), size: 62, done: data.azkar['morning'] ?? false, period: const Duration(seconds: 6)),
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
                  art: Illustration(painter: moonPainter, color: const Color(0xFF6366F1), size: 62, done: data.azkar['evening'] ?? false),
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
    const keys = [
      ('nap', '😴', Color(0xFF8B5CF6), EmojiMotion.sleep),
      ('food', '🍎', Color(0xFFEF4444), EmojiMotion.wiggle),
      ('helping', '🤝', Color(0xFF14B8A6), EmojiMotion.pulse),
    ];

    return SectionCard(
      index: i,
      title: l10n.get('childTasks'),
      illustration: Illustration(painter: targetPainter, color: c, size: 84, done: data.mainTaskCompleted, period: const Duration(milliseconds: 2600)),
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
                art: AnimatedEmoji(t.$2, motion: t.$4, size: 30, active: checked),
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
      ('reading', '📚', Color(0xFF0EA5E9), EmojiMotion.float),
      ('homework', '✏️', Color(0xFF3B82F6), EmojiMotion.write),
      ('play', '⚽', Color(0xFF84CC16), EmojiMotion.bounce),
    ];
    final allDone = keys.every((k) => data.roleSpecificTasks[k.$1] == true);
    return SectionCard(
      index: i,
      title: '${l10n.get('knowledgeZone')} & ${l10n.get('play')}',
      illustration: Illustration(
        painter: fitnessPainter(FigureStyle.kid),
        color: const Color(0xFF3B82F6),
        size: 92,
        done: allDone,
        period: const Duration(seconds: 6),
      ),
      color: const Color(0xFF3B82F6),
      paper: PaperKind.grid,
      child: _grid(
        3,
        keys.map((t) {
          final checked = data.roleSpecificTasks[t.$1] ?? false;
          return CheckTile(
            art: AnimatedEmoji(t.$2, motion: t.$4, size: 30, active: checked),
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
      illustration: AnimatedEmoji(moods.contains(data.childMood) ? data.childMood : '😊', motion: EmojiMotion.bounce, size: 44, active: true),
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
                    scale: sel ? 1.15 : 0.9,
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.elasticOut,
                    child: AnimatedEmoji(m, motion: sel ? EmojiMotion.bounce : EmojiMotion.float, size: 32, active: sel),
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
      illustration: Illustration(painter: chestPainter, color: p.accent, size: 92, done: full, period: const Duration(seconds: 3)),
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
      illustration: Illustration(painter: waterDropPainter, color: const Color(0xFF0EA5E9), size: 64, done: data.waterIntake >= 8, period: const Duration(seconds: 2)),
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
