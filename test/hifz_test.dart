import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/coach_tone.dart';
import 'package:muslim_leader/logic/hifz.dart';
import 'package:muslim_leader/logic/light_day.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/hifz_card.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting();
    await openTestBoxes();
  });
  setUp(() => Hive.box('settings').clear());

  final day = DateTime(2026, 12, 26, 9);
  DateTime after(int n) => DateTime(2026, 12, 26 + n, 9);

  test('114 surahs and 6236 verses, each name beside its own count', () {
    expect((ayahCounts.length, surahNames.length), (114, 114));
    expect(ayahCounts.reduce((a, b) => a + b), 6236);
    for (final (n, name, verses) in const [(1, 'الفاتحة', 7), (2, 'البقرة', 286), (18, 'الكهف', 110), (36, 'يس', 83), (67, 'الملك', 30), (103, 'العصر', 3), (114, 'الناس', 6)]) {
      expect((surahNames[n - 1].ar, ayahCounts[n - 1]), (name, verses));
    }
  });

  group('learning', () {
    test('a portion a day, the last one shorter, and the surah ends by itself', () {
      var h = const Hifz().start(67, 7);
      expect((h.newOn(day), h.daysLeft), ((1, 7), 5));
      h = h.learn(day);
      expect((h.newOn(day), h.doneOn(day), h.doneOn(after(1))), (null, 1, 0));
      expect(h.learn(day).parts.length, 1);
      for (var i = 1; i < 4; i++) {
        h = h.learn(after(i));
      }
      expect(h.newOn(after(4)), (29, 30));
      h = h.learn(after(4));
      expect((h.surah, h.whole(67), h.learnedIn(67)), (null, true, 30));
    });

    test('days away cost nothing: the same portion waits', () {
      final h = const Hifz().start(67, 5).learn(day);
      expect(h.newOn(after(20)), (6, 10));
    });

    test('a paused surah goes on from where it was', () {
      final h = const Hifz().start(67, 5).learn(day).stop().start(112, 1).start(67, 3);
      expect(h.newOn(after(1)), (6, 8));
      expect(h.learnedIn(67), 5);
    });

    test('a surah known whole is not started again', () {
      final h = const Hifz().start(108, 3).learn(day);
      expect(h.start(108, 3).surah, isNull);
    });
  });

  group('reviewing', () {
    test('comes back later each time it is firm, and tomorrow when it is not', () {
      var h = const Hifz().start(108, 3).learn(day);
      expect(h.waiting(day), isEmpty);
      var now = after(1);
      for (final gap in [3, 7, 14, 30, 60, 60]) {
        h = h.review(h.waiting(now).single, now, firm: true);
        final next = DateTime(now.year, now.month, now.day + gap, 9);
        expect(h.parts.single.due, dayKey(next));
        now = next;
      }
      expect(h.parts.single.strength, 1);
      h = h.review(h.parts.single, now, firm: false);
      expect((h.parts.single.step, h.parts.single.due), (0, dayKey(DateTime(now.year, now.month, now.day + 1))));
    });

    test('three a day however many wait, the longest waiting first; more only when asked', () {
      var h = const Hifz();
      for (final s in [114, 113, 112, 111, 110]) {
        h = h.know(s, day);
      }
      final now = after(30);
      expect([for (final p in h.reviewsOn(now)) p.surah], [114, 113, 112]);
      for (var i = 0; i < 3; i++) {
        h = h.review(h.reviewsOn(now).first, now, firm: true);
      }
      expect((h.reviewsOn(now).length, h.waiting(now).length, h.doneFor(now)), (0, 2, true));
      expect(h.reviewsOn(now, more: 1).single.surah, 111);
    });

    test('surahs known from before come up one a day, long ones in pieces', () {
      final h = const Hifz().know(67, day).know(114, day);
      expect([for (final p in h.parts) (p.surah, p.from, p.to)], [(67, 1, 15), (67, 16, 30), (114, 1, 6)]);
      expect([for (final p in h.parts) p.due], [for (var i = 1; i < 4; i++) dayKey(after(i))]);
      expect(h.know(67, day).parts.length, 3);
      for (var s = 1; s <= 114; s++) {
        expect(const Hifz().know(s, day).whole(s), isTrue, reason: '$s');
      }
    });

    test('small parts side by side become one once they are firm, and no verse is lost', () {
      var h = const Hifz().start(67, 3);
      for (var i = 0; i < 200; i++) {
        h = h.learn(after(i));
        for (final p in h.reviewsOn(after(i))) {
          if (h.parts.contains(p)) h = h.review(p, after(i), firm: true);
        }
      }
      expect(h.whole(67), isTrue);
      expect(h.parts.length, lessThan(10));
      final verses = [for (final p in h.parts) for (var v = p.from; v <= p.to; v++) v]..sort();
      expect(verses, [for (var v = 1; v <= 30; v++) v]);
      expect(h.parts.every((p) => p.length <= 15), isTrue);
    });
  });

  test('kept, backed up, and read back; nonsense is dropped', () {
    final h = const Hifz().know(114, day).start(67, 5).learn(day).remind(1230);
    HifzNotifier().set(h);
    expect(HifzNotifier().state.toJson(), h.toJson());
    expect(CloudBackup.isBackedUp(HifzNotifier.key), isTrue);
    expect(Hifz.read('x').isEmpty, isTrue);
    expect(
        Hifz.read({
          'surah': 400,
          'perDay': 0,
          'parts': [
            {'s': 114, 'a': 1, 'b': 9, 'step': 0, 'due': '2026-12-26'},
            3,
          ],
        }).isEmpty,
        isTrue);
  });

  test('reminded only on days with something to do, never on a light day; kind when it is left', () {
    final h = const Hifz().start(67, 5).learn(day).remind(20 * 60);
    expect(hifzReminders(h, day, const {}), {DateTime(2026, 12, 27, 20), DateTime(2026, 12, 28, 20)});
    expect(hifzReminders(h, day, {'2026-12-27'}), {DateTime(2026, 12, 28, 20)});
    expect(hifzReminders(h.remind(null), day, const {}), isEmpty);
    expect(mayBeExcused('hifz'), isTrue);
    expect(LightDays.keeps('hifz'), isFalse);
  });

  test('Arabic counts days and verses its own way', () {
    expect([for (final n in [1, 2, 3, 10, 11, 100, 103]) countOf(n, 'ar', of: dayWords)], ['يوم واحد', 'يومين', '3 أيام', '10 أيام', '11 يوم', '100 يوم', '103 أيام']);
    expect([countOf(1, 'en', of: ayahWords), countOf(4, 'en', of: ayahWords)], ['1 verse', '4 verses']);
  });

  Future<void> open(WidgetTester t, Widget home, {DateTime? at, String lang = 'ar', UserRole role = UserRole.adultMale}) async {
    Hive.box('settings').putAll({'locale': lang, 'userRole': role.index});
    t.view..physicalSize = const Size(320, 2600)..devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(
      overrides: clockAt(at ?? day),
      child: MaterialApp(
        theme: AppThemes.getTheme(role, lang: lang),
        locale: Locale(lang),
        supportedLocales: const [Locale('ar'), Locale('en')],
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        home: home,
      ),
    ));
    await t.pump(const Duration(seconds: 1));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 12));
  }

  testWidgets('from choosing a surah to learning today’s verses, with an undo', (t) async {
    await open(t, const Scaffold(body: SingleChildScrollView(child: HifzCard())));
    await t.tap(find.text('أبدأ سورة'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await t.enterText(find.byType(TextField), 'اخلاص');
    await t.pump();
    await t.tap(find.text('الإخلاص'));
    await t.pump();
    expect(find.textContaining('هتخلّص الإخلاص في يومين'), findsOneWidget);
    await t.tap(find.text('يلا نبدأ'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(find.text('من آية 1 لآية 3'), findsOneWidget);
    await t.tap(find.text('حفظتهم'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    expect(HifzNotifier().state.learnedIn(112), 3);
    await t.tap(find.text('تراجع'));
    await t.pump(const Duration(seconds: 1));
    expect(HifzNotifier().state.learnedIn(112), 0);
    expect(find.text('حفظتهم'), findsOneWidget);
    await close(t);
  });

  testWidgets('a review answered «needs work» comes back tomorrow', (t) async {
    HifzNotifier().set(const Hifz().know(114, day));
    await open(t, const Scaffold(body: SingleChildScrollView(child: HifzCard())), at: after(1), role: UserRole.adultFemale);
    expect(find.text('اقفلي المصحف وسمّعيها لنفسك أو لحد جنبك'), findsOneWidget);
    await t.tap(find.text('محتاجة تثبيت'));
    await t.pump();
    expect(find.text('ولا يهمك، نرجع لها بكرة'), findsOneWidget);
    expect(HifzNotifier().state.parts.single.due, dayKey(after(2)));
    await close(t);
  });

  for (final lang in ['ar', 'en']) {
    testWidgets('fits a narrow phone ($lang)', (t) async {
      var h = const Hifz().start(2, 10).learn(day);
      for (var s = 60; s < 90; s++) {
        h = h.know(s, day);
      }
      HifzNotifier().set(h);
      await open(t, const Scaffold(body: SingleChildScrollView(child: HifzCard())), at: after(9), lang: lang);
      expect(t.takeException(), isNull);
      await open(t, const SurahPicker(known: true), lang: lang);
      expect(t.takeException(), isNull);
      await close(t);
    });
  }
}
