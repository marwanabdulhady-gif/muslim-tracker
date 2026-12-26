import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/ai/ai_widgets.dart';
import 'package:muslim_leader/widgets/dashboard/prayer_anchor_card.dart';
import 'package:muslim_leader/widgets/journal/cover.dart';
import 'package:muslim_leader/widgets/ui/motion.dart';

import 'helpers/test_helper.dart';

/// Device harness (backlog item 9) — the part of the real-device checklist
/// (docs/device-checklist.md) that can be pinned down without a phone.
///
/// Every surface here is a real one (the floating coach note and the prayer
/// anchor card), rendered under the three conditions that break layouts on
/// actual devices: Arabic RTL, the app's maximum 2.0 text scale, and a
/// narrow 360dp-wide screen. The assertions are the checklist's: nothing
/// overflows (no layout exception), and every touch target is at least
/// 48dp in both dimensions.
///
/// What this cannot prove — TalkBack focus order, the real keyboard,
/// WhatsApp sharing, iOS Shortcuts, the home-screen widget, SMS reading —
/// stays in docs/device-checklist.md for a human on a real device.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadAppFonts();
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
    // Typed: the box was opened as Box<DailyEntry>.
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  /// A narrow phone: 360x800 logical pixels (1080x2400 at DPR 3).
  void narrowScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
  }

  /// Pin a measured logical size at a real DPR: physicalSize is physical
  /// pixels, so it is logical * dpr, and the view resets after the test so
  /// a leaked size cannot poison the next one.
  void useDevice(WidgetTester tester, Size logical, {double dpr = 3.0}) {
    tester.view.devicePixelRatio = dpr;
    tester.view.physicalSize = logical * dpr;
    addTearDown(tester.view.reset);
  }

  /// Arabic, RTL, and text at the app's 2.0 ceiling.
  ///
  /// The scaler is applied in MaterialApp.builder — the same place
  /// lib/main.dart applies composeTextScaler — because a MediaQuery wrapped
  /// *around* MaterialApp is replaced by the one WidgetsApp builds from the
  /// view, so the 2.0 would silently never reach the widgets under test.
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
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale),
            ),
            child: child!,
          ),
          home: home,
        ),
      );

  /// Prove the harness conditions really reached the surface, so a future
  /// refactor cannot quietly turn this into a 1.0-scale LTR test that
  /// passes while proving nothing.
  void expectHarnessConditions(WidgetTester tester, Finder surface) {
    final context = tester.element(surface);
    expect(MediaQuery.sizeOf(context).width, 360,
        reason: 'the surface must render on a 360dp-wide screen');
    expect(MediaQuery.textScalerOf(context).scale(10), 20,
        reason: 'the surface must render at 2.0 text scale');
    expect(Directionality.of(context), TextDirection.rtl,
        reason: 'Arabic must render right-to-left');
  }

  /// Every widget matched by [finder] is a ≥48dp touch target.
  void expectTouchTargets(WidgetTester tester, Finder finder, String what) {
    final elements = finder.evaluate().toList();
    expect(elements, isNotEmpty, reason: 'expected to find $what');
    for (final element in elements) {
      final size = element.size;
      expect(size, isNotNull, reason: '$what must have a laid-out size');
      expect(size!.width, greaterThanOrEqualTo(48),
          reason: '$what is ${size.width}dp wide, under the 48dp floor');
      expect(size.height, greaterThanOrEqualTo(48),
          reason: '$what is ${size.height}dp tall, under the 48dp floor');
    }
  }

  void expectNoOverflow(WidgetTester tester, String when) {
    expect(tester.takeException(), isNull,
        reason: 'nothing may overflow $when');
  }

  testWidgets(
      'coach note (FAB): Arabic RTL, 2.0 text, 360dp — no overflow, '
      'targets ≥48', (tester) async {
    narrowScreen(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host(const Scaffold(
      body: Center(child: CoachButton()),
    )));
    await tester.pump();
    // Past the one-shot entrance animation.
    await tester.pump(const Duration(seconds: 1));

    expectHarnessConditions(tester, find.byType(CoachButton));
    expectNoOverflow(tester, 'on the coach note at 2.0 Arabic on 360dp');
    expect(find.text('المرشد'), findsOneWidget);

    // The whole note is one target, and it fits inside the narrow screen.
    expectTouchTargets(tester, find.byType(CoachButton), 'the coach note');
    final noteRect = tester.getRect(find.byType(CoachButton));
    expect(noteRect.width, lessThanOrEqualTo(360));
    expect(noteRect.left, greaterThanOrEqualTo(0));
    expect(noteRect.right, lessThanOrEqualTo(360));

    // The visible ⋮ quick-actions button keeps its full 48dp.
    expectTouchTargets(
      tester,
      find.byKey(const Key('coachQuickActionsButton')),
      'the quick-actions button',
    );

    // TalkBack gets one Arabic button label for the note, and the ⋮ is its
    // own reachable node beside it — not swallowed by the note's label.
    final props = tester
        .widget<Semantics>(find.byKey(const Key('coachSemantics')))
        .properties;
    expect(props.label, contains('افتحي المدرب'));
    expect(props.button, isTrue);
    expect(props.onTap, isNotNull,
        reason: 'double-tap activate must open the coach');
    expect(find.bySemanticsLabel('خيارات سريعة'), findsOneWidget);
    handle.dispose();
  });

  testWidgets(
      'coach quick-actions sheet: Arabic RTL, 2.0 text, 360dp — opens, '
      'scrolls, no overflow, rows ≥48', (tester) async {
    narrowScreen(tester);
    await tester.pumpWidget(host(const Scaffold(
      body: Center(child: CoachButton()),
    )));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byKey(const Key('coachQuickActionsButton')),
        warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expectNoOverflow(tester, 'in the quick-actions sheet at 2.0 Arabic');
    // Every InkWell now on screen: the ⋮ button behind the sheet and each
    // quick-action row in it.
    expectTouchTargets(tester, find.byType(InkWell), 'a quick-action row');

    // At 2.0 the sheet is taller than the screen; it must scroll to the
    // last action instead of clipping it.
    final sheetScroll = find.byType(SingleChildScrollView).last;
    await tester.drag(sheetScroll, const Offset(0, -400));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expectNoOverflow(tester, 'after scrolling the quick-actions sheet');
    expectTouchTargets(tester, find.byType(InkWell), 'a quick-action row');
  });

  testWidgets(
      'prayer anchor card: Arabic RTL, 2.0 text, 360dp — no overflow, '
      'tiles and routine chips ≥48', (tester) async {
    narrowScreen(tester);
    await tester.pumpWidget(host(const Scaffold(
      body: SingleChildScrollView(child: PrayerAnchorCard()),
    )));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expectHarnessConditions(tester, find.byType(PrayerAnchorCard));
    expectNoOverflow(tester, 'on the prayer anchor card at 2.0 Arabic');
    expect(find.text('خطوات صغيرة مع كل صلاة'), findsOneWidget);

    // One expansion tile per prayer, each a full-size target.
    expect(find.byType(ExpansionTile), findsNWidgets(5));
    expectTouchTargets(
        tester, find.byType(ExpansionTile), 'a prayer expansion tile');

    // Open Fajr: the routine chips appear inside the card. At 2.0 text
    // they must still be honest targets, and choosing one must not
    // overflow the card.
    await tester.ensureVisible(find.text('الفجر'));
    await tester.pump();
    await tester.tap(find.text('الفجر'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expectNoOverflow(tester, 'with a prayer expanded at 2.0 Arabic');

    final chips = find.descendant(
      of: find.byType(PrayerAnchorCard),
      matching: find.byType(TapScale),
    );
    expectTouchTargets(tester, chips, 'a routine chip');

    await tester.ensureVisible(find.text('قرآن'));
    await tester.pump();
    await tester.tap(find.text('قرآن'));
    await tester.pump();
    expectNoOverflow(tester, 'after choosing a routine at 2.0 Arabic');
  });

  testWidgets(
      'coach note over a scrolling card with the keyboard up: Arabic RTL, '
      '2.0 text, 360dp — no overflow, note stays on screen', (tester) async {
    narrowScreen(tester);
    // A 300dp-tall keyboard (900 physical px at DPR 3) eating the bottom
    // of the 800dp screen, as when typing in the coach chat.
    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(tester.view.resetViewInsets);

    await tester.pumpWidget(host(const Scaffold(
      body: SingleChildScrollView(child: PrayerAnchorCard()),
      floatingActionButton: CoachButton(),
    )));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expectHarnessConditions(tester, find.byType(CoachButton));
    expectNoOverflow(
        tester, 'with the keyboard up over the card and coach note');
    expectTouchTargets(tester, find.byType(CoachButton), 'the coach note');
    expectTouchTargets(
      tester,
      find.byKey(const Key('coachQuickActionsButton')),
      'the quick-actions button',
    );

    // The note must remain fully inside the visible screen — not pushed
    // off the top or sideways by the shrunken viewport.
    final noteRect = tester.getRect(find.byType(CoachButton));
    expect(noteRect.top, greaterThanOrEqualTo(0));
    expect(noteRect.bottom, lessThanOrEqualTo(800));
    expect(noteRect.left, greaterThanOrEqualTo(0));
    expect(noteRect.right, lessThanOrEqualTo(360));
  });

  // flutter_i18n_rtl_performance + flutter_official_practices: the same
  // surface must hold in English LTR, not only Arabic RTL.
  testWidgets('coach note (FAB): English LTR, 2.0 text, 360dp — no overflow',
      (tester) async {
    narrowScreen(tester);
    await tester.pumpWidget(host(
      const Scaffold(body: Center(child: CoachButton())),
      lang: 'en',
    ));
    await tester.pump();
    final context = tester.element(find.byType(CoachButton));
    expect(Directionality.of(context), TextDirection.ltr);
    expect(MediaQuery.textScalerOf(context).scale(10), 20);
    expectNoOverflow(tester, 'in English LTR at 2.0 text');
    expectTouchTargets(tester, find.byType(CoachButton), 'the coach note');
  });

  // Overflow matrix (flutter_widget_golden_a11y_testing): pinned devices x
  // text scale x language/direction, on real surfaces, with the real
  // bundled fonts loaded above. One testWidgets per tuple — the loop wraps
  // the call, never sits inside it, because a RenderFlex overflow reports
  // only once per RenderObject and an in-test loop would under-report the
  // later tuples. No pumpAndSettle, and overflow is asserted, never
  // swallowed: expectNoOverflow fails the test if anything overflowed.
  const devices = <(String, Size)>[
    ('compact_360x640', Size(360, 640)),
    ('medium_412x915', Size(412, 915)),
  ];
  for (final (deviceName, logical) in devices) {
    for (final scale in const [1.0, 2.0]) {
      for (final lang in const ['ar', 'en']) {
        final dir = lang == 'ar' ? TextDirection.rtl : TextDirection.ltr;
        final where = '$deviceName, ${scale}x text, $lang';

        void expectMatrixConditions(WidgetTester tester, Finder surface) {
          final context = tester.element(surface);
          expect(MediaQuery.sizeOf(context), logical,
              reason: 'surface must render on the pinned $deviceName');
          expect(MediaQuery.textScalerOf(context).scale(10), 10 * scale,
              reason: 'surface must render at ${scale}x text');
          expect(Directionality.of(context), dir,
              reason: '$lang must render ${dir.name}');
          final rect = tester.getRect(surface);
          expect(rect.left, greaterThanOrEqualTo(0), reason: where);
          expect(rect.right, lessThanOrEqualTo(logical.width), reason: where);
        }

        testWidgets('matrix coach note: $where — no overflow, targets ≥48',
            (tester) async {
          useDevice(tester, logical);
          await tester.pumpWidget(host(
            const Scaffold(body: Center(child: CoachButton())),
            lang: lang,
            scale: scale,
          ));
          await tester.pump();
          await tester.pump(const Duration(seconds: 1));
          expectMatrixConditions(tester, find.byType(CoachButton));
          expectNoOverflow(tester, 'on the coach note at $where');
          expectTouchTargets(tester, find.byType(CoachButton), 'the coach note');
          expectTouchTargets(
            tester,
            find.byKey(const Key('coachQuickActionsButton')),
            'the quick-actions button',
          );
        });

        testWidgets('matrix prayer anchor card: $where — no overflow, tiles ≥48',
            (tester) async {
          useDevice(tester, logical);
          await tester.pumpWidget(host(
            const Scaffold(
              body: SingleChildScrollView(child: PrayerAnchorCard()),
            ),
            lang: lang,
            scale: scale,
          ));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          expectMatrixConditions(tester, find.byType(PrayerAnchorCard));
          expectNoOverflow(tester, 'on the prayer anchor card at $where');
          expect(find.byType(ExpansionTile), findsNWidgets(5));
          expectTouchTargets(
              tester, find.byType(ExpansionTile), 'a prayer expansion tile');
        });

        testWidgets('matrix ink button: $where — no overflow, one tap action',
            (tester) async {
          useDevice(tester, logical);
          final handle = tester.ensureSemantics();
          final label = lang == 'ar' ? 'ابدأ اليوم' : 'Start today';
          await tester.pumpWidget(host(
            Scaffold(
              // A Column, as on the journal cover: unbounded height, so the
              // button is its natural height, not stretched to the screen.
              body: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: InkButton(label: label, onPressed: () {}),
                  ),
                ],
              ),
            ),
            lang: lang,
            scale: scale,
          ));
          await tester.pump();
          expectMatrixConditions(tester, find.byType(InkButton));
          expectNoOverflow(tester, 'on the ink button at $where');
          expectTouchTargets(tester, find.byType(InkButton), 'the ink button');
          // One button node, activatable by a screen reader — the visible
          // text is excluded so it is not read twice.
          expect(
            tester.getSemantics(find.bySemanticsLabel(label)),
            matchesSemantics(
              isButton: true,
              hasEnabledState: true,
              isEnabled: true,
              hasTapAction: true,
              label: label,
            ),
          );
          handle.dispose();
        });
      }
    }
  }
}

/// Load the app's bundled handwriting fonts so layout is measured with real
/// advance widths. Under the default Ahem test font every glyph is a fixed
/// em-square, character-width differences vanish, and half the overflow
/// matrix would pass while proving nothing.
Future<void> loadAppFonts() async {
  const families = <String, List<String>>{
    'Caveat': ['assets/fonts/Caveat-Regular.ttf', 'assets/fonts/Caveat-Bold.ttf'],
    'Kalam': ['assets/fonts/Kalam-Regular.ttf', 'assets/fonts/Kalam-Bold.ttf'],
    'Marhey': ['assets/fonts/Marhey-Regular.ttf', 'assets/fonts/Marhey-Bold.ttf'],
    'Patrick Hand': ['assets/fonts/PatrickHand-Regular.ttf'],
    'Aref Ruqaa': [
      'assets/fonts/ArefRuqaa-Regular.ttf',
      'assets/fonts/ArefRuqaa-Bold.ttf',
    ],
  };
  for (final entry in families.entries) {
    final loader = FontLoader(entry.key);
    for (final asset in entry.value) {
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
}
