import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/quran_data.dart';
import '../data/suggested_tasks.dart';
import '../l10n/app_localizations.dart';
import '../logic/day_score.dart';
import '../models/daily_entry.dart';
import '../providers/app_providers.dart';
import '../providers/preferences_provider.dart';
import '../theme/app_palette.dart';
import '../theme/app_tokens.dart';
import '../widgets/dashboard/prayer_widgets.dart';
import '../widgets/journal/decor.dart';
import '../widgets/journal/paper.dart';
import '../widgets/journal/sketch.dart';
import '../widgets/stateful_text_field.dart';
import '../widgets/ui/cards.dart';
import '../widgets/ui/inputs.dart';
import '../widgets/ui/motion.dart';
import '../widgets/ui/water_glass.dart';
import '../widgets/illustrations/animated_emoji.dart';
import '../widgets/illustrations/base.dart';
import '../widgets/illustrations/figures.dart';
import '../widgets/illustrations/scenes.dart';
import 'section_factory.dart';

const _parentsKeys = ['callParents', 'visitParents', 'duaaParents', 'helpParents', 'remindParents'];

/// Journal page sections for adults. One implementation for men and women;
/// [female] switches the few parts that differ (household notes, hijab check,
/// how suggestions are added, ink colors).
class AdultFactory implements SectionFactory {
  final bool female;
  const AdultFactory({required this.female});

  @override
  List<Widget> buildSections(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final habits = ref.watch(habitsProvider);
    bool on(String h) => habits.contains(h);
    const gap = SizedBox(height: 26);

    // Each group shows only the habits the user chose; empty groups disappear.
    final worship = <Widget>[
      const NextPrayerCard(),
      if (on(Habit.quran)) _quran(context, ref, data, 0),
      _prayers(context, ref, data, 1),
    ];
    final daily = <Widget>[
      if (on(Habit.tasks)) _tasks(context, ref, data, 2),
      if (female && on(Habit.household)) _household(context, ref, data, 3),
    ];
    final family = <Widget>[
      if (on(Habit.parents)) _parents(context, ref, data, 4),
    ];
    final growth = <Widget>[
      if (on(Habit.knowledge)) _knowledge(context, ref, data, 0),
      if (on(Habit.fitness)) _fitness(context, ref, data, 1),
      if (on(Habit.selfCare)) _selfCare(context, ref, data, 2),
      if (on(Habit.water)) _water(context, ref, data, 3),
    ];

    List<Widget> group(String title, List<Widget> items) => items.isEmpty
        ? const []
        : [
            GroupLabel(title),
            for (var i = 0; i < items.length; i++) ...[if (i > 0) gap, items[i]],
          ];

    return [
      ...group(l10n.get('worship'), worship),
      ...group(l10n.get('dailyLife'), daily),
      ...group(l10n.get('family'), family),
      ...group(l10n.get('growth'), growth),
    ];
  }

  // ---------------------------------------------------------------- Quran

