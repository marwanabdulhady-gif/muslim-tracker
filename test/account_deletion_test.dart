import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/gamification_stats.dart';
import 'package:muslim_leader/services/account_deletion.dart';
import 'package:muslim_leader/widgets/delete_account_sheet.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException, PostgrestException;

import 'helpers/test_helper.dart';

void main() {
  setUp(openTestBoxes);
  tearDown(Hive.close);

  test('wipes the deleted account from the phone and leaves other accounts', () async {
    final days = Hive.box<DailyEntry>('daily_entries');
    for (final id in ['2026-12-21_adultMale_me', '2026-12-21_adultMale_other', '2026-12-20_adultMale', '2026-12-19_child_guest']) {
      await days.put(id, DailyEntry.createDefault(id));
    }
    final docs = Hive.box('user_docs');
    await docs.putAll({'me_expenses': '{}', 'other_expenses': '{}', 'guest_library': '{}'});
    await Hive.box<GamificationStats>('gamification_stats').put('user_stats', GamificationStats());
    final settings = Hive.box('settings');
    await settings.putAll({
      'locale': 'ar', 'themeMode': 'dark', //
      'cityId': 'x', 'customLat': 21.5, 'khatma': {'a': 1}, 'aiEnabled': true, 'onboarded': true, 'carry_2026-12-22_adultMale_me': {},
      'backupReady_me': true, 'backupSettingsSent_me': '{"customLat":21.5}', 'backupReady_other': true,
      'unsyncedDays': ['2026-12-21_adultMale_me', '2026-12-21_adultMale_other'],
    });

    await wipePhoneData('me');

    expect(days.keys, ['2026-12-21_adultMale_other']);
    expect(docs.keys, ['other_expenses']);
    expect(Hive.box<GamificationStats>('gamification_stats').isEmpty, isTrue);
    expect(settings.keys.toSet(), {'locale', 'themeMode', 'backupReady_other', 'unsyncedDays'});
    expect(settings.get('unsyncedDays'), ['2026-12-21_adultMale_other']);
  });

  test('says why deleting failed', () {
    expect(deleteAccountErrorKey(const AuthException('Invalid login credentials')), 'pwWrongCurrent');
    expect(deleteAccountErrorKey(const PostgrestException(message: 'Could not find the function', code: 'PGRST202')), 'deleteAccountNotYet');
    expect(deleteAccountErrorKey(const PostgrestException(message: 'boom', code: 'P0001')), 'deleteAccountFailed');
    expect(deleteAccountErrorKey(Exception('offline')), 'deleteAccountFailed');
  });
}
