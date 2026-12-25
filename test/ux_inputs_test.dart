import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ui/inputs.dart';

/// Shared input components: names for screen readers, 48dp targets, and
/// Undo after removing a to-do line.
void main() {
  Widget host(Widget child, {String lang = 'en'}) => MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultFemale, lang: lang),
        locale: Locale(lang),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: Scaffold(body: Padding(padding: const EdgeInsets.all(16), child: child)),
      );

  testWidgets('NumberStepper: named +/- , value announced, 48dp targets', (tester) async {
    final handle = tester.ensureSemantics();
    var value = 5;
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, setState) => NumberStepper(
        value: value,
        color: Colors.teal,
        unit: 'min',
        onChanged: (v) => setState(() => value = v),
      ),
    )));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel(RegExp('Increase')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Decrease')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('5 min')), findsOneWidget);
    for (final label in ['Increase', 'Decrease']) {
      final size = tester.getSize(find.bySemanticsLabel(RegExp(label)));
      expect(size.width, greaterThanOrEqualTo(48), reason: label);
      expect(size.height, greaterThanOrEqualTo(48), reason: label);
    }
    await tester.tap(find.bySemanticsLabel(RegExp('Increase')));
    await tester.pump();
    expect(value, 6);
    handle.dispose();
  });

  testWidgets('TodoTile: delete offers Undo and restores', (tester) async {
    var deleted = false;
    var restored = false;
    await tester.pumpWidget(host(TodoTile(
      label: 'Call mum',
      done: false,
      color: Colors.teal,
      onToggle: () {},
      onDelete: () => deleted = true,
      onUndo: () => restored = true,
    )));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(deleted, isTrue);
    expect(find.text('Undo'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(restored, isTrue);
  });

  testWidgets('AddItemField + PickerField carry button names', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(Column(children: [
      AddItemField(hint: 'Add new…', color: Colors.teal, onSubmitted: (_) {}),
      PickerField(label: 'Juz', value: '3', icon: Icons.menu_book_rounded, onTap: () {}),
    ])));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Juz: 3'), findsOneWidget);
    // The drawn "+" button is named, not silent.
    expect(find.bySemanticsLabel('Add new…'), findsWidgets);
    handle.dispose();
  });
}
