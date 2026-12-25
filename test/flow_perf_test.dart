import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';

import 'helpers/test_helper.dart';

/// Flow-cost + rebuild-scope pins (product_engineer_flow_audit +
/// flutter_performance): repeat-last-expense is one tap with undo, the
/// keyboard Done key saves, and money surfaces no longer rebuild on
/// doc writes they never render.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Widget host(Widget child) => ProviderScope(
        overrides: [userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultMale))],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          home: Scaffold(body: child),
        ),
      );

  test('expense slice does not emit on writes the panel never renders', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    var emissions = 0;
    final sub = container.listen(expensePanelSliceProvider, (prev, next) => emissions++);
    addTearDown(sub.close);

    final n = container.read(expensesProvider.notifier);
    // Unrelated doc writes: SMS snooze + learned merchants.
    n.snoozeSmsUntil(DateTime(2026, 12, 26));
    n.learnMerchants({'Uber': 'transport'});
    container.read(expensePanelSliceProvider); // flush any pending recompute
    expect(emissions, 0, reason: 'panel/summary must not rebuild for these');

    // A rendered change emits exactly once.
    n.add('2026-12-25', 17, category: 'transport', note: 'slice-probe');
    expect(container.read(expensePanelSliceProvider).items.last.note, 'slice-probe');
    expect(emissions, 1);
  });

  testWidgets('repeat last expense: one tap, exact copy, undo removes it', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(const SingleChildScrollView(child: ExpensePanel())));
    await tester.pump(const Duration(milliseconds: 300));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    final n = container.read(expensesProvider.notifier);
    final today = dayKey(DateTime.now());
    // Seed a bank-sourced expense: the repeat must be manual, no fingerprint.
    n.add('2020-01-01', 33, category: 'transport', note: 'repeat-probe', source: 'sms', ref: 'fp-probe');
    await tester.pump();
    final before = container.read(expensesProvider).items.length;

    // The label states exactly what one tap records — nothing hidden.
    expect(find.textContaining('Repeat 33'), findsOneWidget);
    expect(find.textContaining('repeat-probe'), findsWidgets);

    await tester.tap(find.byKey(const ValueKey('repeat-last-expense')));
    await tester.pumpAndSettle();
    final items = container.read(expensesProvider).items;
    expect(items.length, before + 1);
    expect(items.last.day, today);
    expect(items.last.amount, 33);
    expect(items.last.category, 'transport');
    expect(items.last.note, 'repeat-probe');
    expect(items.last.source, 'manual');
    expect(items.last.ref, isEmpty);

    // Undo instead of a confirmation dialog.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(container.read(expensesProvider).items.length, before);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('keyboard Done on the amount field saves the expense', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(const SingleChildScrollView(child: ExpensePanel())));
    await tester.pump(const Duration(milliseconds: 300));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    final before = container.read(expensesProvider).items.length;

    await tester.tap(find.text('Add spending'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('expense-amount')), '41');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    final items = container.read(expensesProvider).items;
    expect(items.length, before + 1);
    expect(items.last.amount, 41);
    expect(find.byKey(const ValueKey('expense-amount')), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });
}
