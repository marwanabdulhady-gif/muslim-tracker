import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/tile.dart';
import 'package:muslim_leader/data/family/family.dart';
import 'package:muslim_leader/data/revelation.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/l10n/tile_words.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/providers/next_step_provider.dart';
import 'package:muslim_leader/screens/home_shell.dart';
import 'package:muslim_leader/screens/room_home.dart';
import 'package:muslim_leader/services/account_deletion.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/services/phone_lock.dart';
import 'package:muslim_leader/services/tile_copy.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart';
import 'package:muslim_leader/widgets/money/tile_scene.dart';
import 'package:muslim_leader/widgets/money/tile_view.dart';
import 'package:muslim_leader/widgets/settings/worship_tools.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'cloud_backup_test.dart' show FakeRemote;
import 'helpers/test_helper.dart';

class MemoryCopy implements TileRemote {
  Map<String, dynamic>? kept;
  bool offline = false;
  int writes = 0;
  void _check() {
    if (offline) throw const SocketException('offline');
  }

  @override
  Future<Map<String, dynamic>?> read() async {
    _check();
    return kept;
  }

  @override
  Future<void> write(Map<String, dynamic> content) async {
    _check();
    writes++;
    kept = jsonDecode(jsonEncode(content)) as Map<String, dynamic>;
  }

  @override
  Future<void> clear() async {
    _check();
    kept = null;
  }
}

class FakeLock extends PhoneLock {
  LockSaid says = LockSaid.yes;
  int asked = 0;
  final secrets = <bool>[];
  @override
  Future<LockSaid> ask(String title) async {
    asked++;
    return says;
  }

  @override
  Future<void> secret(bool on) async => secrets.add(on);
}

