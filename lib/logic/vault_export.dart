import '../data/docs/journal.dart' show JournalDay;
import '../models/daily_entry.dart';
import '../models/user_role.dart';
import 'day_score.dart';

/// What goes out with the export. The days and habits always; what is
/// written for oneself only when it was turned on.
class VaultChoice {
  final bool journal, reflection, hidden;
  const VaultChoice({this.journal = false, this.reflection = false, this.hidden = false});
}

/// A habit as the export names it.
typedef VaultHabit = ({String id, String name});

/// The notebook as a folder of Markdown notes, the way Obsidian keeps a vault:
/// a note a day under «أيامي», a note a habit under «عاداتي», and an index
/// that links them. Every note has its date in the front matter and links to
/// the others with [[…]], so the graph and the daily notes work. The same day
/// always makes the same file name, so exporting again replaces the files
/// rather than adding copies.
Map<String, String> buildVault({
  required List<DailyEntry> days,
  required UserRole role,
  required List<VaultHabit> habits,
  required Map<String, JournalDay> journal,
  required VaultChoice choice,
  required bool ar,
  Map<String, String> hiddenNames = const {},
}) {
  final daysDir = ar ? 'أيامي' : 'Days', habitsDir = ar ? 'عاداتي' : 'Habits', root = ar ? 'كراستي' : 'Kurasati';
  String safe(String s) => s.replaceAll(RegExp(r'[\\/:*?"<>|#\[\]^]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  final byHabit = <String, List<String>>{};
  final files = <String, String>{};
  final dated = [
    for (final e in days)
      if (HistoryRepo.dateOf(e) case final d?) (day: _key(d), e: e),
  ]..sort((a, b) => a.day.compareTo(b.day));
  final names = {for (final h in habits) h.id: safe(h.name)};

  for (final (:day, :e) in dated) {
    final s = DayScore.of(e, role);
    final fard = fardPrayers.where((k) => e.prayerStatus[k]?.fard == true).toList();
    final done = [for (final h in e.roleSpecificTasks.entries) if (h.value && isHabitKey(h.key) && names[h.key] != null) names[h.key]!];
    for (final h in done) {
      (byHabit[h] ??= []).add(day);
    }
    final b = StringBuffer()
      ..writeln('---')
      ..writeln('date: $day')
      ..writeln('type: day')
      ..writeln('percent: ${s.percent}')
      ..writeln('good_day: ${s.green}')
      ..writeln('prayers: ${fard.length}')
      ..writeln('quran_pages: ${e.quranPages}')
      ..writeln('water: ${e.waterIntake}')
      ..writeln('tags: [${ar ? 'كراستي' : 'kurasati'}, ${ar ? 'يوم' : 'day'}]')
      ..writeln('---')
      ..writeln()
      ..writeln('# $day')
      ..writeln();
    b.writeln('## ${ar ? 'الصلاة' : 'Prayer'}');
    for (final k in fardPrayers) {
      b.writeln('- [${fard.contains(k) ? 'x' : ' '}] ${ar ? _prayerAr[k] : k}');
    }
    b.writeln();
    b.writeln('## ${ar ? 'القرآن والأذكار' : 'Quran and adhkar'}');
    b.writeln('- [${e.quranRead ? 'x' : ' '}] ${ar ? 'ورد القرآن' : 'Quran portion'}${e.quranPages > 0 ? ' (${e.quranPages} ${ar ? 'صفحة' : 'pages'})' : ''}');
    b.writeln('- [${e.azkar['morning'] == true ? 'x' : ' '}] ${ar ? 'أذكار الصباح' : 'Morning adhkar'}');
    b.writeln('- [${e.azkar['evening'] == true ? 'x' : ' '}] ${ar ? 'أذكار المساء' : 'Evening adhkar'}');
    if (e.mainTask.trim().isNotEmpty) {
      b
        ..writeln()
        ..writeln('## ${ar ? 'مهمة اليوم' : 'The day’s task'}')
        ..writeln('- [${e.mainTaskCompleted ? 'x' : ' '}] ${e.mainTask.trim()}');
    }
    if (done.isNotEmpty) {
      b
        ..writeln()
        ..writeln('## ${ar ? 'عادات' : 'Habits'}');
      for (final h in done) {
        b.writeln('- [[$habitsDir/$h|$h]]');
      }
    }
    if (choice.reflection && e.reflection.trim().isNotEmpty) {
      b
        ..writeln()
        ..writeln('## ${ar ? 'محاسبة اليوم' : 'The day’s review'}')
        ..writeln(e.reflection.trim());
    }
    if (choice.hidden) {
      final hid = [for (final k in e.roleSpecificTasks.entries) if (k.value && k.key.startsWith('hidden_') && hiddenNames[k.key] != null) hiddenNames[k.key]!];
      if (hid.isNotEmpty) {
        b
          ..writeln()
          ..writeln('## ${ar ? 'حاجة حلوة محدش شافها' : 'Good nobody saw'}');
        for (final h in hid) {
          b.writeln('- $h');
        }
      }
    }
    if (choice.journal) {
      final words = [for (final p in journal[day]?.pieces ?? const []) if (p.text.trim().isNotEmpty) p.text.trim()];
      if (words.isNotEmpty) {
        b
          ..writeln()
          ..writeln('## ${ar ? 'يومياتي' : 'Journal'}');
        for (final w in words) {
          b
            ..writeln(w)
            ..writeln();
        }
      }
    }
    files['$root/$daysDir/$day.md'] = b.toString();
  }

  for (final h in byHabit.entries) {
    final b = StringBuffer()
      ..writeln('---')
      ..writeln('type: habit')
      ..writeln('days_done: ${h.value.length}')
      ..writeln('first: ${h.value.first}')
      ..writeln('last: ${h.value.last}')
      ..writeln('tags: [${ar ? 'كراستي' : 'kurasati'}, ${ar ? 'عادة' : 'habit'}]')
      ..writeln('---')
      ..writeln()
      ..writeln('# ${h.key}')
      ..writeln();
    for (final d in h.value.reversed) {
      b.writeln('- [[$daysDir/$d|$d]]');
    }
    files['$root/$habitsDir/${h.key}.md'] = b.toString();
  }

  final index = StringBuffer()
    ..writeln('---')
    ..writeln('type: index')
    ..writeln('tags: [${ar ? 'كراستي' : 'kurasati'}]')
    ..writeln('---')
    ..writeln()
    ..writeln('# ${ar ? 'كراستي' : 'Kurasati'}')
    ..writeln()
    ..writeln('## ${ar ? 'الأيام' : 'Days'}');
  for (final (:day, e: _) in dated.reversed) {
    index.writeln('- [[$daysDir/$day|$day]]');
  }
  if (byHabit.isNotEmpty) {
    index
      ..writeln()
      ..writeln('## ${ar ? 'العادات' : 'Habits'}');
    for (final h in byHabit.keys) {
      index.writeln('- [[$habitsDir/$h|$h]] (${byHabit[h]!.length})');
    }
  }
  files['$root/${ar ? 'البداية' : 'Start here'}.md'] = index.toString();
  return files;
}

String _key(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

const _prayerAr = {'fajr': 'الفجر', 'dhuhr': 'الظهر', 'asr': 'العصر', 'maghrib': 'المغرب', 'isha': 'العشاء'};
