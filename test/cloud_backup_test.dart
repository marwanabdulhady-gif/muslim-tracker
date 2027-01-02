import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/gamification_stats.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/providers/bayti_provider.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/widgets/backup_gate.dart';
import 'package:muslim_leader/widgets/dashboard/saved_days_note.dart';
import 'package:muslim_leader/widgets/periods/period_views.dart';

import 'helpers/test_helper.dart';

/// The cloud, in memory. Rows go through JSON like the real one.
class FakeRemote implements BackupRemote {
  final Map<String, Map<String, dynamic>> dayRows = {};
  final Map<String, CloudDoc> docRows = {};
  Map<String, dynamic>? stats;
  bool offline = false;
  int dayWrites = 0, docWrites = 0, docReads = 0;

  T _json<T>(T v) => jsonDecode(jsonEncode(v)) as T;
  void _check() {
    if (offline) throw const SocketException('offline');
  }

  @override
  Future<Set<String>> dayIds() async {
    _check();
    return dayRows.keys.toSet();
  }

  @override
  Future<Map<String, Map<String, dynamic>>> days() async => {for (final e in dayRows.entries) e.key: _json(e.value)};

  @override
  Future<void> putDays(Map<String, Map<String, dynamic>> days) async {
    _check();
    dayWrites += days.length;
    days.forEach((k, v) => dayRows[k] = _json(v));
  }

  @override
  Future<Map<String, CloudDoc>> docs() async {
    _check();
    docReads++;
    return {...docRows};
  }

  @override
  Future<Map<String, DateTime>> docDates() async {
    _check();
    return {for (final e in docRows.entries) e.key: e.value.updatedAt};
  }

  @override
  Future<void> putDoc(String key, CloudDoc doc) async {
    _check();
    docWrites++;
    docRows[key] = (content: _json(doc.content), updatedAt: doc.updatedAt);
  }

  @override
  Future<int?> totalXp() async => stats?['total_xp'] as int?;

  @override
  Future<void> putStats(Map<String, dynamic> s) async => stats = _json(s);
}

const uid = 'user-1';
String id(String day) => '${day}_adultMale_$uid';

Future<void> wipePhone() async {
  await Hive.box('settings').clear();
  await Hive.box('user_docs').clear();
  await Hive.box<DailyEntry>('daily_entries').clear();
  await Hive.box<GamificationStats>('gamification_stats').clear();
}

