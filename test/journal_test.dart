import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/journal.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/ink.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/doodles/ink_paper.dart';
import 'package:muslim_leader/widgets/room/journal_page.dart';

import 'helpers/test_helper.dart';

class FakeAccount implements JournalRemote {
  final rows = <String, (JournalDay, DateTime)>{};
  bool offline = false;
  int writes = 0;
  void _reach() => offline ? throw Exception('offline') : null;

  @override
  Future<Map<String, DateTime>> days() async {
    _reach();
    return {for (final e in rows.entries) e.key: e.value.$2};
  }

  @override
  Future<JournalDay?> read(String day) async {
    _reach();
    return rows[day]?.$1;
  }

  @override
  Future<DateTime> write(String day, JournalDay page) async {
    _reach();
    final at = DateTime.utc(2026).add(Duration(seconds: ++writes));
    rows[day] = (page, at);
    return at;
  }

  @override
  Future<void> clear() async {
    _reach();
    rows.clear();
  }
}

JournalPiece piece(String id, String text, [int minute = 0]) => JournalPiece(id: id, at: DateTime(2026, 12, 27, 9), edited: DateTime.utc(2026, 12, 27, 9, minute), text: text);

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await initializeDateFormatting();
    await openTestBoxes();
  });
  setUp(() async {
    await Hive.box('journal').clear();
    await Hive.box('settings').clear();
  });
  tearDownAll(Hive.close);

  group('its pages', () {
    test('are read again as they were written', () {
      JournalNotifier('u', null).put('2026-12-27', piece('a', 'كلام'));
      final again = JournalNotifier('u', null);
      expect(again.on('2026-12-27').single.text, 'كلام');
      expect(JournalNotifier('someone else', null).state, isEmpty);
    });

    test('merge without losing or bringing back anything', () {
      final phone = JournalDay([piece('a', 'old'), piece('b', 'phone only')], {'c'});
      final there = JournalDay([piece('a', 'new', 5), piece('c', 'rubbed out on the phone')]);
      for (final both in [phone.merge(there), there.merge(phone)]) {
        expect({for (final p in both.pieces) p.id: p.text}, {'a': 'new', 'b': 'phone only'});
        expect(both.gone, {'c'});
      }
    });
  });

  group('the copy in the account', () {
    test('is made only when asked for', () async {
      final account = FakeAccount(), journal = JournalNotifier('u', account)..put('2026-12-27', piece('a', 'x'));
      await journal.sync();
      expect(account.rows, isEmpty);
      expect(await journal.keepCopy(true), isTrue);
      expect(account.rows.keys, ['2026-12-27']);
      await journal.sync();
      expect(account.writes, 1); // nothing changed, nothing sent
    });

    test('comes back on a new phone, and what was rubbed out stays out', () async {
      final account = FakeAccount(), old = JournalNotifier('u', account)..put('2026-12-26', piece('a', 'x'))..put('2026-12-26', piece('b', 'y'));
      await old.keepCopy(true);
      await Hive.box('journal').clear();
      final fresh = JournalNotifier('u', account);
      await fresh.sync();
      expect(fresh.on('2026-12-26'), hasLength(2));
      fresh.remove('2026-12-26', 'a');
      await fresh.sync();
      await old.sync();
      expect(old.on('2026-12-26').single.id, 'b');
      fresh.dispose();
    });

    test('is taken away, and the phone keeps its pages', () async {
      final account = FakeAccount(), journal = JournalNotifier('u', account)..put('2026-12-27', piece('a', 'x'));
      await journal.keepCopy(true);
      account.offline = true;
      expect(await journal.keepCopy(false), isFalse);
      expect(journal.copied, isTrue); // still there, so it still says so
      account.offline = false;
      expect(await journal.keepCopy(false), isTrue);
      expect(account.rows, isEmpty);
      expect(journal.on('2026-12-27'), hasLength(1));
      expect(await journal.keepCopy(true), isTrue);
      expect(account.rows, hasLength(1));
    });

    test('waits for a connection', () async {
      final account = FakeAccount()..offline = true, journal = JournalNotifier('u', account)..put('2026-12-27', piece('a', 'x'));
      expect(await journal.keepCopy(true), isFalse);
      account.offline = false;
      expect(await journal.sync(), isTrue);
      expect(account.rows, hasLength(1));
    });
  });

  group('the page', () {
    final now = DateTime(2026, 12, 27, 21), l10n = AppLocalizations(const Locale('en'));
    Future<ProviderContainer> open(WidgetTester tester, {bool dark = false, double text = 1}) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(ProviderScope(
        overrides: [...clockAt(now), journalDayProvider.overrideWith((ref) => DateUtils.dateOnly(now)), journalRemoteProvider.overrideWithValue(null)],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          darkTheme: ThemeData.dark(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          supportedLocales: const [Locale('en'), Locale('ar')],
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(text)), child: child!),
          home: const Scaffold(body: Padding(padding: EdgeInsets.all(20), child: JournalPage())),
        ),
      ));
      await tester.pump(const Duration(seconds: 3));
      return ProviderScope.containerOf(tester.element(find.byType(JournalPage)));
    }

    List<JournalPiece> kept(ProviderContainer c) => c.read(journalProvider.notifier).on(dayKey(now));

    testWidgets('keeps what is typed, even if it is closed without a word', (tester) async {
      final c = await open(tester);
      await tester.tap(find.text(l10n.get('journalTyped')));
      await tester.pump();
      await tester.enterText(find.byType(TextField), 'A long day');
      c.read(journalWritingProvider.notifier).state = null; // as going elsewhere does
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(kept(c).single.text, 'A long day');

      // a tap goes on with it, and emptied it is gone
      await tester.tap(find.bySemanticsLabel('A long day').last);
      await tester.pump();
      await tester.enterText(find.byType(TextField), ' ');
      await tester.tap(find.text(l10n.get('journalDone')));
      await tester.pump(const Duration(seconds: 1));
      expect(kept(c), isEmpty);
    });

    testWidgets('opened and closed, nothing is kept', (tester) async {
      final c = await open(tester);
      for (final way in ['journalTyped', 'journalByHand']) {
        await tester.tap(find.text(l10n.get(way)));
        await tester.pump();
        await tester.tap(find.text(l10n.get('journalDone')));
        await tester.pump(const Duration(seconds: 1));
      }
      expect(kept(c), isEmpty);
    });

    for (final dark in [false, true]) {
      testWidgets('is written by hand${dark ? ' on dark paper' : ''}', (tester) async {
        final c = await open(tester, dark: dark);
        await tester.tap(find.text(l10n.get('journalByHand')));
        await tester.pump();
        final paper = tester.getTopLeft(find.byType(InkPaper));
        Future<void> line(double y) async {
          final g = await tester.startGesture(paper + Offset(40, y));
          for (var i = 0; i < 6; i++) {
            await g.moveBy(const Offset(20, 4));
          }
          await g.up();
          await tester.pump();
        }

        await line(60);
        await line(110);
        await tester.tap(find.bySemanticsLabel(l10n.get('undo')));
        await tester.tap(find.bySemanticsLabel(l10n.get('journalInk2')));
        await tester.pump();
        await line(160);

        // two fingers move the page, and leave no line on it
        final a = await tester.startGesture(paper + const Offset(80, 260), pointer: 7), b = await tester.startGesture(paper + const Offset(160, 260), pointer: 8);
        for (var i = 0; i < 5; i++) {
          await a.moveBy(const Offset(0, -20));
          await b.moveBy(const Offset(0, -20));
        }
        await a.up();
        await b.up();
        await tester.pump(const Duration(milliseconds: 200));
        await tester.pump(const Duration(seconds: 1));
        final offset = tester.state<ScrollableState>(find.byType(Scrollable).first).position.pixels;
        expect(offset, greaterThan(50));
        expect(offset % 36, 0); // the writing is on the lines again

        await tester.tap(find.text(l10n.get('journalDone')));
        await tester.pump(const Duration(seconds: 1));
        final ink = Strokes.read(kept(c).single.ink);
        expect([for (final s in ink) s.color], const [Color(0xFF2A3350), Color(0xFFC2485A)]); // kept as light paper has it
        expect(find.byType(InkPicture), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('goes back to earlier days, never to tomorrow', (tester) async {
      Hive.box('settings').put('locale', 'en');
      final c = await open(tester, text: 1.6);
      c.read(journalProvider.notifier)
        ..put('2026-12-20', piece('a', 'That Sunday'))
        ..put('2026-11-02', piece('b', 'In November'));
      await tester.pump();
      await tester.tap(find.bySemanticsLabel(l10n.get('journalAfter')), warnIfMissed: false);
      await tester.pump();
      expect(c.read(journalDayProvider), DateTime(2026, 12, 27));
      await tester.tap(find.bySemanticsLabel(l10n.get('journalBefore')));
      await tester.pump();
      expect(c.read(journalDayProvider), DateTime(2026, 12, 26));
      await tester.tap(find.text(l10n.get('journalAll')));
      await tester.pump();
      await tester.tap(find.text('In November'));
      await tester.pump(const Duration(seconds: 1));
      expect(c.read(journalDayProvider), DateTime(2026, 11, 2));
      expect(tester.takeException(), isNull);
    });
  });
}
