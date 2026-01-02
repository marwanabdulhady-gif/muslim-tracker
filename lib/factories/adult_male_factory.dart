import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';
import '../l10n/app_localizations.dart';
import '../widgets/common_widgets.dart';
import '../data/quran_data.dart';
import 'section_factory.dart';
import '../screens/analytics_screen.dart';
import '../widgets/prayer_row.dart'; // Import MinimalistPrayerRow
import '../widgets/gamification_display.dart';
import '../data/suggested_tasks.dart';

class AdultMaleFactory implements SectionFactory {
  @override
  Widget buildHeader(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final data = ref.watch(dailyEntryProvider);
    
    // Calculate Daily Progress & Hasanat
    int totalHasanat = 0;
    int completedItems = 0;
    int totalItems = 0;

    // Prayers (7 prayers * 3 states)
    for (final prayer in data.prayerStatus.values) {
      if (prayer.fard) { totalHasanat += 10; completedItems++; }
      if (prayer.sunnahBefore) { totalHasanat += 5; }
      if (prayer.sunnahAfter) { totalHasanat += 5; }
      totalItems++; 
    }
    
    // Quran
    if (data.quranRead) { totalHasanat += 20; completedItems++; }
    if (data.azkar['morning'] == true) { totalHasanat += 10; completedItems++; }
    if (data.azkar['evening'] == true) { totalHasanat += 10; completedItems++; }
    totalItems += 3;

    // Fitness (1 pt per 10 mins)
    totalHasanat += (data.fitnessDuration / 10).floor();
    if (data.fitnessDuration > 0) completedItems++;
    totalItems++;

    // Water (1 pt per glass)
    totalHasanat += data.waterIntake;
    if (data.waterIntake >= 8) completedItems++;
    totalItems++;

    // Tasks
    if (data.mainTaskCompleted) { totalHasanat += 15; completedItems++; }
    if (data.silatRahim) { totalHasanat += 15; completedItems++; }
    totalItems += 2;
    
    // Role Tasks
    for (final completed in data.roleSpecificTasks.values) {
       if (completed) { totalHasanat += 5; completedItems++; }
       totalItems++;
    }

    final double dailyProgress = totalItems > 0 ? completedItems / totalItems : 0.0;
    final dateStr = DateFormat('EEEE, d MMMM', ref.watch(localeProvider).languageCode).format(DateTime.now());

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.blue.shade900,
            Colors.indigo.shade800,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: SafeArea(
        child: Column( // Main Column for Header
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.get('appTitle'),
                        style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        dateStr, // Show Date
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: Colors.white70,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const GamificationDisplay(textColor: Colors.white),
                    ],
                  ),
                ),
                DailyProgressIndicator(
                  progress: dailyProgress,
                  points: totalHasanat,
                  label: l10n.get('goodDeeds'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // Analytics Button
                IconButton(
                  onPressed: () {
                     Navigator.push(context, MaterialPageRoute(builder: (_) => const AnalyticsScreen()));
                  },
                  icon: const Icon(Icons.bar_chart, color: Colors.white),
                  tooltip: 'Analytics',
                ),
                // Calendar Button
                IconButton(
                  icon: const Icon(Icons.calendar_month, color: Colors.white),
                  onPressed: () async {
                     final picked = await showDatePicker(
                       context: context, 
                       firstDate: DateTime(2024), 
                       lastDate: DateTime(2030),
                       initialDate: ref.read(currentDateProvider),
                     );
                     if (picked != null) {
                       ref.read(currentDateProvider.notifier).state = picked;
                     }
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.language, color: Colors.white),
                  onPressed: () => ref.read(localeProvider.notifier).toggleLocale(),
                ),
                PopupMenuButton<UserRole>(
                  icon: const Icon(Icons.person, color: Colors.white),
                  onSelected: (role) => ref.read(userRoleProvider.notifier).setRole(role),
                  itemBuilder: (context) => [
                    PopupMenuItem(value: UserRole.adultMale, child: Text(l10n.get('man'))),
                    PopupMenuItem(value: UserRole.adultFemale, child: Text(l10n.get('woman'))),
                    PopupMenuItem(value: UserRole.child, child: Text(l10n.get('child'))),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget buildQuranZone(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    
    // Calculate Progress
    int completed = 0;
    if (data.quranRead) completed++;
    if (data.azkar['morning'] == true) completed++;
    if (data.azkar['evening'] == true) completed++;
    final double progress = completed / 3.0;

    final availableSurahs = QuranData.getSurahsForJuz(
      data.quranJuz, 
      ref.watch(localeProvider).languageCode
    );

    return ModernZoneCard(
      title: l10n.get('quranZone'),
      icon: Icons.menu_book,
      color: Theme.of(context).colorScheme.primary,
      progress: progress,
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                flex: 2,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<int>(
                      value: data.quranJuz == 0 ? null : data.quranJuz,
                      hint: Text(l10n.get('juz')),
                      isExpanded: true,
                      items: List.generate(30, (index) => index + 1).map((juz) {
                        return DropdownMenuItem(
                          value: juz,
                          child: Text('${l10n.get('juz')} $juz'),
                        );
                      }).toList(),
                      onChanged: (v) {
                         notifier.updateQuranJuz(v ?? 0);
                         // Reset Surah if Juz changes
                         notifier.updateQuranSurah('');
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: availableSurahs.contains(data.quranSurah) ? data.quranSurah : null,
                      hint: Text(data.quranJuz == 0 ? l10n.get('juz') : l10n.get('surahName')),
                      isExpanded: true,
                      items: availableSurahs.map((surah) {
                        return DropdownMenuItem(
                          value: surah,
                          child: Text(surah, overflow: TextOverflow.ellipsis),
                        );
                      }).toList(),
                      onChanged: (v) => notifier.updateQuranSurah(v ?? ''),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Compact Tick Button for Quran Wird
          InkWell(
            onTap: () => notifier.updateQuranRead(!data.quranRead),
            borderRadius: BorderRadius.circular(12),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: data.quranRead ? Theme.of(context).colorScheme.secondary : Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Theme.of(context).colorScheme.secondary),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                   Icon(
                     data.quranRead ? Icons.check_circle : Icons.radio_button_unchecked, 
                     color: data.quranRead ? Colors.white : Theme.of(context).colorScheme.secondary
                   ),
                   const SizedBox(width: 8),
                   Text(
                     l10n.get('quranWord'),
                     style: TextStyle(
                       color: data.quranRead ? Colors.white : Theme.of(context).colorScheme.secondary,
                       fontWeight: FontWeight.bold,
                       fontSize: 16,
                     ),
                   ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
             padding: const EdgeInsets.symmetric(horizontal: 8),
             child: Row(
              children: [
                Text(l10n.get('pagesRead'), style: const TextStyle(fontWeight: FontWeight.bold)),
                Expanded(
                  child: Slider(
                    value: data.quranPages.toDouble(),
                    min: 0,
                    max: 20,
                    divisions: 20,
                    label: '${data.quranPages}',
                    onChanged: (v) => notifier.updateQuranPages(v.toInt()),
                  ),
                ),
                Text('${data.quranPages}', style: Theme.of(context).textTheme.titleMedium),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: InteractiveActionCard(
                  emoji: '🌅',
                  label: l10n.get('morningAzkar'),
                  isChecked: data.azkar['morning'] ?? false,
                  onTap: () => notifier.updateAzkar('morning', !(data.azkar['morning'] ?? false)),
                  color: Colors.orange,
                  isCompact: true,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: InteractiveActionCard(
                  emoji: '🌙',
                  label: l10n.get('eveningAzkar'),
                  isChecked: data.azkar['evening'] ?? false,
                  onTap: () => notifier.updateAzkar('evening', !(data.azkar['evening'] ?? false)),
                  color: Colors.indigo,
                  isCompact: true,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget buildPrayerZone(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);

    final prayers = [
      {'key': 'fajr', 'label': l10n.get('fajr'), 'before': true, 'after': false, 'bCount': 2, 'fCount': 2, 'aCount': null},
      {'key': 'duha', 'label': l10n.get('duha'), 'before': false, 'after': false, 'bCount': null, 'fCount': 2, 'aCount': null},
      {'key': 'dhuhr', 'label': l10n.get('dhuhr'), 'before': true, 'after': true, 'bCount': 4, 'fCount': 4, 'aCount': 2},
      {'key': 'asr', 'label': l10n.get('asr'), 'before': true, 'after': false, 'bCount': 4, 'fCount': 4, 'aCount': null},
      {'key': 'maghrib', 'label': l10n.get('maghrib'), 'before': false, 'after': true, 'bCount': null, 'fCount': 3, 'aCount': 2},
      {'key': 'isha', 'label': l10n.get('isha'), 'before': false, 'after': true, 'bCount': null, 'fCount': 4, 'aCount': 2},
      {'key': 'witr', 'label': l10n.get('witr'), 'before': false, 'after': false, 'bCount': null, 'fCount': 3, 'aCount': null},
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: SectionHeader(title: l10n.get('prayerZone'), icon: Icons.mosque),
              ),
              // Circular Progress with percentage
              Builder(
                builder: (context) {
                  int completed = 0;
                  int total = 0;
                  for (var p in prayers) {
                     final key = p['key'] as String;
                     // Only count Fard prayers (exclude Duha and Witr)
                     if (key != 'duha' && key != 'witr') {
                       total++;
                       if (data.prayerStatus[key]?.fard == true) completed++;
                     }
                  }
                  final progress = total > 0 ? completed / total : 0.0;
                  return SizedBox(
                    width: 45,
                    height: 45,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: progress,
                          backgroundColor: Colors.grey.shade200,
                          color: Colors.blue,
                          strokeWidth: 4,
                        ),
                        Text(
                          '${(progress * 100).toInt()}%',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue,
                          ),
                        ),
                      ],
                    ),
                  );
                }
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...prayers.map((p) {
            final key = p['key'] as String;
            final label = p['label'] as String;
            final showBefore = p['before'] as bool;
            final showAfter = p['after'] as bool;
            final bCount = p['bCount'] as int?;
            final fCount = p['fCount'] as int?;
            final aCount = p['aCount'] as int?;
            final status = data.prayerStatus[key]!;

            return MinimalistPrayerRow(
              label: label,
              sunnahBefore: status.sunnahBefore,
              fard: status.fard, 
              sunnahAfter: status.sunnahAfter,
              showSunnahBefore: showBefore,
              showSunnahAfter: showAfter,
              beforeLabel: l10n.get('sunnahBefore'),
              fardLabel: l10n.get('fard'),
              afterLabel: l10n.get('sunnahAfter'),
              beforeCount: bCount,
              fardCount: fCount,
              afterCount: aCount,
              onSunnahBeforeChanged: (val) => notifier.updatePrayer(key, status.copyWith(sunnahBefore: val)),
              onFardChanged: (val) {
                 notifier.updatePrayer(key, status.copyWith(fard: val, onTime: val));
              }, 
              onSunnahAfterChanged: (val) => notifier.updatePrayer(key, status.copyWith(sunnahAfter: val)),
            );
          }),
        ],
      ),
    );
  }

  @override
  Widget buildKnowledgeZone(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    
    final knowledgeItems = data.roleSpecificTasks.entries
        .where((e) => e.key.startsWith('knowledge_'))
        .toList();

    int completedCount = data.knowledgeCompleted ? 1 : 0;
    completedCount += knowledgeItems.where((e) => e.value).length;
    final totalCount = 1 + knowledgeItems.length;
    final progress = totalCount > 0 ? completedCount / totalCount : 0.0;

    return ModernZoneCard(
      title: l10n.get('knowledgeZone'),
      icon: Icons.school,
      color: Colors.blue,
      progress: progress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Main Book Reading
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: StatefulTextField(
                  key: ValueKey('knowledge_${data.id}'),
                  initialValue: data.knowledgeTask,
                  decoration: InputDecoration(
                    labelText: l10n.get('bookTitle'),
                    prefixIcon: const Icon(Icons.book),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: notifier.updateKnowledgeTask,
                ),
              ),
              const SizedBox(width: 12),
              // Inline completion checkbox
              InkWell(
                onTap: () => notifier.updateKnowledgeCompleted(!data.knowledgeCompleted),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: data.knowledgeCompleted ? Colors.blue : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    data.knowledgeCompleted ? Icons.check_circle : Icons.check_circle_outline,
                    color: data.knowledgeCompleted ? Colors.white : Colors.grey,
                    size: 28,
                  ),
                ),
              ),
            ],
          ),
          
          if (knowledgeItems.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(),
            const Text('More Readings/Notes:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            ...knowledgeItems.map((entry) {
                final displayKey = entry.key.replaceFirst('knowledge_', '');
                return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Checkbox(
                        value: entry.value, 
                        onChanged: (v) => notifier.updateRoleTask(entry.key, v ?? false),
                    ),
                    title: Text(displayKey),
                    trailing: IconButton(
                        icon: const Icon(Icons.delete, size: 20),
                        onPressed: () => notifier.removeRoleTask(entry.key),
                    ),
                );
            }),
          ],

          const SizedBox(height: 12),
          _NewTaskInput(onSubmitted: (text) {
             if (text.isNotEmpty) notifier.updateRoleTask('knowledge_$text', false);
          }),
        ],
      ),
    );
  }

  @override
  Widget buildFitnessZone(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    
    final fitnessItems = data.roleSpecificTasks.entries
        .where((e) => e.key.startsWith('fitness_'))
        .toList();

    int completedCount = (data.fitnessDuration > 0) ? 1 : 0;
    completedCount += fitnessItems.where((e) => e.value).length;
    final totalCount = 1 + fitnessItems.length;
    final progress = totalCount > 0 ? completedCount / totalCount : 0.0;

    final activities = [
      ('running', '🏃', l10n.get('running')),
      ('walking', '🚶', l10n.get('walking')),
      ('cycling', '🚴', l10n.get('cycling')),
      ('gym', '🏋️', l10n.get('gym')),
    ];

    return ModernZoneCard(
      title: l10n.get('fitnessZone'),
      icon: Icons.fitness_center,
      color: Colors.green,
      progress: progress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Activity selector
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: activities.map((activity) {
              final isSelected = data.fitnessActivity == activity.$1;
              return InkWell(
                onTap: () => notifier.updateFitnessActivity(activity.$1),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.green : Colors.green.shade50,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected ? Colors.green : Colors.green.shade200,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(activity.$2, style: const TextStyle(fontSize: 16)),
                      const SizedBox(width: 6),
                      Text(
                        activity.$3,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.green.shade700,
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          
          // Duration slider
          Row(
            children: [
              const Icon(Icons.timer, color: Colors.green),
              const SizedBox(width: 8),
              Expanded(
                child: Slider(
                  value: data.fitnessDuration.toDouble(),
                  min: 0,
                  max: 120,
                  divisions: 24,
                  label: '${data.fitnessDuration} ${l10n.get('minutes')}',
                  activeColor: Colors.green,
                  onChanged: (v) => notifier.updateFitnessDuration(v.toInt()),
                ),
              ),
              Text('${data.fitnessDuration} ${l10n.get('minutes')}', 
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.green)),
            ],
          ),

          if (fitnessItems.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Divider(),
            const Text('Other Activities:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.grey)),
            ...fitnessItems.map((entry) {
                final displayKey = entry.key.replaceFirst('fitness_', '');
                return ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Checkbox(
                        value: entry.value, 
                        onChanged: (v) => notifier.updateRoleTask(entry.key, v ?? false),
                    ),
                    title: Text(displayKey),
                    trailing: IconButton(
                        icon: const Icon(Icons.delete, size: 20),
                        onPressed: () => notifier.removeRoleTask(entry.key),
                    ),
                );
            }),
          ],
            
         const SizedBox(height: 12),
          _NewTaskInput(onSubmitted: (text) {
             if (text.isNotEmpty) notifier.updateRoleTask('fitness_$text', false);
          }),
        ],
      ),
    );
  }

  @override
  Widget buildSelfCareZone(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    
    final progress = data.selfCareProgress / 100.0;

    return ModernZoneCard(
      title: l10n.get('gazeLowering'),
      icon: Icons.visibility_off,
      color: Colors.purple,
      progress: progress,
      child: Column(
        children: [
          // Quran verse
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.purple.shade50,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.purple.shade200),
            ),
            child: const Text(
              'قُل لِّلْمُؤْمِنِينَ يَغُضُّوا مِنْ أَبْصَارِهِمْ وَيَحْفَظُوا فُرُوجَهُمْ ۚ ذَٰلِكَ أَزْكَىٰ لَهُمْ',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                height: 1.8,
                color: Colors.purple,
              ),
            ),
          ),
          const SizedBox(height: 12),
          
          const Text('👁️ → 👀', style: TextStyle(fontSize: 24)),
          Row(
            children: [
              Expanded(
                child: Slider(
                  value: data.selfCareProgress.toDouble(),
                  min: 0,
                  max: 100,
                  divisions: 10,
                  label: '${data.selfCareProgress}%',
                  activeColor: Colors.purple,
                  onChanged: (v) => notifier.updateSelfCareProgress(v.toInt()),
                ),
              ),
              Text('${data.selfCareProgress}%',
                style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.purple)),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget buildTaskZone(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    
    // Calculate progress based on custom tasks + main task
    // Actually "Main Task" string is legacy now for Man? 
    // User wants "Ability to make to do". maybe we keep "Main Task" as the "Focus of the Day" 
    // and ADD the list below? 
    // User said: "add the ability to make to do as well in مهمة اليوم section".
    // So "Main Task" (Focus) + ToDo List.
    
    final excludedKeys = {
      'callParents', 'visitParents', 'duaaParents', 'helpParents', 'remindParents',
      'cleaning', 'cooking', 'laundry', 'childcare', 'groceries', 'organizing',
      'nap', 'food', 'play', 'homework', 'reading', 'helping' // Child keys just in case
    };
    
    final customTasks = data.roleSpecificTasks.entries
        .where((e) => !excludedKeys.contains(e.key))
        .toList();

    int completedCount = data.mainTaskCompleted ? 1 : 0;
    completedCount += customTasks.where((e) => e.value).length;
    final totalCount = 1 + customTasks.length;
    final progress = totalCount > 0 ? completedCount / totalCount : 0.0;

    return ModernZoneCard(
      title: l10n.get('taskZone'),
      icon: Icons.check_box,
      color: Colors.teal,
      progress: progress,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Focus of the Day (Legacy Main Task)
          Row(
            children: [
              Expanded(
                child: StatefulTextField(
                  key: ValueKey('mainTask_${data.id}'),
                  initialValue: data.mainTask,
                  decoration: InputDecoration(
                    labelText: l10n.get('mainTask'), // "Focus" or "Main Task"
                    prefixIcon: const Icon(Icons.star),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: notifier.updateMainTask,
                ),
              ),
              const SizedBox(width: 8),
              // Lightbulb Suggestion
              IconButton(
                icon: const Icon(Icons.lightbulb, color: Colors.amber, size: 30),
                onPressed: () => _showSuggestedTasks(context, ref),
                tooltip: 'Suggested Ideas',
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: () => notifier.updateMainTaskCompleted(!data.mainTaskCompleted),
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: data.mainTaskCompleted ? Colors.teal : Colors.grey.shade200,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    data.mainTaskCompleted ? Icons.check_circle : Icons.check_circle_outline,
                    color: data.mainTaskCompleted ? Colors.white : Colors.grey,
                    size: 28,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          
          SectionHeader(title: l10n.get('toDoList'), icon: Icons.list),
          const SizedBox(height: 8),

          // Custom Tasks List
          if (customTasks.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8.0),
              child: Text(
                'Add tasks for today...', 
                style: TextStyle(color: Colors.grey.shade500, fontStyle: FontStyle.italic),
              ),
            )
          else
            ...customTasks.map((entry) {
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: ListTile(
                  leading: Checkbox(
                    value: entry.value,
                    activeColor: Colors.teal,
                    onChanged: (val) => notifier.updateRoleTask(entry.key, val ?? false),
                  ),
                  title: Text(
                    entry.key,
                    style: TextStyle(
                      decoration: entry.value ? TextDecoration.lineThrough : null,
                      color: entry.value ? Colors.grey : Colors.black87,
                    ),
                  ),
                  trailing: IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.grey),
                    onPressed: () => notifier.removeRoleTask(entry.key),
                  ),
                ),
              );
            }),

          // Add New Task Input
          _NewTaskInput(
            onSubmitted: (text) {
              if (text.isNotEmpty) {
                // If key exists, it might overwrite, but that's fine for now (re-enable).
                notifier.updateRoleTask(text, false); 
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget buildRoleSpecificZone(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    
    final tasks = [
      ('callParents', '📞', l10n.get('callParents')),
      ('visitParents', '🏠', l10n.get('visitParents')),
      ('duaaParents', '🤲', l10n.get('duaaParents')),
      ('helpParents', '🤝', l10n.get('helpParents')),
      ('remindParents', '💭', l10n.get('remindParents')),
    ];
    
    int completed = 0;
    for (var t in tasks) {
      if (data.roleSpecificTasks[t.$1] == true) completed++;
    }
    if (data.silatRahim) completed++;
    final progress = (tasks.length + 1) > 0 ? completed / (tasks.length + 1) : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionHeader(title: l10n.get('parentsCorner'), icon: Icons.family_restroom),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: progress,
            backgroundColor: Colors.grey.shade200,
            valueColor: const AlwaysStoppedAnimation<Color>(Colors.indigo),
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
          ),
          const SizedBox(height: 16),
          const SizedBox(height: 8),
          
          Container(
             decoration: BoxDecoration(
               color: Colors.white,
               borderRadius: BorderRadius.circular(16),
               border: Border.all(color: Colors.grey.shade200),
             ),
             padding: const EdgeInsets.all(16),
             child: Column(
               children: [
                 Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    alignment: WrapAlignment.center,
                    children: tasks.map((task) {
                        final isChecked = data.roleSpecificTasks[task.$1] ?? false;
                        return Column(
                           children: [
                             InkWell(
                               onTap: () => notifier.updateRoleTask(task.$1, !isChecked),
                               borderRadius: BorderRadius.circular(30),
                               child: Container(
                                 width: 50,
                                 height: 50,
                                 alignment: Alignment.center,
                                 decoration: BoxDecoration(
                                    color: isChecked ? Colors.indigo : Colors.grey.shade100,
                                    shape: BoxShape.circle,
                                 ),
                                 child: Text(task.$2, style: const TextStyle(fontSize: 24)),
                               ),
                             ),
                             const SizedBox(height: 4),
                             Text(
                               task.$3, 
                               style: TextStyle(
                                 fontSize: 10, 
                                 fontWeight: isChecked ? FontWeight.bold : FontWeight.normal,
                                 color: isChecked ? Colors.indigo : Colors.grey
                               ),
                             ),
                           ],
                        );
                    }).toList(),
                 ),
                 const SizedBox(height: 16),
                 const Divider(),
                 const SizedBox(height: 16),
                  
                  // Family Ties Minimalist
                  Row(
                    children: [
                      InkWell(
                        onTap: () => notifier.updateSilatRahim(!data.silatRahim),
                        child: Row(
                           children: [
                               Icon(
                                 data.silatRahim ? Icons.check_box : Icons.check_box_outline_blank, 
                                 color: Colors.teal
                               ),
                               const SizedBox(width: 8),
                               Text(l10n.get('silatRahim')),
                           ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: TextField(
                          key: ValueKey('familyTies_${data.id}'),
                          controller: TextEditingController(text: data.familyTiesName)
                              ..selection = TextSelection.fromPosition(TextPosition(offset: (data.familyTiesName).length)),
                          decoration: InputDecoration(
                            hintText: l10n.get('whoDidYouConnect'),
                            isDense: true,
                            contentPadding: const EdgeInsets.all(8),
                            border: const UnderlineInputBorder(),
                          ),
                          onChanged: notifier.updateFamilyTiesName,
                        ),
                      ),
                    ],
                  ),
               ],
             ),
          ),
        ],
      ),
    );
  }



  @override
  Widget buildWaterTracker(BuildContext context, WidgetRef ref, DailyEntry data) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(dailyEntryProvider.notifier);
    
    final progress = (data.waterIntake / 8.0).clamp(0.0, 1.0);

    return ModernZoneCard(
      title: l10n.get('waterTracker'),
      icon: Icons.water_drop,
      color: Colors.blue,
      progress: progress,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: List.generate(8, (index) {
          final filled = index < data.waterIntake;
          return GestureDetector(
            onTap: () => notifier.updateWaterIntake(filled ? index : index + 1),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: filled ? Colors.blue : Colors.blue.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                filled ? Icons.water_drop : Icons.water_drop_outlined,
                size: 24,
                color: filled ? Colors.white : Colors.blue,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
  void _showSuggestedTasks(BuildContext context, WidgetRef ref) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Suggested Ideas', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: SuggestedTasks.maleTasks.map((task) {
                  return ActionChip(
                    label: Text(task),
                    onPressed: () {
                      ref.read(dailyEntryProvider.notifier).updateMainTask(task);
                      Navigator.pop(context);
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _NewTaskInput extends StatefulWidget {
  final ValueChanged<String> onSubmitted;

  const _NewTaskInput({required this.onSubmitted});

  @override
  State<_NewTaskInput> createState() => _NewTaskInputState();
}

class _NewTaskInputState extends State<_NewTaskInput> {
  final _controller = TextEditingController();

  void _submit() {
    if (_controller.text.trim().isNotEmpty) {
      widget.onSubmitted(_controller.text.trim());
      _controller.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 8),
      child: TextField(
        controller: _controller,
        decoration: InputDecoration(
          hintText: 'Add new task...',
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
          suffixIcon: IconButton(
            icon: const Icon(Icons.add_circle, color: Colors.teal),
            onPressed: _submit,
          ),
        ),
        onSubmitted: (_) => _submit(),
      ),
    );
  }
}