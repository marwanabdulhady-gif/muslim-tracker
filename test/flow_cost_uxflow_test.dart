import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/synced_doc.dart' show dayKey;
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/money/money_widgets.dart';
import 'package:muslim_leader/widgets/ui/inputs.dart';

import 'helpers/test_helper.dart';

/// Flow-cost pins (product_engineer_flow_audit, 2026-12-26 round).
///
/// Traced before: exact manual vitality values were stepper-only —
/// 8,432 steps cost 8×+1000, +500, then 68×−1 = 77 taps (plus open and
/// save); 443 sleep minutes cost 30. A manual expense whose note was
/// known but whose category differed from the last expense still cost a
/// category tap. After: tap the value, type, Done; and the category
/// follows a known note until the user picks one by hand.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(
        url: 'https://example.supabase.co',
        anonKey: 'fake-anon-key',
        debug: false);
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Widget host(Widget child) => ProviderScope(
        overrides: [
          userRoleProvider.overrideWith(
              (ref) => UserRoleNotifier()..setRole(UserRole.adultMale))
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'en'),
          localizationsDelegates: const [AppLocalizations.delegate],
          supportedLocales: const [Locale('en')],
          home: Scaffold(body: child),
        ),
      );

  test('categoryForNote: learned wins, recent note matches, new note is null',
      () {
    const items = [
      Expense(
          id: '1',
          day: '2026-12-24',
          amount: 15,
          category: 'food',
          note: 'قهوة'),
      Expense(
          id: '2',
          day: '2026-12-25',
          amount: 40,
          category: 'transport',
          note: 'بنزين'),
      // Same note re-categorised later: the most recent choice wins.
      Expense(
          id: '3',
          day: '2026-12-25',
          amount: 18,
          category: 'shopping',
          note: 'قهوه'),
    ];
    expect(categoryForNote(items, const {}, 'قهوة'), 'shopping',
        reason: 'normalised note (ة/ه) matches, most recent category');
    expect(categoryForNote(items, const {'قهوه': 'food'}, 'قهوة'), 'food',
        reason: 'the user-confirmed learned mapping outranks history');
    expect(categoryForNote(items, const {}, 'كتاب جديد'), isNull,
        reason: 'unknown note keeps the last-used default');
    expect(categoryForNote(items, const {}, '  '), isNull);
    expect(categoryForNote(items, const {}, '123'), isNull,
        reason: 'digits-only note has no merchant key');
  });

  testWidgets('editable stepper: type an exact value instead of 77 taps',
      (tester) async {
    var value = 0;
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, setState) => NumberStepper(
        value: value,
        max: 100000,
        color: Colors.teal,
        quickAdds: const [500, 1000],
        editable: true,
        onChanged: (v) => setState(() => value = v),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));

    final field = find.byKey(const ValueKey('stepper-value-input'));
    expect(field, findsOneWidget);
    await tester.tap(field);
    await tester.enterText(field, '8432');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(value, 8432);

    // Eastern-Arabic digits parse too, and overshoot clamps at max.
    await tester.tap(field);
    await tester.enterText(field, '٤٤٣');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(value, 443);

    await tester.tap(field);
    await tester.enterText(field, '999999');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(value, 100000, reason: 'clamped, never past max');

    // Empty entry reverts instead of zeroing the logged value.
    await tester.tap(field);
    await tester.enterText(field, '');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(value, 100000);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'editable stepper: tapping away commits (Save must not eat the number)',
      (tester) async {
    var value = 10;
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, setState) => Column(
        children: [
          NumberStepper(
            value: value,
            max: 604,
            color: Colors.teal,
            unit: 'pages',
            editable: true,
            onChanged: (v) => setState(() => value = v),
          ),
          const Text('elsewhere'),
        ],
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));

    final field = find.byKey(const ValueKey('stepper-value-input'));
    await tester.tap(field);
    await tester.enterText(field, '23');
    // No Done: focus loss alone (the Save-tap path) commits.
    await tester.tap(find.text('elsewhere'));
    await tester.pump();
    expect(value, 23);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('non-editable stepper renders no text field (unchanged surfaces)',
      (tester) async {
    await tester.pumpWidget(
        host(NumberStepper(value: 3, color: Colors.teal, onChanged: (_) {})));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const ValueKey('stepper-value-input')), findsNothing);
    expect(find.text('3'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'expense sheet: known note moves category, manual pick stays final',
      (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester
        .pumpWidget(host(const SingleChildScrollView(child: ExpensePanel())));
    await tester.pump(const Duration(milliseconds: 500));
    final container =
        ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    final today = dayKey(DateTime.now());
    final n = container.read(expensesProvider.notifier);
    // History: coffee is food; the last expense is transport, so the
    // sheet opens on transport and coffee used to cost a category tap.
    n.add(today, 15, category: 'food', note: 'Coffee');
    n.add(today, 40, category: 'transport', note: 'Fuel');
    await tester.pump();

    await tester.tap(find.text('Add spending'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('expense-amount')), '18');
    await tester.enterText(
        find.byKey(const ValueKey('expense-note')), 'Coffee');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final added = container.read(expensesProvider).items.last;
    expect(added.note, 'Coffee');
    expect(added.category, 'food',
        reason: 'category inferred from the known note, no category tap');

    // A manual category pick is never overridden by typing afterwards.
    await tester.tap(find.text('Add spending'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('expense-amount')), '20');
    await tester.tap(find.text('🚗 Transport'));
    await tester.pump();
    await tester.enterText(
        find.byKey(const ValueKey('expense-note')), 'Coffee');
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(container.read(expensesProvider).items.last.category, 'transport',
        reason: 'hand-picked category wins over inference');
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 3));
  });
}