  Widget _quran(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final lang = ref.watch(localeProvider).languageCode;
    final done = [data.quranRead, data.azkar['morning'] == true, data.azkar['evening'] == true].where((e) => e).length;
    final surahs = QuranData.getSurahsForJuz(data.quranJuz, lang);
    const c = CategoryColors.quran;

    return SectionCard(
      index: i,
      title: l10n.get('quranZone'),
      illustration: Illustration(painter: quranPainter, color: c, done: done == 3, period: const Duration(seconds: 5)),
      color: c,
      progress: done / 3,
      paper: PaperKind.ruled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: PickerField(
                  label: l10n.get('juz'),
                  value: data.quranJuz == 0 ? null : '${data.quranJuz}',
                  icon: Icons.bookmark_border_rounded,
                  onTap: () async {
                    final juz = await showPickerSheet<int>(
                      context: context,
                      title: l10n.get('selectJuz'),
                      items: List.generate(30, (i) => i + 1),
                      labelOf: (j) => '$j',
                      selected: data.quranJuz == 0 ? null : data.quranJuz,
                    );
                    if (juz != null) {
                      notifier.updateQuranJuz(juz);
                      notifier.updateQuranSurah('');
                    }
                  },
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 3,
                child: PickerField(
                  label: l10n.get('surahName'),
                  value: data.quranSurah.isEmpty ? null : data.quranSurah,
                  icon: Icons.menu_book_rounded,
                  onTap: () async {
                    if (surahs.isEmpty) {
                      ScaffoldMessenger.of(context)
                          .showSnackBar(SnackBar(content: Text(l10n.get('chooseJuzFirst'))));
                      return;
                    }
                    final s = await showPickerSheet<String>(
                      context: context,
                      title: l10n.get('selectSurah'),
                      items: surahs,
                      labelOf: (s) => s,
                      selected: data.quranSurah,
                      columns: 2,
                    );
                    if (s != null) notifier.updateQuranSurah(s);
                  },
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          CheckRow(
            label: l10n.get('quranWord'),
            color: c,
            checked: data.quranRead,
            onTap: () => notifier.updateQuranRead(!data.quranRead),
          ),
          Row(
            children: [
              Expanded(
                child: Text(l10n.get('pagesRead'), style: context.text.titleMedium),
              ),
              NumberStepper(
                value: data.quranPages,
                max: 604,
                color: c,
                unit: l10n.get('pages'),
                onChanged: notifier.updateQuranPages,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: CheckTile(
                  art: Illustration(
                    painter: sunrisePainter,
                    color: CategoryColors.morning,
                    size: 62,
                    done: data.azkar['morning'] ?? false,
                    period: const Duration(seconds: 6),
                  ),
                  label: l10n.get('morningAzkar'),
                  color: CategoryColors.morning,
                  checked: data.azkar['morning'] ?? false,
                  seed: 1,
                  onTap: () => notifier.updateAzkar('morning', !(data.azkar['morning'] ?? false)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: CheckTile(
                  art: Illustration(
                    painter: moonPainter,
                    color: CategoryColors.evening,
                    size: 62,
                    done: data.azkar['evening'] ?? false,
                  ),
                  label: l10n.get('eveningAzkar'),
                  color: CategoryColors.evening,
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

  // -------------------------------------------------------------- Prayers

  Widget _prayers(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final c = context.palette.pen;
    return SectionCard(
      index: i,
      title: l10n.get('prayerZone'),
      illustration: Illustration(
        painter: prayerPainter(female ? FigureStyle.woman : FigureStyle.man),
        color: c,
        size: 92,
        done: fardProgress(data) >= 1,
        period: const Duration(seconds: 10),
      ),
      color: c,
      progress: fardProgress(data),
      subtitle: '${fardPrayers.where((k) => data.prayerStatus[k]?.fard == true).length} / 5 ${l10n.get('fard')}',
      child: PrayerTimeline(color: c),
    );
  }

  // ---------------------------------------------------------------- Tasks

  Widget _tasks(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = CategoryColors.tasks;

    final custom = data.roleSpecificTasks.entries
        .where((e) =>
            !householdKeys.contains(e.key) &&
            !kidActivityKeys.contains(e.key) &&
            !_parentsKeys.contains(e.key) &&
            !e.key.startsWith('knowledge_') &&
            !e.key.startsWith('fitness_') &&
            e.key != 'usefulVideo')
        .toList();
    final done = (data.mainTaskCompleted ? 1 : 0) + custom.where((e) => e.value).length;
    final total = 1 + custom.length;

    return SectionCard(
      index: i,
      title: l10n.get('taskZone'),
      illustration: Illustration(painter: targetPainter, color: c, done: data.mainTaskCompleted, period: const Duration(milliseconds: 2600)),
      color: c,
      progress: done / total,
      paper: PaperKind.dots,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Focus of the day on a sticky note.
          StickyNote(
            angle: 0.012,
            color: const Color(0xFFFFF0A6),
            child: Row(
              children: [
                TapScale(
                  onTap: () => notifier.updateMainTaskCompleted(!data.mainTaskCompleted),
                  child: SketchCheckbox(
                    checked: data.mainTaskCompleted,
                    color: c,
                    boxColor: const Color(0xFF5A4D2A),
                    size: 32,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: StatefulTextField(
                    key: ValueKey('mainTask_${data.id}'),
                    initialValue: data.mainTask,
                    style: context.text.titleMedium?.copyWith(color: const Color(0xFF2E2614)),
                    decoration: InputDecoration(
                      labelText: '★ ${l10n.get('focusOfDay')}',
                      labelStyle: context.text.titleMedium?.copyWith(color: const Color(0xFF7A6A3A)),
                      enabledBorder: const UnderlineInputBorder(borderSide: BorderSide(color: Color(0x553B3320))),
                    ),
                    onChanged: notifier.updateMainTask,
                  ),
                ),
                IconButton(
                  tooltip: l10n.get('suggestedIdeas'),
                  icon: const Text('💡', style: TextStyle(fontSize: 22)),
                  onPressed: () => _suggestions(context, ref),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text('${l10n.get('toDoList')}:', style: context.text.titleLarge),
          const SizedBox(height: 4),
          if (custom.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(l10n.get('noTasksYet'),
                  style: context.text.bodyMedium?.copyWith(color: context.palette.muted)),
            )
          else
            ...custom.map((e) => TodoTile(
                  label: e.key,
                  done: e.value,
                  color: c,
                  onToggle: () => notifier.updateRoleTask(e.key, !e.value),
                  onDelete: () => notifier.removeRoleTask(e.key),
                )),
          const SizedBox(height: 6),
          AddItemField(
            hint: l10n.get('addNew'),
            color: c,
            onSubmitted: (t) => notifier.updateRoleTask(t, false),
          ),
        ],
      ),
    );
  }

  void _suggestions(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final list = female ? SuggestedTasks.femaleTasks : SuggestedTasks.maleTasks;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.7),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            children: [
              Text('💡 ${l10n.get('suggestedIdeas')}', style: context.text.headlineSmall),
              const SizedBox(height: 8),
              ...list.map((t) => TapScale(
                    onTap: () {
                      // Men set it as the focus; women add it to the list (original behaviour).
                      female ? notifier.updateRoleTask(t, false) : notifier.updateMainTask(t);
                      Navigator.pop(context);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      decoration: BoxDecoration(border: Border(bottom: BorderSide(color: context.palette.ruled))),
                      child: Row(
                        children: [
                          Text('•  ', style: TextStyle(color: context.palette.pen, fontSize: 20)),
                          Expanded(child: Text(t, style: context.text.titleMedium)),
                        ],
                      ),
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ Household

  Widget _household(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = CategoryColors.household;
    const emojis = {
      'cleaning': ('🧹', EmojiMotion.wiggle),
      'cooking': ('🍳', EmojiMotion.steam),
      'laundry': ('👗', EmojiMotion.float),
      'childcare': ('👶', EmojiMotion.pulse),
      'groceries': ('🛒', EmojiMotion.bounce),
      'organizing': ('📦', EmojiMotion.wiggle),
    };
    final done = householdKeys.where((k) => data.roleSpecificTasks[k] == true).length;

    return SectionCard(
      index: i,
      title: l10n.get('household'),
      illustration: Illustration(painter: broomPainter, color: c, done: done == householdKeys.length, period: const Duration(seconds: 2)),
      color: c,
      progress: done / householdKeys.length,
      child: _grid(
        3,
        householdKeys.map((k) {
          final checked = data.roleSpecificTasks[k] ?? false;
          return CheckTile(
            art: AnimatedEmoji(emojis[k]!.$1, motion: emojis[k]!.$2, active: checked),
            label: l10n.get(k),
            color: c,
            checked: checked,
            seed: k.length,
            onTap: () => notifier.updateRoleTask(k, !checked),
          );
        }).toList(),
      ),
    );
  }

  // -------------------------------------------------------------- Parents

  Widget _parents(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = CategoryColors.family;
    const items = [
      ('callParents', phonePainter),
      ('visitParents', housePainter),
      ('duaaParents', duaaPainter),
      ('helpParents', bagPainter),
      ('remindParents', remindPainter),
    ];
    var done = items.where((t) => data.roleSpecificTasks[t.$1] == true).length;
    if (data.silatRahim) done++;

    return SectionCard(
      index: i,
      title: l10n.get('parentsCorner'),
      illustration: Illustration(painter: familyPainter, color: c, done: done == items.length + 1, period: const Duration(seconds: 3)),
      color: c,
      progress: done / (items.length + 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _grid(
            3,
            items.map((t) {
              final checked = data.roleSpecificTasks[t.$1] ?? false;
              return CheckTile(
                art: Illustration(painter: t.$2, color: c, size: 52, done: checked, period: const Duration(seconds: 3)),
                label: l10n.get(t.$1),
                color: c,
                checked: checked,
                seed: t.$1.length,
                onTap: () => notifier.updateRoleTask(t.$1, !checked),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          CheckRow(
            emoji: '💞',
            label: l10n.get('silatRahim'),
            color: c,
            checked: data.silatRahim,
            onTap: () => notifier.updateSilatRahim(!data.silatRahim),
          ),
          StatefulTextField(
            key: ValueKey('familyTies_${data.id}'),
            initialValue: data.familyTiesName,
            decoration: InputDecoration(hintText: '✎ ${l10n.get('whoDidYouConnect')}'),
            onChanged: notifier.updateFamilyTiesName,
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Knowledge

  Widget _knowledge(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    const c = CategoryColors.knowledge;
    final extra = data.roleSpecificTasks.entries.where((e) => e.key.startsWith('knowledge_')).toList();
    final video = data.roleSpecificTasks['usefulVideo'] ?? false;
    final done = (data.knowledgeCompleted ? 1 : 0) + (video ? 1 : 0) + extra.where((e) => e.value).length;
    final total = 2 + extra.length;

    return SectionCard(
      index: i,
      title: l10n.get('knowledgeZone'),
      illustration: Illustration(painter: knowledgePainter, color: c, done: done == total, period: const Duration(seconds: 6)),
      color: c,
      progress: done / total,
      paper: PaperKind.ruled,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Illustration(painter: bookPainter, color: c, size: 52, done: data.knowledgeCompleted, period: const Duration(seconds: 3)),
              const SizedBox(width: 6),
              TapScale(
                onTap: () => notifier.updateKnowledgeCompleted(!data.knowledgeCompleted),
                child: SketchCheckbox(
                  checked: data.knowledgeCompleted,
                  color: c,
                  boxColor: context.palette.ink.withValues(alpha: 0.7),
                  size: 30,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: StatefulTextField(
                  key: ValueKey('knowledge_${data.id}'),
                  initialValue: data.knowledgeTask,
                  decoration: InputDecoration(labelText: '📚 ${l10n.get('bookTitle')}'),
                  onChanged: notifier.updateKnowledgeTask,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Illustration(painter: videoPainter, color: c, size: 52, done: video, period: const Duration(seconds: 3)),
              const SizedBox(width: 6),
              Expanded(
                child: CheckRow(
                  label: l10n.get('usefulVideo'),
                  color: c,
                  checked: video,
                  onTap: () => notifier.updateRoleTask('usefulVideo', !video),
                ),
              ),
            ],
          ),
          if (extra.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text('${l10n.get('moreReadings')}:', style: context.text.titleMedium),
            ...extra.map((e) => TodoTile(
                  label: e.key.replaceFirst('knowledge_', ''),
                  done: e.value,
                  color: c,
                  onToggle: () => notifier.updateRoleTask(e.key, !e.value),
                  onDelete: () => notifier.removeRoleTask(e.key),
                )),
          ],
          const SizedBox(height: 8),
          AddItemField(
            hint: l10n.get('addNew'),
            color: c,
            onSubmitted: (t) => notifier.updateRoleTask('knowledge_$t', false),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- Fitness

  Widget _fitness(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final p = context.palette;
    final c = female ? CategoryColors.tasks : CategoryColors.fitness;
    final extra = data.roleSpecificTasks.entries.where((e) => e.key.startsWith('fitness_')).toList();
    final done = (data.fitnessDuration > 0 ? 1 : 0) + extra.where((e) => e.value).length;
    final activities = [
      ('running', '🏃'),
      ('walking', '🚶'),
      ('cycling', '🚴'),
      ('gym', '🏋️'),
    ];

    return SectionCard(
      index: i,
      title: l10n.get('fitnessZone'),
      illustration: Illustration(
        painter: fitnessPainter(female ? FigureStyle.woman : FigureStyle.man),
        color: c,
        size: 92,
        done: data.fitnessDuration >= 30,
        period: const Duration(seconds: 7),
      ),
      color: c,
      progress: done / (1 + extra.length),
      paper: PaperKind.grid,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: activities.map((a) {
              final sel = data.fitnessActivity == a.$1;
              return TapScale(
                onTap: () => notifier.updateFitnessActivity(a.$1),
                child: Transform.rotate(
                  angle: sel ? -0.03 : 0,
                  child: SketchBorder(
                    color: sel ? c : p.border,
                    width: sel ? 2 : 1.2,
                    seed: a.$1.length,
                    fill: sel ? c.withValues(alpha: 0.15) : null,
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    child: Text('${a.$2} ${l10n.get(a.$1)}',
                        style: context.text.titleSmall?.copyWith(color: sel ? c : p.ink)),
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text('⏱', style: TextStyle(fontSize: 18, color: c)),
              Expanded(
                child: Slider(
                  value: data.fitnessDuration.toDouble().clamp(0, 120),
                  max: 120,
                  divisions: 24,
                  activeColor: c,
                  label: '${data.fitnessDuration} ${l10n.get('minutes')}',
                  onChanged: (v) => notifier.updateFitnessDuration(v.toInt()),
                ),
              ),
              Text('${data.fitnessDuration} ${l10n.get('minutes')}',
                  style: context.text.titleMedium?.copyWith(color: c)),
            ],
          ),
          if (extra.isNotEmpty) ...[
            Text('${l10n.get('otherActivities')}:', style: context.text.titleMedium),
            ...extra.map((e) => TodoTile(
                  label: e.key.replaceFirst('fitness_', ''),
                  done: e.value,
                  color: c,
                  onToggle: () => notifier.updateRoleTask(e.key, !e.value),
                  onDelete: () => notifier.removeRoleTask(e.key),
                )),
          ],
          const SizedBox(height: 6),
          AddItemField(
            hint: l10n.get('addNew'),
            color: c,
            onSubmitted: (t) => notifier.updateRoleTask('fitness_$t', false),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------ Self care

  Widget _selfCare(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final c = female ? CategoryColors.hijab : CategoryColors.selfCare;

    return SectionCard(
      index: i,
      title: female ? l10n.get('hijabProgress') : l10n.get('gazeLowering'),
      illustration: Illustration(
        painter: female ? hijabPainter : eyePainter,
        color: c,
        size: 88,
        done: data.selfCareProgress >= 100,
        period: const Duration(seconds: 4),
      ),
      color: c,
      progress: data.selfCareProgress / 100,
      child: Column(
        children: [
          if (!female)
            // The verse copied out like a quote in the journal.
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                '﴿ قُل لِّلْمُؤْمِنِينَ يَغُضُّوا مِنْ أَبْصَارِهِمْ وَيَحْفَظُوا فُرُوجَهُمْ ۚ ذَٰلِكَ أَزْكَىٰ لَهُمْ ﴾',
                textAlign: TextAlign.center,
                textDirection: TextDirection.rtl,
                style: context.text.titleLarge?.copyWith(color: c, height: 1.8),
              ),
            ),
          StarRating(
            value: (data.selfCareProgress / 20).round(),
            color: c,
            onChanged: (n) => notifier.updateSelfCareProgress(n * 20),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------- Water

  Widget _water(BuildContext context, WidgetRef ref, DailyEntry data, int i) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    final p = context.palette;
    const c = CategoryColors.water;

    return SectionCard(
      index: i,
      title: l10n.get('waterTracker'),
      illustration: Illustration(
        painter: waterDropPainter,
        color: c,
        size: 64,
        done: data.waterIntake >= 8,
        period: const Duration(seconds: 2),
      ),
      color: c,
      progress: (data.waterIntake / 8).clamp(0.0, 1.0),
      child: Row(
        children: [
          Polaroid(
            angle: -0.05,
            tape: p.tapes[1],
            caption: '${data.waterIntake}/8',
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 6),
              child: WaterGlass(level: data.waterIntake / 8, width: 58, height: 78),
            ),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List.generate(8, (idx) {
                final filled = idx < data.waterIntake;
                return TapScale(
                  onTap: () => notifier.updateWaterIntake(filled ? idx : idx + 1),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SketchCheckbox(
                        checked: filled,
                        color: c,
                        boxColor: p.ink.withValues(alpha: 0.5),
                        size: 32,
                        seed: idx + 20,
                      ),
                      Text('${idx + 1}', style: context.text.labelSmall?.copyWith(color: p.muted, height: 1)),
                    ],
                  ),
                );
              }),
            ),
          ),
        ],
      ),
    );
  }

  // -------------------------------------------------------------- helpers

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

/// Five stars (like "Hijab progress" in the printed journal); each star = 20%.
class StarRating extends StatelessWidget {
  final int value;
  final Color color;
  final ValueChanged<int> onChanged;
  const StarRating({super.key, required this.value, required this.color, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: List.generate(5, (i) {
        final on = i < value;
        return TapScale(
          onTap: () => onChanged(value == i + 1 ? i : i + 1),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: on ? 1 : 0),
            duration: Duration(milliseconds: 500 + i * 60),
            curve: Curves.elasticOut,
            builder: (context, v, _) => Transform.rotate(
              angle: (1 - v.clamp(0.0, 1.0)) * (on ? 1.2 : 0),
              child: Transform.scale(
                scale: 0.9 + 0.3 * v.clamp(0.0, 1.3),
                child: Icon(
                  on ? Icons.star_rounded : Icons.star_outline_rounded,
                  size: 40,
                  color: on ? color : p.ink.withValues(alpha: 0.45),
                ),
              ),
            ),
          ),
        );
      }),
    );
  }
}
