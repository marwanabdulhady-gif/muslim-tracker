import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/khatma.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/worship_extras.dart';
import 'package:muslim_leader/widgets/ui/inputs.dart';

import 'helpers/test_helper.dart';

/// Flow-cost pins (product_engineer_flow_audit): NumberStepper was ±1 only,
/// so logging a 30-day khatma portion (21 pages) cost 21 taps and the
/// vitality manual entry (the permission-denied exit) cost up to thousands.
/// Quick-add chips + a one-tap "portion done" infer replace those taps.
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

  testWidgets('quick-add chip adds in one tap and clamps at max', (tester) async {
    var value = 598;
    await tester.pumpWidget(host(StatefulBuilder(
      builder: (context, setState) => NumberStepper(
        value: value,
        max: 604,
        color: Colors.teal,
        quickAdds: const [5, 10],
        onChanged: (v) => setState(() => value = v),
      ),
    )));
    await tester.pump(const Duration(milliseconds: 300));

    await tester.tap(find.byKey(const ValueKey('stepper-quick-10')));
    await tester.pump();
    expect(value, 604, reason: 'overshoot clamps to max, never past it');

    // At max the chip is disabled: a double-submit cannot push past max.
    await tester.tap(find.byKey(const ValueKey('stepper-quick-10')));
    await tester.pump();
    expect(value, 604);

    // Recovery: long-press subtracts the same N, clamped at min.
    await tester.longPress(find.byKey(const ValueKey('stepper-quick-10')));
    await tester.pump();
    expect(value, 594);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('no quickAdds = unchanged stepper (no chips rendered)', (tester) async {
    await tester.pumpWidget(host(NumberStepper(value: 3, color: Colors.teal, onChanged: (_) {})));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('+5'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('khatma portion: one tap logs the whole portion, idempotent', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(host(const SingleChildScrollView(child: KhatmaBlock(color: Colors.teal))));
    await tester.pump(const Duration(milliseconds: 300));
    final container = ProviderScope.containerOf(tester.element(find.byType(Scaffold)));
    final now = DateTime.now();
    // 30-day plan starting today at page 1: portion = ceil(604/30) = 21.
    container.read(khatmaPlanProvider.notifier).set(
          KhatmaPlan(start: DateTime(now.year, now.month, now.day), days: 30, startPage: 1),
        );
    container.read(dailyEntryProvider.notifier).updateQuranPages(0);
    container.read(dailyEntryProvider.notifier).updateQuranRead(false);
    await tester.pump();

    final chip = find.byKey(const ValueKey('quran-portion-done'));
    expect(chip, findsOneWidget);
    expect(find.textContaining('21'), findsWidgets, reason: 'label states exactly what one tap logs');

    await tester.tap(chip);
    await tester.pump();
    expect(container.read(dailyEntryProvider).quranPages, 21);
    expect(container.read(dailyEntryProvider).quranRead, isTrue, reason: 'portion done also ticks the wird');

    // Double-submit / re-tap: portion chip is gone once reached, value holds.
    expect(find.byKey(const ValueKey('quran-portion-done')), findsNothing);
    expect(container.read(dailyEntryProvider).quranPages, 21);
    await tester.pumpWidget(const SizedBox());
  });
}