void main() {
  late Box settings, docs;
  late Box<DailyEntry> days;
  late FakeRemote cloud;

  setUpAll(() async {
    HttpOverrides.global = TestHttpOverrides(); // fonts
    // Boxes in memory: nothing on disk for the widget tests to wait for.
    Hive.registerAdapter(PrayerDetailsAdapter());
    Hive.registerAdapter(DailyEntryAdapter());
    Hive.registerAdapter(GamificationStatsAdapter());
    settings = await Hive.openBox('settings', bytes: Uint8List(0));
    docs = await Hive.openBox('user_docs', bytes: Uint8List(0));
    days = await Hive.openBox<DailyEntry>('daily_entries', bytes: Uint8List(0));
    await Hive.openBox<GamificationStats>('gamification_stats', bytes: Uint8List(0));
  });
  setUp(() async {
    await wipePhone();
    cloud = FakeRemote();
  });
  tearDownAll(Hive.close);

  test('everything comes back after a reinstall', () async {
    await settings.putAll({
      'onboarded': true,
      'userRole': 1,
      'cityId': 'jeddah',
      'habits': ['prayer', 'water'],
      'remindWater': true,
      'khatma': {'start': '2026-12-01T00:00:00.000', 'days': 30, 'startPage': 1},
      'aiAccess': true,
    });
    await days.put(id('2026-12-01'), DailyEntry(id: id('2026-12-01'), quranPages: 5, reflection: 'الحمد لله'));
    await days.put(id('2026-12-02'), DailyEntry(id: id('2026-12-02'), waterIntake: 7));
    await docs.put('${uid}_expenses', jsonEncode({'data': {'items': [1]}, 'updatedAt': '2026-12-02T10:00:00.000'}));
    await Hive.box<GamificationStats>('gamification_stats').put('user_stats', GamificationStats(totalXP: 90));

    final before = CloudBackup(uid, cloud);
    expect(await before.sync(), isFalse); // nothing to restore: this phone is the source
    expect(before.last!.days, 2);
    expect(cloud.docRows['settings']!.content.containsKey('aiAccess'), isFalse);
    expect(cloud.stats!['total_xp'], 90);

    await wipePhone();
    final after = CloudBackup(uid, cloud);
    expect(after.ready, isFalse);
    expect(await after.sync(), isTrue);
    expect(settings.get('onboarded'), isTrue);
    expect(settings.get('userRole'), 1);
    expect(settings.get('cityId'), 'jeddah');
    expect(settings.get('habits'), ['prayer', 'water']);
    expect(settings.get('remindWater'), isTrue);
    expect((settings.get('khatma') as Map)['days'], 30);
    expect(days.get(id('2026-12-01'))!.quranPages, 5);
    expect(days.get(id('2026-12-01'))!.reflection, 'الحمد لله');
    expect(days.get(id('2026-12-02'))!.waterIntake, 7);
    expect(jsonDecode(docs.get('${uid}_expenses') as String)['data'], {'items': [1]});
    expect(docs.containsKey('${uid}_settings'), isFalse);
  });

  group('the tab order and «بيتي»', () {
    const order = {'top': {'order': ['day', 'pin:quran', 'worship'], 'hidden': ['money']}, 'pins': {'order': ['quran'], 'hidden': []}};
    const mine = {'on': true, 'asked': true, 'day': '2027-01-02', 'picked': [1, 2], 'ayah': 142, 'begun': true, 'finished': false};

    test('come back after a reinstall, only the account\'s own «بيتي»', () async {
      await settings.putAll({
        'onboarded': true,
        'tabLayout': order,
        BaytiNotifier.keyFor(uid): mine,
        BaytiNotifier.keyFor('guest'): {'on': true, 'ayah': 9},
        BaytiNotifier.keyFor('someone-else'): {'on': true, 'ayah': 77},
      });
      await CloudBackup(uid, cloud).sync();
      final sent = cloud.docRows['settings']!.content;
      expect(sent['tabLayout'], order);
      expect(sent[CloudBackup.baytiName], mine);
      expect(sent.keys.where((k) => k.startsWith('baytiCorner_')), isEmpty, reason: 'no phone key, no one else\'s');
      expect(jsonEncode(sent), isNot(contains('"ayah":9')));
      expect(jsonEncode(sent), isNot(contains('"ayah":77')));

      await wipePhone();
      expect(await CloudBackup(uid, cloud).sync(), isTrue);
      expect(settings.get('tabLayout'), order);
      expect(settings.get(BaytiNotifier.keyFor(uid)), mine);
      expect(settings.containsKey(BaytiNotifier.keyFor('guest')), isFalse);
    });

    test('a phone that already has its own tab order keeps it', () async {
      await settings.putAll({'onboarded': true, 'tabLayout': order});
      await CloudBackup(uid, cloud).sync();
      // another phone of the same account, already set up with its own order
      await wipePhone();
      const other = {'top': {'order': ['day', 'tasks'], 'hidden': []}};
      await settings.putAll({'onboarded': true, 'tabLayout': other, 'backupReady_$uid': true});
      await CloudBackup(uid, cloud).sync();
      expect(settings.get('tabLayout'), other);
    });

    test('a settings document from an older version, with neither, still restores', () async {
      cloud.docRows['settings'] = (content: {'onboarded': true, 'cityId': 'jeddah'}, updatedAt: DateTime(2026, 12, 1));
      expect(await CloudBackup(uid, cloud).sync(), isTrue);
      expect(settings.get('cityId'), 'jeddah');
      expect(settings.containsKey('tabLayout'), isFalse);
      expect(settings.containsKey(BaytiNotifier.keyFor(uid)), isFalse);
    });

    test('«بيتي» changes are sent when they happen', () async {
      await settings.put('onboarded', true);
      final b = CloudBackup(uid, cloud);
      await b.sync();
      await settings.put(BaytiNotifier.keyFor(uid), mine);
      await b.pushSettings();
      expect(cloud.docRows['settings']!.content[CloudBackup.baytiName], mine);
    });
  });

  test('days saved before the account existed are uploaded too', () async {
    await days.put('2026-11-01_adultMale', DailyEntry(id: '2026-11-01_adultMale', quranPages: 2));
    await days.put('2026-11-02_adultMale_guest', DailyEntry(id: '2026-11-02_adultMale_guest', quranPages: 3));
    await days.put('2026-11-03_adultMale_someone-else', DailyEntry(id: 'x', quranPages: 9));
    await CloudBackup(uid, cloud).sync();
    expect(cloud.dayRows.keys.toSet(), {id('2026-11-01'), id('2026-11-02')});
  });

  test('first sync combines two versions of a day', () async {
    await settings.put('onboarded', true);
    final day = id('2026-12-05');
    await days.put(day, DailyEntry(id: day, waterIntake: 8, mainTask: 'phone task', reflection: 'phone'));
    final theirs = DailyEntry(id: day, waterIntake: 3, quranPages: 4, mainTask: 'cloud task', reflection: 'cloud');
    theirs.prayerStatus['fajr'] = PrayerDetails(fard: true);
    cloud.dayRows[day] = theirs.toJson();

    await CloudBackup(uid, cloud).sync();
    for (final d in [days.get(day)!, DailyEntry.fromJson(jsonDecode(jsonEncode(cloud.dayRows[day])))]) {
      expect(d.waterIntake, 8);
      expect(d.quranPages, 4);
      expect(d.prayerStatus['fajr']!.fard, isTrue);
      expect(d.mainTask, 'cloud task');
      expect(d.roleSpecificTasks['phone task'], isFalse);
      expect(d.reflection, 'cloud\nphone');
    }
  });

  test('a day changed offline replaces the cloud copy later, unticks included', () async {
    final day = id('2026-12-06');
    await days.put(day, DailyEntry(id: day, quranRead: true));
    final backup = CloudBackup(uid, cloud);
    await backup.sync();

    await days.put(day, DailyEntry(id: day, quranRead: false, waterIntake: 2));
    await UnsyncedDays.add(day);
    cloud.offline = true;
    await expectLater(backup.sync(), throwsA(isA<SocketException>()));
    expect(UnsyncedDays.contains(day), isTrue);

    cloud.offline = false;
    await backup.sync();
    expect(cloud.dayRows[day]!['quranRead'], isFalse);
    expect(cloud.dayRows[day]!['waterIntake'], 2);
    expect(UnsyncedDays.contains(day), isFalse);
  });

  test('an unfinished restore never overwrites the saved settings', () async {
    cloud.docRows['settings'] = (content: {'onboarded': true, 'cityId': 'cairo'}, updatedAt: DateTime(2026, 12, 1));
    final backup = CloudBackup(uid, cloud);
    cloud.offline = true;
    await expectLater(backup.sync(), throwsA(isA<SocketException>()));
    expect(backup.last, isNull);

    // The user carries on and sets the app up again by hand.
    await backup.skipRestore();
    cloud.offline = false;
    await settings.putAll({'onboarded': true, 'cityId': 'jeddah'});
    await backup.pushSettings();
    expect(cloud.docRows['settings']!.content['cityId'], 'cairo');

    expect(await CloudBackup(uid, cloud).sync(), isTrue);
    expect(settings.get('cityId'), 'cairo');
  });

  test('carrying on offline after a reinstall never replaces what was saved', () async {
    final day = id('2026-12-21');
    cloud.dayRows[day] = DailyEntry(id: day, salawatCount: 10, quranPages: 4).toJson();
    cloud.docRows['library'] = (
      content: {
        'items': [
          {'id': 'a', 'title': 'saved', 'log': {'2026-12-04': 14}},
          {'id': 'b', 'title': 'other'},
        ],
      },
      updatedAt: DateTime(2026, 12, 4),
    );
    final backup = CloudBackup(uid, cloud);
    cloud.offline = true;
    await expectLater(backup.sync(), throwsA(isA<SocketException>()));
    await backup.skipRestore();
    expect(CloudBackup.restorePending, isTrue);

    // Newer than the saved copies, but nearly empty.
    await days.put(day, DailyEntry(id: day, waterIntake: 2));
    await UnsyncedDays.add(day);
    await docs.put('${uid}_library', jsonEncode({
      'data': {'items': [{'id': 'c', 'title': 'new'}]},
      'updatedAt': '2026-12-22T10:00:00.000',
    }));

    cloud.offline = false;
    expect(await backup.sync(), isTrue);
    expect(CloudBackup.restorePending, isFalse);
    expect(UnsyncedDays.contains(day), isFalse);
    for (final d in [days.get(day)!, DailyEntry.fromJson(cloud.dayRows[day]!)]) {
      expect([d.salawatCount, d.quranPages, d.waterIntake], [10, 4, 2]);
    }
    final local = jsonDecode(docs.get('${uid}_library') as String)['data'] as Map;
    for (final content in [local, cloud.docRows['library']!.content]) {
      expect((content['items'] as List).map((i) => i['id']), ['a', 'b', 'c']);
      expect((content['items'] as List).first['log'], {'2026-12-04': 14});
    }
  });

  test('two versions of a document: both are kept, the newer value wins', () {
    expect(
      mergeDocs({
        'moods': {'2026-12-07': {'noon': 'new'}},
        'done': ['x', 'z'],
      }, {
        'moods': {'2026-12-07': {'noon': 'old', 'morning': 'm'}, '2026-12-04': {}},
        'done': ['x', 'y'],
        'goal': 3,
      }),
      {
        'moods': {'2026-12-07': {'noon': 'new', 'morning': 'm'}, '2026-12-04': {}},
        'done': ['x', 'y', 'z'],
        'goal': 3,
      },
    );
  });

  test('later starts read only the dates of the documents, and still send what changed', () async {
    await settings.put('onboarded', true);
    await docs.put('${uid}_plans', jsonEncode({'data': {'items': [1]}, 'updatedAt': '2026-12-02T10:00:00.000Z'}));
    await docs.put('${uid}_library', jsonEncode({'data': {'items': [1]}, 'updatedAt': '2026-12-02T10:00:00.000Z'}));
    final backup = CloudBackup(uid, cloud);
    await backup.sync();
    expect(cloud.docReads, 1); // the first time everything is read
    cloud.docWrites = 0;

    await docs.put('${uid}_plans', jsonEncode({'data': {'items': [1, 2]}, 'updatedAt': '2026-12-03T10:00:00.000Z'}));
    await CloudBackup(uid, cloud).sync();
    expect(cloud.docReads, 1); // no document was read again
    expect(cloud.docWrites, 1); // only the plan went up
    expect(cloud.docRows['plans']!.content, {'items': [1, 2]});
    expect(cloud.docRows['library']!.content, {'items': [1]});
    expect(jsonDecode(docs.get('${uid}_library') as String)['data'], {'items': [1]});
  });

  group('reading only the dates on later starts', () {
    Future<void> put(String key, Object data, String at) => docs.put('${uid}_$key', jsonEncode({'data': data, 'updatedAt': at}));
    Map<String, dynamic> mine(String key) => jsonDecode(docs.get('${uid}_$key') as String) as Map<String, dynamic>;

    test('a fresh install still brings every document back, the newest ones too', () async {
      await settings.put('onboarded', true);
      await put('month', {'pots': ['a']}, '2027-01-02T08:00:00.000Z');
      await put('gamiya', {'all': ['g']}, '2027-01-02T08:00:00.000Z');
      await put('houseJar', {'ideas': ['i']}, '2027-01-02T08:00:00.000Z');
      await put('plans', {'items': [1]}, '2027-01-02T08:00:00.000Z');
      await CloudBackup(uid, cloud).sync();
      await CloudBackup(uid, cloud).sync(); // a later start: dates only

      await wipePhone();
      expect(await CloudBackup(uid, cloud).sync(), isTrue);
      expect(mine('month')['data'], {'pots': ['a']});
      expect(mine('gamiya')['data'], {'all': ['g']});
      expect(mine('houseJar')['data'], {'ideas': ['i']});
      expect(mine('plans')['data'], {'items': [1]});
    });

    test('a change from another phone is never covered by this phone\'s older copy', () async {
      await settings.put('onboarded', true);
      await put('month', {'pots': ['a']}, '2027-01-02T08:00:00.000Z');
      await CloudBackup(uid, cloud).sync();
      // the other phone saves a newer month
      cloud.docRows['month'] = (content: {'pots': ['a', 'b']}, updatedAt: DateTime.parse('2027-01-02T09:00:00.000Z'));
      cloud.docWrites = 0;
      await CloudBackup(uid, cloud).sync();
      expect(cloud.docWrites, 0);
      expect(cloud.docRows['month']!.content, {'pots': ['a', 'b']});
      expect(mine('month')['data'], {'pots': ['a']}); // the document itself fetches the newer copy when it opens
    });

    test('what is written offline stays on the phone and goes up once back online', () async {
      await settings.put('onboarded', true);
      await put('gamiya', {'all': ['g']}, '2027-01-02T08:00:00.000Z');
      final backup = CloudBackup(uid, cloud);
      await backup.sync();

      await put('gamiya', {'all': ['g', 'h']}, '2027-01-02T10:00:00.000Z');
      cloud.offline = true;
      await expectLater(backup.sync(), throwsA(isA<SocketException>()));
      expect(mine('gamiya')['data'], {'all': ['g', 'h']});
      expect(cloud.docRows['gamiya']!.content, {'all': ['g']});

      cloud.offline = false;
      await backup.sync();
      expect(cloud.docRows['gamiya']!.content, {'all': ['g', 'h']});
      expect(mine('gamiya')['data'], {'all': ['g', 'h']});
    });
  });

  test('a second sync with no changes writes nothing', () async {
    await settings.put('onboarded', true);
    await days.put(id('2026-12-07'), DailyEntry(id: id('2026-12-07'), waterIntake: 1));
    final backup = CloudBackup(uid, cloud);
    await backup.sync();
    final d = cloud.dayWrites, s = cloud.docWrites;
    await backup.sync();
    expect([cloud.dayWrites, cloud.docWrites], [d, s]);
  });

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(ProviderScope(
        overrides: [cloudBackupProvider.overrideWith((ref, uid) => CloudBackup(uid, cloud))],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
          locale: const Locale('ar'),
          supportedLocales: const [Locale('ar')],
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: child,
        ),
      ));

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('after a reinstall today says the saved days are here, and opens them', (tester) async {
    String ago(int n) => DateFormat('yyyy-MM-dd').format(DateTime.now().subtract(Duration(days: n)));
    for (final n in [1, 9]) {
      cloud.dayRows[id(ago(n))] = DailyEntry(id: id(ago(n)), salawatCount: 10).toJson();
    }
    cloud.dayRows[id(ago(3))] = DailyEntry.createDefault(id(ago(3))).toJson(); // opened, nothing written
    await pump(
      tester,
      BackupGate(
        uid: uid,
        child: Scaffold(
          body: Consumer(
            builder: (_, ref, __) => Column(children: [const SavedDaysNote(), Text(ref.watch(periodProvider).name)]),
          ),
        ),
      ),
    );
    await settle(tester);
    expect(find.textContaining('الأيام المتسجلة: 2'), findsOneWidget);
    await tester.tap(find.text('شوف أيامي'));
    await settle(tester);
    expect(find.text('month'), findsOneWidget);
    expect(settings.get(SavedDaysNote.seenKey), isTrue);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 4)); // the changed tab is sent to the cloud
    await settle(tester);
  });

  testWidgets('a new install waits for its data, and can try again', (tester) async {
    cloud.docRows['settings'] = (content: {'onboarded': true, 'cityId': 'cairo'}, updatedAt: DateTime(2026, 12, 1));
    cloud.offline = true;
    await pump(
      tester,
      BackupGate(uid: uid, child: Consumer(builder: (_, ref, __) => Text('open ${ref.watch(onboardedProvider)}'))),
    );
    await settle(tester);
    expect(find.text('جرّب تاني'), findsOneWidget);
    expect(find.textContaining('open'), findsNothing);

    cloud.offline = false;
    await tester.tap(find.text('جرّب تاني'));
    await settle(tester);
    expect(find.text('open true'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgets('settings show whether everything is saved', (tester) async {
    tester.view.physicalSize = const Size(1000, 2000);
    addTearDown(tester.view.reset);
    await days.put(id('2026-12-08'), DailyEntry(id: id('2026-12-08'), waterIntake: 1));
    await pump(tester, const Scaffold(body: BackupCard(uid: uid, index: 0)));
    await settle(tester);
    expect(find.textContaining('لسه مش كله محفوظ'), findsOneWidget);

    await tester.tap(find.text('احفظ دلوقتي'));
    await settle(tester);
    expect(find.textContaining('كله محفوظ: 1 يوم'), findsOneWidget);

    cloud.offline = true;
    await tester.tap(find.text('احفظ دلوقتي'));
    await settle(tester);
    expect(find.textContaining('ماقدرناش نحفظ'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });
}
