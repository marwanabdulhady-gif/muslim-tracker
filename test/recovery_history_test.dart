import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/recovery_engine.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/recovery_provider.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/recovery/recovery_history.dart';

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

  RecoveryEvent event(String id, DateTime at) => RecoveryEvent(
        id: id,
        at: at,
        cause: RecoveryCause.tired,
        obstacleTags: const ['future_worry'],
        halt: const [HaltState.tired],
        actionKey: 'recoveryActionRest',
      );

  Future<void> seed(List<RecoveryEvent> events) async {
    await Hive.box('settings').put(
          recoveryStorageKey,
          RecoveryLog(events: events).toMap(),
        );
  }

  List<dynamic> savedEvents() {
    final raw = Hive.box('settings').get(recoveryStorageKey);
    if (raw is! Map) return <dynamic>[];
    final events = raw['events'];
    return events is List ? events : <dynamic>[];
  }

  Future<void> settleDialog(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 300));
  }

  Future<void> tapDialogButton(WidgetTester tester, Type buttonType, String label) async {
    final finder = find.widgetWithText(buttonType, label);
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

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
          home: const Scaffold(
            body: SingleChildScrollView(child: RecoveryHistorySheet()),
          ),
        ),
      );

  testWidgets('history shows the saved action, cause, and chosen labels', (tester) async {
    final at = DateTime(2026, 12, 25, 14, 30);
    await seed([event('one', at)]);
    await tester.pumpWidget(host());
    await tester.pump();

    expect(find.text('Private recovery history'), findsOneWidget);
    expect(find.text('Only on this phone, and excluded from cloud backup.'), findsOneWidget);
    expect(find.text('Take a short rest, then choose the smallest step.'), findsOneWidget);
    expect(find.text('Cause: Tired'), findsOneWidget);
    expect(find.text('Chosen labels: Future worry · Tired'), findsOneWidget);
    final historyContext = tester.element(find.byType(RecoveryHistorySheet));
    final expectedDate = MaterialLocalizations.of(historyContext).formatMediumDate(at);
    expect(find.textContaining(expectedDate), findsOneWidget);
    expect(find.text('recoveryHistoryTitle'), findsNothing);
  });

  testWidgets('removing one event requires confirmation and can be canceled', (tester) async {
    await seed([event('one', DateTime(2026, 12, 25, 14, 30))]);
    await tester.pumpWidget(host());
    await tester.pump();

    await tester.tap(find.widgetWithText(TextButton, 'Remove'));
    await tester.pumpAndSettle();
    expect(find.text('Remove this recovery step?'), findsOneWidget);

    await tapDialogButton(tester, TextButton, 'Cancel');
    await settleDialog(tester);
    expect(find.byType(AlertDialog), findsNothing);
    expect(savedEvents(), hasLength(1));

    await tester.tap(find.widgetWithText(TextButton, 'Remove'));
    await tester.pumpAndSettle();
    await tapDialogButton(tester, FilledButton, 'Remove');
    await settleDialog(tester);

    expect(savedEvents(), isEmpty);
    expect(find.text('No recovery steps saved yet.'), findsOneWidget);
  });

  testWidgets('clearing history requires confirmation and leaves an empty local log', (tester) async {
    await seed([
      event('one', DateTime(2026, 12, 25, 14, 30)),
      event('two', DateTime(2026, 12, 24, 14, 30)),
    ]);
    await tester.pumpWidget(host());
    await tester.pump();

    await tester.tap(find.widgetWithText(TextButton, 'Clear history'));
    await tester.pumpAndSettle();
    expect(find.text('Clear recovery history?'), findsOneWidget);
    await tapDialogButton(tester, FilledButton, 'Clear history');
    await settleDialog(tester);

    expect(savedEvents(), isEmpty);
    expect(find.text('No recovery steps saved yet.'), findsOneWidget);
  });

  testWidgets('the history is localized in Arabic', (tester) async {
    await seed([event('one', DateTime(2026, 12, 25, 14, 30))]);
    await tester.pumpWidget(host(lang: 'ar'));
    await tester.pump();

    expect(find.text('سجل التعافي الخصوصي'), findsOneWidget);
    expect(find.text('خدي راحة قصيرة، وبعدها اختاري أصغر خطوة.'), findsOneWidget);
    expect(find.text('السبب: تعب'), findsOneWidget);
    expect(find.text('التسميات اللي اخترتيها: الهم · تعب'), findsOneWidget);
    expect(find.text('recoveryHistoryTitle'), findsNothing);
  });
}
