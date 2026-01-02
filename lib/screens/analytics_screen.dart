import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/intl.dart';
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import '../providers/app_providers.dart';


class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userRole = ref.watch(userRoleProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Analytics'),
      ),
      body: ValueListenableBuilder(
        valueListenable: Hive.box<DailyEntry>('daily_entries').listenable(),
        builder: (context, Box<DailyEntry> box, _) {
          final allEntries = box.values.toList();
          
          // Filter by Role
          final history = allEntries.where((e) {
            final parts = e.id.split('_');
            // Legacy Format: yyyy-MM-dd (Assume AdultMale)
            if (parts.length == 1) return userRole == UserRole.adultMale;
            
            // Format: yyyy-MM-dd_role OR yyyy-MM-dd_role_userId
            if (parts.length >= 2) {
               return parts[1] == userRole.name;
            }
            return false;
          }).toList();

          // Sort by date descending
          history.sort((a, b) => b.id.compareTo(a.id));

          if (history.isEmpty) {
            return const Center(child: Text('No data available'));
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _buildChartCard(context, history, userRole),
              const SizedBox(height: 16),
              const Text(
                'History',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...history.map((entry) => _buildHistoryItem(context, entry, userRole)),
            ],
          );
        },
      ),
    );
  }

  Widget _buildChartCard(BuildContext context, List<DailyEntry> history, UserRole role) {
    // Get last 7 days
    final now = DateTime.now();
    final last7Days = List.generate(7, (i) {
      final date = now.subtract(Duration(days: 6 - i));
      final dateStr = DateFormat('yyyy-MM-dd').format(date);
      
      // Find entry match
      final entry = history.firstWhere(
        (e) => e.id.startsWith(dateStr), 
        orElse: () => DailyEntry.createDefault('${dateStr}_${role.name}'),
      );
      
      final score = _calculateScore(entry, role);
      return MapEntry(DateFormat('E').format(date), score);
    });

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Weekly Progress',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 24),
            SizedBox(
              height: 200,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: last7Days.map((e) {
                  return Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Container(
                        width: 12,
                        height: 200 * (e.value / 100).clamp(0.0, 1.0),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(e.key, style: const TextStyle(fontSize: 12)),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHistoryItem(BuildContext context, DailyEntry entry, UserRole role) {
    final score = _calculateScore(entry, role);
    // Parse Date from ID (yyyy-MM-dd_role or yyyy-MM-dd)
    final datePart = entry.id.split('_')[0];
    DateTime date;
    try {
      date = DateTime.parse(datePart);
    } catch (_) {
      date = DateTime.now();
    }
    final dateDisplay = DateFormat('MMM d, yyyy').format(date);

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ExpansionTile(
        title: Text(dateDisplay, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text('Score: ${score.toInt()}%'),
        trailing: CircularProgressIndicator(
          value: score / 100,
          backgroundColor: Colors.grey.shade200,
        ),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildDetailRow(
                  Icons.menu_book, 
                  'Quran', 
                  entry.quranRead ? 'Read ${entry.quranPages} pages' : 'Not read',
                  entry.quranSurah.isNotEmpty ? 'Surah: ${entry.quranSurah} (Juz ${entry.quranJuz})' : null,
                  entry.quranRead
                ),
                const Divider(),
                _buildDetailRow(
                  Icons.mosque,
                  'Prayers',
                  'Fard: ${_countFard(entry)}/5', // Simplified
                   null,
                   true, // Always show positive color for label? No.
                ),
                 const Divider(),
                 if (role == UserRole.child) ...[
                   _buildDetailRow(
                     Icons.star,
                     'Stars',
                     '${_calculateStars(entry)} stars earned',
                     'Mood: ${entry.childMood}',
                     true,
                   ),
                 ] else ...[
                   _buildDetailRow(
                    Icons.fitness_center,
                    'Fitness',
                    '${entry.fitnessDuration} mins',
                    entry.fitnessActivity.isNotEmpty ? entry.fitnessActivity : null,
                    entry.fitnessDuration > 0
                  ),
                  const Divider(),
                  _buildDetailRow(
                    Icons.water_drop,
                    'Water',
                    '${entry.waterIntake} glasses',
                    null,
                    entry.waterIntake >= 8
                  ),
                 ],
                const Divider(),
                _buildDetailRow(
                  Icons.check_circle, 
                  'Main Task', 
                  entry.mainTaskCompleted ? 'Completed' : 'Not completed',
                  entry.mainTask.isNotEmpty ? 'Task: ${entry.mainTask}' : 'No task recorded',
                  entry.mainTaskCompleted
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String title, String status, String? detail, bool isPositive) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: isPositive ? Colors.green : Colors.grey),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(status, style: TextStyle(color: isPositive ? Colors.green : Colors.black87)),
              if (detail != null)
                Text(detail, style: const TextStyle(color: Colors.grey, fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }
  
  int _countFard(DailyEntry data) {
    int count = 0;
    for (final p in data.prayerStatus.values) {
       if (p.fard) count++;
    }
    return count;
  }
  
  int _calculateStars(DailyEntry data) {
     int stars = 0;
    if (data.quranRead) stars++;
    if (data.azkar['morning'] ?? false) stars++;
    if (data.azkar['evening'] ?? false) stars++;
    data.prayerStatus.forEach((_, details) {
      if (details.fard) stars++;
    });
    data.roleSpecificTasks.forEach((_, completed) {
      if (completed) stars++;
    });
    return stars;
  }

  double _calculateScore(DailyEntry data, UserRole role) {
    if (role == UserRole.child) {
      // Child just counts stars?? Or percentage of potential stars?
      // Let's say max stars ~15?
      // Actually child factory shows stars directly. 
      // Analytics for child can show % of "Good day" or just raw stars.
      // Let's normalize to 100 for consistency in chart.
      // Max possible stars approx: 5 prayers + 3 quran/azkar + 5 role tasks = 13
      final stars = _calculateStars(data);
      return (stars / 13 * 100).clamp(0, 100).toDouble();
    }

    // int totalHasanat = 0; // Unused

    // Common Logic for Adult Male/Female


    // Max score is tricky, let's just clamp like before or use an estimated max.
    // Max approx: 7*20(prayers) + 40(quran) + 12(fitness) + 8(water) + 30(tasks) + 25(role) = ~255
    // Let's just return the raw score? No, the chart expects 0-100? 
    // The previous chart implementation used percentage.
    // The Factory uses "totalItems" vs "completedItems" for the percentage circle.
    // Let's use the Factory's percentage logic if we can, or just clamp the Hasanat since user likes seeing score increase indefinitely?
    // User requested "Daily Score".
    // I'll stick to a reasonable max (e.g. 200) to normalize for the chart, or just show raw Hasanat in the text.
    // For the chart 0-100, I successfully used percentage in factory.
    // But re-implementing exact "completed items / total items" logic here is better for "Percentage".
    
    // RE-IMPLEMENTING ITEM COUNT LOGIC
    int completedItems = 0;
    int totalItems = 0;
    
    for (final prayer in data.prayerStatus.values) {
      if (prayer.fard) completedItems++;
      totalItems++; 
    }
    
    if (data.quranRead) completedItems++;
    if (data.azkar['morning'] == true) completedItems++;
    if (data.azkar['evening'] == true) completedItems++;
    totalItems += 3;
    
    if (data.fitnessDuration > 0) completedItems++;
    totalItems++;
    
    if (data.waterIntake >= 8) completedItems++;
    totalItems++;
    
    if (data.mainTaskCompleted) completedItems++;
    if (data.silatRahim) completedItems++;
    totalItems += 2;
    
    for (final completed in data.roleSpecificTasks.values) {
       if (completed) completedItems++;
       totalItems++;
    }
    
    return totalItems > 0 ? (completedItems / totalItems) * 100 : 0.0;
  }
}
