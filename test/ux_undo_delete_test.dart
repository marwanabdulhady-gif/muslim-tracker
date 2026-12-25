import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:muslim_leader/data/docs/expenses.dart';
import 'package:muslim_leader/data/docs/heart.dart';
import 'package:muslim_leader/data/docs/library.dart';
import 'package:muslim_leader/data/docs/relatives.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ui/inputs.dart';

import 'helpers/test_helper.dart';

/// Undo after delete, beyond to-dos: expense, relative, library item and
/// custom niyyah all come back exactly as they were — same id, same place,
/// same history — instead of a stray tap eating a typed record.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await openTestBoxes();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  test('expense: remove then restore brings the same record back', () {
    final n = ExpensesNotifier();
    final e = n.add('2026-12-25', 42.5, category: 'food', note: 'تمر');
    n.remove(e.id);
    expect(n.state.items, isEmpty);
    n.restore(e);
    expect(n.state.items.single.id, e.id);
    expect(n.state.items.single.note, 'تمر');
    n.restore(e); // double undo must not duplicate
    expect(n.state.items, hasLength(1));
  });

  test('relative: restore returns person and their plan days', () {
    final n = RelativesNotifier();
    n.add('خالتي سعاد', 'aunt');
    final r = n.state.people.single;
    n.togglePlan('2026-12-25', r.id);
    final planDays = [
      for (final e in n.state.plan.entries)
        if (e.value.contains(r.id)) e.key,
    ];
    n.remove(r.id);
    expect(n.state.people, isEmpty);
    expect(n.state.planOn('2026-12-25'), isEmpty);
    n.restore(r, planDays: planDays);
    expect(n.state.people.single.id, r.id);
    expect(n.state.planOn('2026-12-25'), [r.id]);
  });

  test('library: restore returns item at its place with its progress log', () {
    final n = LibraryNotifier();
    LibItem item(String id, String title) => LibItem(
          id: id,
          type: LibType.book,
          title: title,
          total: 100,
          createdAt: DateTime(2026, 12, 1),
          log: const {'2026-12-25': 12},
        );
    n.add(item('a', 'أ'));
    n.add(item('b', 'ب'));
    final index = n.state.indexWhere((e) => e.id == 'a');
    final removed = n.state[index];
    n.remove('a');
    expect(n.state.map((e) => e.id), ['b']);
    n.restore(removed, index: index);
    expect(n.state.map((e) => e.id), ['b', 'a']);
    expect(n.state.last.done, 12);
  });

  test('custom niyyah: restore brings it back, renewed history untouched', () {
    final n = HeartNotifier();
    n.addCustom('أذاكر', 'لأنفع أهلي', '📚');
    final item = n.state.custom.single;
    n.toggleNiyyah('2026-12-25', item.key);
    n.removeCustom(item.key);
    expect(n.state.custom, isEmpty);
    n.restoreCustom(item);
    expect(n.state.custom.single.key, item.key);
    expect(n.state.renewedOn('2026-12-25'), contains(item.key));
  });

  testWidgets('showUndoSnackBar names what went and Undo fires',
      (tester) async {
    var undone = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'ar'),
      locale: const Locale('ar'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('en'), Locale('ar')],
      home: Scaffold(
        body: Builder(
          builder: (context) => TextButton(
            onPressed: () => showUndoSnackBar(
              ScaffoldMessenger.maybeOf(context),
              AppLocalizations.of(context),
              'خالتي سعاد',
              () => undone = true,
            ),
            child: const Text('احذف'),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('احذف'));
    await tester.pumpAndSettle();
    expect(find.text('اتشالت: خالتي سعاد'), findsOneWidget);
    await tester.tap(find.text('تراجع'));
    await tester.pumpAndSettle();
    expect(undone, isTrue);
  });
}
