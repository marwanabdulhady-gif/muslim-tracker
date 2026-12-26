import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/data/docs/heart.dart';
import 'package:muslim_leader/data/docs/library.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/fitness/fitness_widgets.dart';
import 'package:muslim_leader/widgets/heart/heart_widgets.dart';
import 'package:muslim_leader/widgets/knowledge/library_widgets.dart';
import 'package:muslim_leader/widgets/ui/motion.dart';

import 'helpers/test_helper.dart';

/// UX/a11y/perf batch (parallel hill-climb track):
/// - product_engineer_flow_audit: add-to-library is autofocus + keyboard
///   Done through the same validated save (one field tap and the reach
///   past the keyboard removed).
/// - flutter_accessibility_as_code: mood options and niyyah chips carry a
///   real semantics tap action + selected state and a 48dp target; slot
///   and sport names wrap instead of ellipsising.
/// - flutter_widget_golden_a11y_testing: pinned 360dp device, Arabic RTL,
///   text scale 2.0, computed geometry, overflow never suppressed.
/// - flutter_performance: heart slices are selected, so a niyyah toggle
///   does not notify mood watchers and vice versa (counted, not claimed).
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
      debug: false,
    );
  });

  setUp(() async {
    await Hive.box('settings').clear();
    await Hive.box('user_docs').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  void useDevice(WidgetTester tester, Size logical, {double dpr = 3.0}) {
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = logical * dpr;
    addTearDown(tester.view.reset);
  }

  Widget host(Widget home, {String lang = 'ar', double scale = 2.0}) => ProviderScope(
        overrides: [
          userRoleProvider.overrideWith(
            (ref) => UserRoleNotifier()..setRole(UserRole.adultFemale),
          ),
        ],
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
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: home,
        ),
      );

  testWidgets('mood + niyyah: RTL 360dp text 2.0, semantics tap + 48dp, no overflow', (tester) async {
    useDevice(tester, const Size(360, 1400));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(
      const Scaffold(body: SingleChildScrollView(child: MoodCard())),
    ));
    // Step frames so entrance animations finish (opacity 0 hides
    // semantics nodes until the fade completes).
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(tester.takeException(), isNull, reason: 'nothing may overflow at RTL/360dp/2.0');

    final context = tester.element(find.byType(MoodCard));
    expect(MediaQuery.sizeOf(context).width, 360);
    expect(MediaQuery.textScalerOf(context).scale(10), 20);
    expect(Directionality.of(context), TextDirection.rtl);

    // Every mood option is a button with a tap action and selected state.
    final l10n = AppLocalizations.of(context);
    final morningGreat = '${l10n.get('slotMorning')}: ${l10n.get('moodGreat')}';
    expect(
      tester.getSemantics(find.byWidgetPredicate((w) => w is TapScale && w.semanticLabel == morningGreat)),
      matchesSemantics(
        label: morningGreat,
        isButton: true,
        hasSelectedState: true,
        isSelected: false,
        hasTapAction: true,
      ),
    );
    // Computed geometry: mood targets are at least 48dp tall.
    final moodTarget = tester.getSize(
      find.byWidgetPredicate((w) => w is TapScale && w.semanticLabel == morningGreat),
    );
    expect(moodTarget.height, greaterThanOrEqualTo(48));

    semantics.dispose();
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('niyyah chips: RTL 360dp text 2.0, semantics selected + 48dp, no overflow', (tester) async {
    useDevice(tester, const Size(360, 1400));
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(host(
      const Scaffold(body: SingleChildScrollView(child: NiyyahCard())),
    ));
    for (var i = 0; i < 12; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(tester.takeException(), isNull, reason: 'nothing may overflow at RTL/360dp/2.0');
    // Niyyah chips: selected state + 48dp floor.
    // Niyyah names follow localeProvider (en by default in tests).
    final prayer = builtInNiyyat.first.name('en');
    expect(
      tester.getSemantics(find.byWidgetPredicate((w) => w is TapScale && w.semanticLabel == prayer)),
      matchesSemantics(label: prayer, isButton: true, hasSelectedState: true, hasTapAction: true),
    );
    final chip = tester.getSize(
      find.byWidgetPredicate((w) => w is TapScale && w.semanticLabel == prayer),
    );
    expect(chip.height, greaterThanOrEqualTo(48));
    expect(chip.width, greaterThanOrEqualTo(48));
    semantics.dispose();
    await tester.pump(const Duration(seconds: 4));
  });

  testWidgets('fitness panel: RTL 360dp text 2.0 no overflow, sport names wrap', (tester) async {
    useDevice(tester, const Size(360, 1200));
    await tester.pumpWidget(host(
      const Scaffold(body: SingleChildScrollView(child: FitnessPanel(color: Color(0xFF16A34A)))),
    ));
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    // No sport label is ellipsised.
    for (final t in tester.widgetList<Text>(find.byType(Text))) {
      expect(t.overflow, isNot(TextOverflow.ellipsis), reason: 'fitness text must wrap, not truncate: ${t.data}');
    }
    await tester.pump(const Duration(seconds: 4));
  });

  test('heart select slices: niyyah toggle does not notify mood watchers and vice versa', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    const day = '2026-12-25';
    var moodNotifications = 0;
    var niyyahNotifications = 0;
    final moodSub = container.listen(
      heartProvider.select((h) => h.moodsOn(day)),
      (_, __) => moodNotifications++,
    );
    final niyyahSub = container.listen(
      heartProvider.select((h) => h.niyyah[day]),
      (_, __) => niyyahNotifications++,
    );
    addTearDown(moodSub.close);
    addTearDown(niyyahSub.close);

    final notifier = container.read(heartProvider.notifier);
    notifier.toggleNiyyah(day, 'prayer');
    expect(niyyahNotifications, 1);
    expect(moodNotifications, 0, reason: 'mood rows must not rebuild on a niyyah toggle');

    notifier.setMood(day, 'morning', '😄');
    expect(moodNotifications, 1);
    expect(niyyahNotifications, 1, reason: 'niyyah chips must not rebuild on a mood tap');
  });

  testWidgets('add to library: autofocus + keyboard Done saves through validation', (tester) async {
    useDevice(tester, const Size(360, 800));
    late WidgetRef captured;
    await tester.pumpWidget(host(
      Scaffold(
        body: Consumer(builder: (context, ref, _) {
          captured = ref;
          return Center(
            child: FilledButton(
              onPressed: () => showAddLibrarySheet(context, ref),
              child: const Text('open'),
            ),
          );
        }),
      ),
      lang: 'en',
      scale: 1.0,
    ));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('open'));
    await tester.pump(const Duration(milliseconds: 600));

    // Autofocus: the title field already has focus, no tap into it needed.
    final fields = find.byType(TextField);
    expect(fields, findsNWidgets(4));
    final titleField = tester.widget<TextField>(fields.at(0));
    expect(titleField.autofocus, isTrue);
    expect(titleField.textInputAction, TextInputAction.next);

    await tester.enterText(fields.at(0), 'Riyad as-Salihin');
    await tester.enterText(fields.at(2), '372');
    // Keyboard Done on the total field saves (same validated path).
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 600));

    final items = captured.read(libraryProvider);
    expect(items, hasLength(1));
    expect(items.single.title, 'Riyad as-Salihin');
    expect(items.single.total, 372);
    await tester.pump(const Duration(seconds: 4));
  });
}
