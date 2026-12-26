import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_leader/logic/quran_answer.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/quran_answer.dart';

/// «الإجابة القرآنية»: one tap on a state = one curated verse.
/// flutter_accessibility_as_code: state chips and actions are Semantics
/// buttons >=48dp with spoken labels; arabic_ui: 360dp RTL, 2.0 text.
void main() {
  setUpAll(() async {
    await Hive.openBox('settings', bytes: Uint8List(0));
    await Hive.openBox('user_docs', bytes: Uint8List(0));
  });
  setUp(() async => Hive.box('settings').clear());
  test('17 states, 3-4 verses each, full references, no duplicates', () {
    expect(quranStates.length, 17);
    expect(quranVerses.length, 53);
    for (final s in quranStates) {
      final verses = versesFor(s.id);
      expect(verses.length, inInclusiveRange(3, 4), reason: s.labelAr);
      for (final v in verses) {
        expect(v.text.trim(), isNotEmpty);
        expect(v.surahAr, isNotEmpty);
        expect(v.ayah, greaterThan(0));
        expect(v.reflectionAr, isNotEmpty);
      }
    }
    // No duplicate verse ids (save/bookmark identity), and no verse
    // reused across states under a different باب.
    final ids = quranVerses.map((v) => v.id).toSet();
    expect(ids.length, quranVerses.length);
    final refs = quranVerses.map((v) => '${v.surahEn}:${v.ayah}').toSet();
    expect(refs.length, quranVerses.length);
    // The deepened states exist.
    for (final id in [
      QuranStateId.anger,
      QuranStateId.regret,
      QuranStateId.patience,
      QuranStateId.decision,
      QuranStateId.illness,
      QuranStateId.loss,
      QuranStateId.newBeginning,
    ]) {
      expect(versesFor(id).length, greaterThanOrEqualTo(3), reason: '$id');
    }
  });

  test('share text is verbatim verse + reference + Tanzil attribution', () {
    final v = versesFor(QuranStateId.anger).first;
    final text = verseShareText(v, ar: true);
    expect(text, contains(v.text));
    expect(text, contains('سورة ${v.surahAr}'));
    expect(text, contains('${v.ayah}'));
    expect(text, contains('Tanzil'));
    expect(verseById(v.id), same(v));
    expect(verseById('stale-id'), isNull);
    expect(stateOf(v).id, QuranStateId.anger);
  });

  test('mood score suggests a starting باب, never forces one', () {
    expect(suggestedStateForMoodScore(1), QuranStateId.sadness);
    expect(suggestedStateForMoodScore(2), QuranStateId.tired);
    expect(suggestedStateForMoodScore(3), isNull);
    expect(suggestedStateForMoodScore(4), QuranStateId.gratitude);
    expect(suggestedStateForMoodScore(0), isNull);
  });

  Widget host(
          {double textScale = 1.0,
          QuranStateId? initial,
          bool initialSaved = false,
          Future<void> Function(String)? onShare}) =>
      ProviderScope(
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
          locale: const Locale('ar'),
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(textScale),
              disableAnimations: true,
            ),
            child: child!,
          ),
          home: Scaffold(
              body: QuranAnswerSheet(
                  initialState: initial,
                  initialSaved: initialSaved,
                  onShare: onShare)),
        ),
      );

  void useDevice(WidgetTester tester) {
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(360, 900) * 3.0;
    addTearDown(tester.view.reset);
  }

  testWidgets(
      'one tap on a state shows a verse; another verse cycles in the باب',
      (tester) async {
    useDevice(tester);
    await tester.pumpWidget(host());
    await tester.pump();
    expect(find.text('الإجابة القرآنية'), findsOneWidget);
    expect(find.text('قلق'), findsOneWidget);

    await tester.tap(find.text('قلق'));
    await tester.pump();
    final first = versesFor(QuranStateId.anxiety).first;
    expect(find.textContaining(first.surahAr), findsWidgets);
    expect(find.text('آية أخرى'), findsOneWidget);
    expect(find.text('شاركها'), findsOneWidget);
    expect(find.textContaining('آية 1 من 3 في هذا الباب'), findsOneWidget);
    expect(find.text('احفظها'), findsOneWidget);
    // Disclaimer: companion, not a mufti; not istikhara.
    expect(find.textContaining('مش مفتي'), findsOneWidget);
    expect(find.textContaining('ليست استخارة'), findsOneWidget);

    await tester.ensureVisible(find.text('آية أخرى'));
    await tester.tap(find.text('آية أخرى'));
    await tester.pump();
    final second = versesFor(QuranStateId.anxiety)[1];
    expect(find.textContaining(second.surahAr), findsWidgets);

    await tester.ensureVisible(find.text('احفظها'));
    await tester.tap(find.text('احفظها'));
    await tester.pump();
    expect(find.text('محفوظة'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('share sends verbatim text; saved list shows and deletes',
      (tester) async {
    useDevice(tester);
    String? shared;
    await tester.pumpWidget(host(
        initial: QuranStateId.anger, onShare: (text) async => shared = text));
    await tester.pump();
    final verse = versesFor(QuranStateId.anger).first;
    expect(find.textContaining('حالتك: غضب'), findsOneWidget);

    await tester.ensureVisible(find.text('شاركها'));
    await tester.tap(find.text('شاركها'));
    await tester.pump();
    expect(shared, isNotNull);
    expect(shared, contains(verse.text));
    expect(shared, contains('Tanzil'));

    await tester.ensureVisible(find.text('احفظها'));
    await tester.tap(find.text('احفظها'));
    await tester.pump();
    expect(find.text('محفوظة'), findsOneWidget);

    await tester.ensureVisible(find.textContaining('آياتي المحفوظة'));
    await tester.tap(find.textContaining('آياتي المحفوظة'));
    await tester.pump();
    expect(find.textContaining('باب: غضب'), findsOneWidget);
    expect(find.text('احذفها'), findsOneWidget);

    await tester.ensureVisible(find.text('احذفها'));
    await tester.tap(find.text('احذفها'));
    await tester.pump();
    expect(find.textContaining('لسه ما حفظتش آيات'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('saved list empty state offers browsing states', (tester) async {
    useDevice(tester);
    await tester.pumpWidget(host(initialSaved: true));
    await tester.pump();
    expect(find.textContaining('لسه ما حفظتش آيات'), findsOneWidget);
    expect(find.text('رجوع للحالات'), findsOneWidget);
    await tester.tap(find.text('رجوع للحالات'));
    await tester.pump();
    expect(find.text('قلق'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet at 360dp, Arabic RTL, 2.0 text — no overflow',
      (tester) async {
    useDevice(tester);
    await tester
        .pumpWidget(host(textScale: 2.0, initial: QuranStateId.anxiety));
    await tester.pump();
    expect(find.byType(QuranAnswerSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
