import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What this app asks the phone for.
///
/// A privacy-first app is not judged by what it says in a policy page; it is
/// judged by the list of permissions in its manifest. These tests read the real
/// manifest off disk and hold it to that.
///
/// The bug that prompted them: `SCHEDULE_EXACT_ALARM` was declared and never
/// used. Every notification in the app is scheduled with
/// `inexactAllowWhileIdle`, in three separate places, and the code says in as
/// many words that this is deliberate — an exact alarm for a prayer reminder is
/// not worth a special permission. Declaring it anyway meant asking for
/// something the app did not use, which Google Play reviews hard and which a
/// privacy-first app has no business doing.
void main() {
  final manifest = File('android/app/src/main/AndroidManifest.xml').readAsStringSync();
  final dartFiles = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();

  Iterable<String> get(String name) => RegExp('android\\.permission\\.$name"').allMatches(manifest).map((m) => m.group(0)!);

  bool declares(String permission) => manifest.contains('android.permission.$permission"');

  test('the manifest is the real one and it parses', () {
    expect(manifest, contains('<manifest'));
    expect(manifest, contains('android:label="كُرّاستي"'));
  });

  test('it does not ask for an exact alarm it never sets', () {
    expect(declares('SCHEDULE_EXACT_ALARM'), isFalse,
        reason: 'declared but unused — Play reviews this hard, and asking for a permission you do not use is not privacy-first');
    expect(declares('USE_EXACT_ALARM'), isFalse);
  });

  test('and if it ever does ask for one again, the scheduling code must agree', () {
    // This is the real guard. The rule is not "never use exact alarms" — there
    // is a genuine case for an adhan that is late by minutes. The rule is that
    // the permission and the code must change in the same commit.
    final usesExact = dartFiles.any((f) {
      final s = f.readAsStringSync();
      return s.contains('AndroidScheduleMode.exact') && !s.trimLeft().startsWith('//');
    });
    if (usesExact) {
      expect(declares('SCHEDULE_EXACT_ALARM') || declares('USE_EXACT_ALARM'), isTrue,
          reason: 'the code now schedules exact alarms, so the permission has to come back in the same commit');
    } else {
      expect(declares('SCHEDULE_EXACT_ALARM'), isFalse);
      expect(declares('USE_EXACT_ALARM'), isFalse);
    }
  });

  test('every notification really is inexact', () {
    final notification = File('lib/services/notification_service.dart').readAsStringSync();
    final inexact = RegExp(r'AndroidScheduleMode\.inexactAllowWhileIdle').allMatches(notification).length;
    final exact = RegExp(r'AndroidScheduleMode\.exact').allMatches(notification).length;
    expect(inexact, 3, reason: 'three scheduling sites, all inexact');
    expect(exact, 0);
  });

  test('location is the coarse kind, and nothing finer', () {
    // Approximate location is enough to compute prayer times offline, so that
    // is all it asks for.
    expect(declares('ACCESS_COARSE_LOCATION'), isTrue);
    expect(declares('ACCESS_FINE_LOCATION'), isFalse, reason: 'prayer times do not need a precise position');
    expect(declares('ACCESS_BACKGROUND_LOCATION'), isFalse);
  });

  test('nothing it asks for is something it has no business with', () {
    const forbidden = [
      'READ_CONTACTS',
      'WRITE_CONTACTS',
      'READ_CALL_LOG',
      'READ_PHONE_STATE',
      'RECORD_AUDIO',
      'CAMERA',
      'GET_ACCOUNTS',
      'QUERY_ALL_PACKAGES',
      'SYSTEM_ALERT_WINDOW',
      'PACKAGE_USAGE_STATS',
    ];
    for (final p in forbidden) {
      expect(declares(p), isFalse, reason: '$p has no place in this app');
    }
  });

  test('the three it does ask for are the three it needs', () {
    expect(declares('INTERNET'), isTrue, reason: 'the optional backup, and downloading the coach model');
    expect(declares('ACCESS_NETWORK_STATE'), isTrue);
    expect(declares('POST_NOTIFICATIONS'), isTrue, reason: 'opt-in reminders');
    expect(declares('RECEIVE_BOOT_COMPLETED'), isTrue, reason: 'to put reminders back after a restart');
    expect(declares('VIBRATE'), isTrue);
  });

  test('Android is told not to back the app up to Google', () {
    // Her worship is not Google's business, and the app has its own backup that
    // she turns on herself.
    expect(manifest, contains('android:allowBackup="false"'));
    expect(manifest, contains('android:usesCleartextTraffic="false"'));
    expect(manifest, contains('android:dataExtractionRules'));
  });

  test('READ_SMS is declared, and the Play bundle strips it', () {
    // The feature is opt-in and off by default in the Play build; the workflow
    // removes the permission and then asserts it is gone.
    expect(declares('READ_SMS'), isTrue);
    final play = File('.github/workflows/build-play-bundle.yml').readAsStringSync();
    expect(play, contains("sed -i '/android.permission.READ_SMS/d'"));
    expect(play, contains('! grep -q READ_SMS'));
  });

  test('every declared permission is one somebody could justify out loud', () {
    const justified = {
      'INTERNET',
      'ACCESS_NETWORK_STATE',
      'POST_NOTIFICATIONS',
      'RECEIVE_BOOT_COMPLETED',
      'VIBRATE',
      'READ_SMS',
      'ACCESS_COARSE_LOCATION',
    };
    final declared = RegExp(r'android\.permission\.(\w+)"')
        .allMatches(manifest)
        .map((m) => m.group(1)!)
        .toSet();
    expect(declared.difference(justified), isEmpty,
        reason: 'a permission was added without a written reason: ${declared.difference(justified)}');
  });
}
