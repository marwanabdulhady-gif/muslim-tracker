import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/weekly_engine_provider.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/weekly/weekly_review_sheet.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await openTestBoxes();
  });

  setUp(() async {
    await Hive.box('settings').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Widget host({String lang = 'en'}) => ProviderScope(
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultFemale, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: Scaffold(
            body: SingleChildScrollView(
              child: WeeklyReviewSheet(weekStart: DateTime(2026, 12, 26)),
            ),
          ),
        ),
      );

  Future<void> tap(WidgetTester tester, String text) async {
    final finder = find.text(text);
    expect(finder, findsOneWidget, reason: 'expected one visible “$text”');
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  testWidgets('week start and the three-priority ceiling are real controls', (tester) async {
    await tester.pumpWidget(host());
    await tester.pump();

    await tap(tester, 'Sunday');
    expect(Hive.box('settings').get('weekStartDay'), 'sunday');

    await tap(tester, 'Keep prayers visible');
    await tap(tester, 'Make room for Quran');
    await tap(tester, 'Care for family');
    final raw = Hive.box('settings').get('weeklyPlan');
    expect(raw, isA<Map>());
    final plan = Map<String, dynamic>.from(raw as Map);
    expect(plan['corePriorities'], hasLength(3));

    // The fourth option is disabled at the ceiling, so tapping it cannot add a
    // fourth commitment behind the user's back.
    final fourth = find.text('Learn something small');
    await tester.ensureVisible(fourth);
    await tester.tap(fourth, warnIfMissed: false);
    await tester.pump();
    final after = Map<String, dynamic>.from(Hive.box('settings').get('weeklyPlan') as Map);
    expect(after['corePriorities'], hasLength(3));
    expect(after['corePriorities'], isNot(contains('knowledge')));
  });

  testWidgets('the reflection timer runs, pauses, and leaves no timer behind', (tester) async {
    await tester.pumpWidget(host());
    await tester.pump();
    expect(find.text('30:00'), findsOneWidget);

    await tap(tester, 'Start 30 minutes');
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('29:59'), findsOneWidget);

    await tap(tester, 'Pause');
    expect(find.text('Continue'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('29:59'), findsOneWidget);

    // Disposing the page cancels the periodic timer rather than leaving it
    // running against a dead widget tree.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