void main() {
  final ar = TileWords(AppLocalizations(const Locale('ar')));
  final now = DateTime(2027, 1, 2, 15, 50);

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    for (final f in jsonDecode(await rootBundle.loadString('FontManifest.json')) as List) {
      final font = FontLoader(f['family'] as String);
      for (final a in f['fonts'] as List) {
        font.addFont(rootBundle.load(a['asset'] as String));
      }
      await font.load();
    }
    await Supabase.initialize(url: 'http://localhost:1', anonKey: 'x');
    await openTestBoxes();
  });
  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
    await Hive.box<DailyEntry>('daily_entries').clear();
    Hive.box('settings').putAll({'onboarded': true, 'companionMet': true, 'newsSeen': 99, 'locale': 'ar', 'lastSeenDay': DateTime.now().toIso8601String().substring(0, 10)});
    RoomHome.opened = false;
    showsUnreviewed = true;
  });
  tearDownAll(Hive.close);

  const cash = TinItem(id: 'c', kind: TinKind.cash, name: 'في البيت', amount: 12000, cur: 'SAR', day: '2026-12-20');
  const egp = TinItem(id: 'e', kind: TinKind.cash, amount: 500, cur: 'EGP', day: '2026-12-20');
  const gold = TinItem(id: 'g', kind: TinKind.gold, gold: GoldKind.bangle, count: 2, grams: 14, karat: 21, day: '2026-12-22');
  const shares = TinItem(id: 's', kind: TinKind.shares, name: 'شركة النخيل', count: 40, price: 95, cur: 'SAR', priced: '2026-12-25', day: '2026-12-25');
  const gram = GramPrice(500, '2026-12-28', 'SAR');

  group('what is in a tin', () {
    test('adds up each currency by itself, and says what has no price', () {
      const t = Tin(items: [cash, egp, gold, shares]);
      expect(t.total(), {'SAR': 12000 + 3800, 'EGP': 500});
      expect(t.unpriced(), isTrue, reason: 'nobody wrote what a gram is worth');
      expect(t.unpriced(TinKind.shares), isFalse);
      final priced = t.copyWith(grams: {21: gram});
      expect(priced.total(), {'SAR': 12000 + 3800 + 7000, 'EGP': 500});
      expect(priced.asOf, '2026-12-25', reason: 'the oldest price it goes by');
      expect(priced.gramLike(24), closeTo(571.4, 0.1));
      expect(const Tin().gramLike(24), isNull);
    });

    test('is written down and read back, and a broken line is left out', () {
      final d = TileDoc(mine: Tin(items: const [cash, gold, shares], grams: {21: gram}), ours: const Tin(items: [egp], label: 'لبيت أكبر'));
      final back = TileDoc.read(jsonDecode(jsonEncode(d.toJson())) as Map);
      expect(jsonEncode(back.toJson()), jsonEncode(d.toJson()));
      expect(back.mine.items[1].pieces, 2);
      final odd = Tin.read({'items': [cash.toJson(), {'id': 'x'}, 7, {'id': 'y', 'kind': 'gold', 'grams': -3, 'karat': 9}], 'grams': {'21': {'price': 0}, '7': gram.toJson()}});
      expect(odd.items.length, 2);
      expect((odd.items.last.grams, odd.items.last.karat), (0, 21));
      expect(odd.grams, isEmpty);
    });

    test('is counted as Arabic counts', () {
      expect([for (final n in [1, 2, 3, 10, 11, 1.5]) ar.counted('bangle', n)], ['غويشة', 'غويشتين', '3 غوايش', '10 غوايش', '11 غويشة', '1.50 غويشة'.replaceAll('1.50', '1.5')]);
      const items = [gold, TinItem(id: 'p', kind: TinKind.gold, gold: GoldKind.guinea, count: 1, grams: 8)];
      expect(ar.line(TinKind.gold, items, seen: false), 'جنيه وغويشتين', reason: 'no weight while it is hidden');
      expect(ar.line(TinKind.gold, items, seen: true), '22 جرام');
      expect(ar.line(TinKind.shares, const [shares], seen: false), 'شركة النخيل');
      expect(ar.line(TinKind.shares, const [shares], seen: true), '40 سهم');
    });

    test('every word has its English', () {
      final en = TileWords(AppLocalizations(const Locale('en')));
      for (final k in ['part', 'mine', 'ours', 'open', 'about', 'copyHow', 'oursWaits', 'zakatShares', 'noLock', 'putting']) {
        k == 'putting' ? expect(en(k), k) : expect(en(k), isNot(anyOf(k, matches(RegExp('[\u0600-\u06FF]')))));
      }
    });
  });

  group('where it is kept', () {
    test('on the phone, by account, and it can be changed, taken out and put back', () {
      final n = TileNotifier('me', MemoryCopy());
      expect(n.fresh, isTrue);
      n
        ..put(Whose.mine, cash)
        ..put(Whose.mine, gold, gram: gram)
        ..put(Whose.ours, egp);
      n.put(Whose.mine, TinItem(id: 'c', kind: TinKind.cash, amount: 9000, cur: 'SAR', day: cash.day));
      expect(TileNotifier('me', MemoryCopy()).state.mine.total(), {'SAR': 9000 + 7000});
      expect(TileNotifier('other', MemoryCopy()).state.empty, isTrue, reason: 'another account on this phone');
      final undo = n.remove(Whose.mine, 'c');
      expect(n.state.mine.items.single.id, 'g');
      undo();
      undo();
      expect([for (final i in n.state.mine.items) i.id], ['c', 'g']);
      n.price(Whose.mine, grams: {21: const GramPrice(510, '2027-01-02', 'SAR')}, now: now);
      expect(n.state.mine.total(TinKind.gold), {'SAR': 7140});
      expect(n.state.ours.grams, isEmpty);
    });

    test('never goes up with the account\'s backup, nor comes down with it', () async {
      TileNotifier('me', MemoryCopy())
        ..put(Whose.mine, cash)
        ..label(Whose.ours, 'سر');
      // even if a copy is found among the documents
      Hive.box('user_docs').put('me_tile', jsonEncode({'updatedAt': '2027-01-01T00:00:00', 'data': {'x': 1}}));
      final cloud = FakeRemote();
      await CloudBackup('me', cloud).sync();
      final sent = jsonEncode([for (final e in cloud.docRows.entries) [e.key, e.value.content]]);
      expect(cloud.docRows.keys, isNot(contains('tile')));
      expect(sent, isNot(contains('12000')));
      expect(sent, isNot(contains('سر')));
      cloud.docRows['tile'] = (content: {'mine': {}}, updatedAt: DateTime(2030));
      await Hive.box('user_docs').clear();
      await CloudBackup('me', cloud).sync();
      expect(Hive.box('user_docs').get('me_tile'), isNull);
      expect(cloud.docRows['tile'], isNotNull, reason: 'and the copy is not taken for something to delete');
    });

    test('a copy is kept only when asked for, follows the changes, and can be taken off', () async {
      final cloud = MemoryCopy(), n = TileNotifier('me', cloud)..put(Whose.mine, cash);
      await n.sendCopy();
      expect(cloud.writes, 0);
      cloud.offline = true;
      await expectLater(n.keepCopy(), throwsA(isA<SocketException>()));
      expect(n.state.copy, isFalse, reason: 'not said to be there while it is not');
      cloud.offline = false;
      await n.keepCopy();
      expect(Tin.read(cloud.kept!['mine']).total(), {'SAR': 12000});
      // a change without a connection waits, and goes with the next try
      cloud.offline = true;
      n.put(Whose.mine, egp);
      await n.sendCopy();
      expect((n.state.copy, n.state.waits), (true, true));
      cloud.offline = false;
      await n.sendCopy();
      expect(n.state.waits, isFalse);
      expect(Tin.read(cloud.kept!['mine']).items.length, 2);
      // a new phone
      await Hive.box('settings').delete('tile_me');
      final fresh = TileNotifier('me', cloud);
      expect(await fresh.bringBack(), isTrue);
      expect(fresh.state.mine.items.length, 2);
      expect(fresh.state.copy, isTrue);
      expect(await fresh.bringBack(), isFalse, reason: 'never over what is there');
      await fresh.dropCopy();
      expect(cloud.kept, isNull);
      expect(fresh.state.mine.items.length, 2);
      expect(TileNotifier('me', cloud).state.copy, isFalse);
      n.dispose();
      fresh.dispose();
    });

    test('goes with a deleted account; another account\'s stays', () async {
      TileNotifier('me', MemoryCopy()).put(Whose.mine, cash);
      TileNotifier('guest', MemoryCopy()).put(Whose.mine, cash);
      TileNotifier('other', MemoryCopy()).put(Whose.mine, cash);
      await wipePhoneData('me');
      expect(Hive.box('settings').get('tile_me'), isNull);
      expect(Hive.box('settings').get('tile_guest'), isNull);
      expect(Hive.box('settings').get('tile_other'), isNotNull);
    });

    test('nothing that talks reads it', () {
      for (final dir in ['lib/logic', 'lib/services', 'lib/providers', 'supabase', 'lib/screens']) {
        for (final f in Directory(dir).listSync(recursive: true).whereType<File>()) {
          if (f.path.endsWith('tile_copy.dart') || !RegExp(r'\.(dart|ts)$').hasMatch(f.path)) continue;
          expect(f.readAsStringSync(), isNot(contains('tileProvider')), reason: f.path);
        }
      }
    });
  });

  late FakeLock lock;
  late MemoryCopy copy;
  Future<ProviderContainer> open(WidgetTester t, {UserRole role = UserRole.adultMale, Size size = const Size(390, 844), double text = 1, bool still = true, DateTime? at}) async {
    lock = FakeLock();
    copy = MemoryCopy();
    final day = at ?? now;
    Hive.box('settings').putAll({'userRole': role.index, 'companionName': 'مروان'});
    t.platformDispatcher
      ..textScaleFactorTestValue = text
      ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(disableAnimations: still);
    addTearDown(t.platformDispatcher.clearAllTestValues);
    t.view.physicalSize = size * 3;
    t.view.devicePixelRatio = 3;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: [
        ...clockAt(day),
        currentDateProvider.overrideWith((ref) => day),
        nextStepsProvider.overrideWith((ref) => const []),
        familyBackendProvider.overrideWithValue(MemoryFamilyBackend()),
        phoneLockProvider.overrideWithValue(lock),
        tileRemoteProvider.overrideWithValue(copy),
      ],
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: 'ar'),
        locale: const Locale('ar'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: const HomeShell(),
      ),
    ));
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
    return ProviderScope.containerOf(t.element(find.byType(Scaffold).first));
  }

  Future<void> wait(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 300));
    }
  }

  Future<void> close(WidgetTester t) async {
    Supabase.instance.client.auth.stopAutoRefresh(); // begun again by coming back to the app
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 30));
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pump();
    await t.tap(f);
    await wait(t, 2);
  }

  Finder key(String k) => find.byKey(ValueKey(k));
  Future<void> go(WidgetTester t, ProviderContainer c) async {
    c.read(roomPageProvider.notifier).state = 'tile';
    await wait(t, 7);
  }

  group('its page', () {
    testWidgets('stays shut until the phone says it is them', (t) async {
      final c = await open(t);
      c.read(tileProvider.notifier).put(Whose.mine, cash);
      lock.says = LockSaid.no;
      await go(t, c);
      expect(lock.asked, 1, reason: 'asked by itself, once');
      expect(c.read(tileViewProvider).open, isFalse);
      expect(find.text(ar('not')), findsOneWidget);
      expect(find.text('12,000 ريال'), findsNothing);
      expect(find.text(ar.kind(TinKind.cash)), findsNothing, reason: 'not even what is in it');
      await wait(t, 10);
      expect(lock.asked, 1);
      lock.says = LockSaid.yes;
      await tap(t, find.text(ar('open')));
      expect(c.read(tileViewProvider).open, isTrue);
      expect(key('kind cash'), findsOneWidget);
      // out of sight, it's shut again
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await t.pump();
      expect(c.read(tileViewProvider).open, isFalse);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await wait(t, 2);
      expect(key('kind cash'), findsNothing);
      // and so it is after leaving
      c.read(roomPageProvider.notifier).state = 'room';
      await wait(t);
      expect(c.read(tileViewProvider).open, isFalse);
      expect(lock.secrets, [true, false], reason: 'screenshots are kept off only here');
      await close(t);
    });

    testWidgets('a phone without a lock opens, and is told so', (t) async {
      final c = await open(t);
      c.read(tileProvider.notifier).put(Whose.mine, cash);
      lock.says = LockSaid.none;
      await go(t, c);
      expect(c.read(tileViewProvider).open, isTrue);
      expect(find.text(ar('noLock')), findsOneWidget);
      expect(find.text('12,000 ريال'), findsNothing, reason: 'the amounts are still rubbed out');
      await close(t);
    });

    testWidgets('gold goes in, is seen only under the finger, is changed, taken out and brought back', (t) async {
      final c = await open(t);
      await go(t, c);
      expect(find.text(ar('which')), findsOneWidget);
      await tap(t, find.text(ar('mine')).last);
      await tap(t, find.text(ar.kind(TinKind.gold)).last);
      // what's missing is said
      await tap(t, key('save'));
      expect(find.text(ar('needWeight')), findsOneWidget);
      // a pound fills in its own weight
      await tap(t, find.text(ar('guinea')));
      await t.enterText(key('pieces'), '٣');
      await t.pump();
      expect(find.text('24'), findsNWidgets(2), reason: 'the karat to pick, and three pounds\' weight');
      await t.enterText(key('b'), '500');
      await t.pump();
      expect(find.text(ar('worth', {'m': '12,000 ريال'})), findsOneWidget);
      await tap(t, key('save'));
      final item = c.read(tileProvider).mine.items.single;
      expect((item.gold, item.pieces, item.grams, item.karat, item.day), (GoldKind.guinea, 3, 24.0, 21, '2027-01-02'));
      expect(find.text('3 جنيهات'), findsOneWidget);
      expect(find.textContaining('12,000'), findsNothing);
      expect(find.textContaining('24 '), findsNothing, reason: 'its weight would give it away');
      // held, and let go
      final hold = find.text(ar('hold'));
      await t.ensureVisible(hold);
      await t.pump();
      final finger = await t.startGesture(t.getCenter(hold));
      await t.pump(const Duration(milliseconds: 400));
      await t.pump(const Duration(milliseconds: 300));
      expect(find.text('12,000 ريال'), findsNWidgets(2));
      await finger.up();
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('12,000 ريال'), findsNothing);
      // changed
      await tap(t, key('kind gold'));
      await tap(t, key('item ${item.id}'));
      await t.enterText(key('pieces'), '2');
      await t.pump();
      await tap(t, key('save'));
      expect(c.read(tileProvider).mine.total(), {'SAR': 8000});
      expect(c.read(tileViewProvider).leaf, TileLeaf.kind);
      // taken out, and back
      await tap(t, key('item ${item.id}'));
      await tap(t, find.text(ar('takeOut')));
      expect(c.read(tileProvider).mine.empty, isTrue);
      await tap(t, find.text('تراجع'));
      expect(c.read(tileProvider).mine.total(), {'SAR': 8000});
      await close(t);
    });

    testWidgets('new prices, and the back button goes one leaf at a time', (t) async {
      final c = await open(t);
      c.read(tileProvider.notifier)
        ..put(Whose.mine, gold, gram: gram)
        ..put(Whose.mine, shares);
      await go(t, c);
      await tap(t, find.text(ar('prices')));
      await t.enterText(key('price g21'), '520');
      await t.enterText(key('price s'), '100');
      await tap(t, key('keepPrices'));
      final mine = c.read(tileProvider).mine;
      expect(mine.total(), {'SAR': 14 * 520 + 4000});
      expect((mine.grams[21]!.day, mine.items.last.priced), ('2027-01-02', '2027-01-02'));
      await tap(t, key('kind shares'));
      await t.binding.handlePopRoute();
      await wait(t, 2);
      expect(c.read(tileViewProvider).leaf, TileLeaf.tin);
      expect(find.byType(TileScene), findsOneWidget);
      await t.binding.handlePopRoute();
      await wait(t, 5);
      expect(find.byType(TileScene), findsNothing);
      // the money page opens on the spending again
      c.read(roomPageProvider.notifier).state = 'money';
      await wait(t, 6);
      expect(find.byType(TileScene), findsNothing);
      await close(t);
    });

    testWidgets('the copy is a choice, and says what it costs', (t) async {
      final c = await open(t);
      c.read(tileProvider.notifier).put(Whose.mine, cash);
      await go(t, c);
      // without an account there's nowhere to keep one
      expect(key('where'), findsNothing);
      expect(find.text(ar('onPhone')), findsOneWidget);
      c.read(tileViewProvider.notifier).state = c.read(tileViewProvider).to(TileLeaf.copy);
      await wait(t, 2);
      expect(find.text(ar('copyHow')), findsOneWidget);
      copy.offline = true;
      await tap(t, key('copyDo'));
      expect(find.text(ar('copyFail')), findsOneWidget);
      copy.offline = false;
      await tap(t, key('copyDo'));
      expect(copy.kept, isNotNull);
      expect(c.read(tileProvider).copy, isTrue);
      await close(t);
    });

    testWidgets('its zakat is for test builds until someone qualified has read it, and leaves shares out', (t) async {
      final c = await open(t);
      c.read(tileProvider.notifier)
        ..put(Whose.mine, cash)
        ..put(Whose.mine, egp)
        ..put(Whose.mine, gold, gram: gram)
        ..put(Whose.mine, shares);
      showsUnreviewed = false;
      await go(t, c);
      expect(find.text(ar('zakat')), findsNothing);
      showsUnreviewed = true;
      c.read(tileViewProvider.notifier).state = c.read(tileViewProvider).peeks(true).peeks(false);
      await wait(t, 2);
      await tap(t, find.text(ar('zakat')));
      await wait(t, 3);
      expect(find.byType(ZakatSheet), findsOneWidget);
      expect(find.text(ar('zakatShares')), findsOneWidget);
      expect(find.text(ar('zakatLeft')), findsOneWidget, reason: 'the Egyptian pounds');
      expect([for (final f in t.widgetList<TextField>(find.descendant(of: find.byType(ZakatSheet), matching: find.byType(TextField)))) f.controller!.text], ['12000', '7000', '', '', '']);
      // out of sight, the sheet goes too
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pump();
      expect(find.byType(ZakatSheet), findsNothing);
      await close(t);
    });

    testWidgets('fits a small phone with large writing, for a woman too', (t) async {
      final c = await open(t, size: const Size(360, 640), text: 1.3, role: UserRole.adultFemale);
      for (final i in const [cash, gold, shares]) {
        c.read(tileProvider.notifier)
          ..put(Whose.mine, i, gram: gram)
          ..put(Whose.ours, i);
      }
      await go(t, c);
      final v = c.read(tileViewProvider.notifier), on = v.state;
      final her = TileWords(AppLocalizations(const Locale('ar')), her: true);
      expect(find.text(her('put')), findsOneWidget);
      for (final l in TileLeaf.values) {
        for (final w in Whose.values) {
          v.state = on.to(l, whose: w, kind: TinKind.gold);
          await wait(t, 4);
          expect(t.takeException(), isNull, reason: '$l $w');
        }
      }
      await close(t);
    });
  });

  group('the room', () {
    testWidgets('has the loose tile, and touching it opens the floor', (t) async {
      final c = await open(t, still: false);
      bool tiled() => t.widgetList<CustomPaint>(find.byType(CustomPaint)).any((p) => p.painter is RoomPainter && (p.painter! as RoomPainter).tile);
      // the still room is a picture of the painter
      expect(c.read(ambienceProvider), isNotNull);
      tiled();
      final room = find.byWidgetPredicate((w) => w is GestureDetector && w.onTapUp != null && w.behavior == HitTestBehavior.opaque);
      final box = t.renderObject<RenderBox>(room.first);
      await t.tapAt(box.localToGlobal(roomTile));
      await wait(t, 9);
      expect(find.byType(TileScene), findsOneWidget);
      expect(c.read(tileViewProvider).open, isTrue);
      await close(t);
    });

    testWidgets('on a feast, with the low table by it, it opens without going through the table', (t) async {
      // the afternoon: before dhuhr the morning page covers the room, and 12:00 was past dhuhr only on a UTC clock
      final c = await open(t, still: false, at: DateTime(2027, 3, 10, 15));
      expect(roomTileClear(c.read(ambienceProvider)), isFalse);
      c.read(roomPageProvider.notifier).state = 'tile';
      await t.pump();
      await t.pump(const Duration(milliseconds: 100));
      expect(find.byType(TileScene), findsOneWidget);
      await wait(t, 6);
      await close(t);
    });

    testWidgets('a child\'s has none', (t) async {
      final c = await open(t, role: UserRole.child);
      c.read(roomPageProvider.notifier).state = 'tile';
      await wait(t, 6);
      expect(find.byType(TileScene), findsNothing);
      expect(lock.asked, 0);
      await close(t);
    });
  });
}
