import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/docs/journal.dart';
import 'package:muslim_leader/logic/vault_export.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';

void main() {
  final days = [
    DailyEntry(id: '2026-12-27', quranRead: true, quranPages: 4, reflection: 'سر', roleSpecificTasks: {'habit:walk': true, 'hidden_strive': true}),
    DailyEntry(id: '2026-12-28', roleSpecificTasks: {'habit:walk': true}),
  ];
  const habits = [(id: 'habit:walk', name: 'المشي')];
  final journal = {'2026-12-27': JournalDay([JournalPiece(id: '1', at: DateTime(2026, 12, 27, 9), edited: DateTime(2026, 12, 27, 9), text: 'كلام خاص')])};

  test('a note a day and a habit, linked, with dates up front', () {
    final v = buildVault(days: days, role: UserRole.adultMale, habits: habits, journal: journal, choice: const VaultChoice(), ar: true);
    expect(v.keys, containsAll(['كراستي/أيامي/2026-12-27.md', 'كراستي/أيامي/2026-12-28.md', 'كراستي/عاداتي/المشي.md', 'كراستي/البداية.md']));
    final day = v['كراستي/أيامي/2026-12-27.md']!;
    expect(day, startsWith('---\ndate: 2026-12-27\n'));
    expect(day, contains('[[عاداتي/المشي|المشي]]'));
    expect(v['كراستي/عاداتي/المشي.md'], contains('[[أيامي/2026-12-28|2026-12-28]]'));
  });

  test('what is written for oneself stays out until it is turned on', () {
    final off = buildVault(days: days, role: UserRole.adultMale, habits: habits, journal: journal, choice: const VaultChoice(), ar: true, hiddenNames: {'hidden_strive': 'جاهدت'});
    expect(off.values.join(), isNot(contains('سر')));
    expect(off.values.join(), isNot(contains('كلام خاص')));
    expect(off.values.join(), isNot(contains('جاهدت')));
    final on = buildVault(days: days, role: UserRole.adultMale, habits: habits, journal: journal, choice: const VaultChoice(journal: true, reflection: true, hidden: true), ar: true, hiddenNames: {'hidden_strive': 'جاهدت'});
    final all = on.values.join();
    expect(all, contains('سر'));
    expect(all, contains('كلام خاص'));
    expect(all, contains('جاهدت'));
  });

  test('a good deed nobody saw is never counted in the day', () {
    final a = DailyEntry(id: '2026-12-27'), b = DailyEntry(id: '2026-12-27', roleSpecificTasks: {'hidden_strive': true});
    final va = buildVault(days: [a], role: UserRole.adultMale, habits: const [], journal: const {}, choice: const VaultChoice(), ar: false);
    final vb = buildVault(days: [b], role: UserRole.adultMale, habits: const [], journal: const {}, choice: const VaultChoice(), ar: false);
    expect(RegExp(r'percent: (\d+)').firstMatch(va.values.first)!.group(1), RegExp(r'percent: (\d+)').firstMatch(vb.values.first)!.group(1));
  });
}
