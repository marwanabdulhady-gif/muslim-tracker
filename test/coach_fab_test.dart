import 'dart:io';

import 'package:flutter/material.dart';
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
import 'package:muslim_leader/widgets/journal/decor.dart';
import 'package:muslim_leader/widgets/ui/motion.dart';

import 'helpers/test_helper.dart';

/// The coach note — the app's floating action button.
///
/// The point of these tests is that the reported problems stay fixed: it must
/// not bob forever, the quick actions must be reachable by a plain visible
/// tap, and the label must follow the language.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
    Supabase.initialize(url: 'https://example.supabase.co', anonKey: 'fake-anon-key', debug: false);
  });

  setUp(() async {
    await Hive.box('settings').clear();
    // Typed: the box was opened as Box<DailyEntry>.
    await Hive.box<DailyEntry>('daily_entries').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Widget host({String lang = 'en', bool dark = false, bool reduceMotion = false}) => ProviderScope(
        overrides: [
          userRoleProvider.overrideWith((ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
        ],
        child: MaterialApp(
          theme: AppThemes.getTheme(
            UserRole.adultFemale,
            brightness: dark ? Brightness.dark : Brightness.light,
            lang: lang,
          ),
          locale: Locale(lang),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: Builder(builder: (context) {
            const child = Scaffold(body: Center(child: CoachButton()));
            if (!reduceMotion) return child;
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child,
            );
          }),
        ),
      );

  void bigScreen(WidgetTester tester) {
    tester.view.physicalSize = const Size(1400, 900);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);
  }

  Future<void> arrived(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('renders the coach with a word on it', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await arrived(tester);

    expect(find.text('Coach'), findsOneWidget);
  });

  testWidgets('the quick actions have a real, visible button of their own', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await arrived(tester);

    // This is the fix: they used to be reachable ONLY by a long press, hinted
    // at by a Tooltip — which needs a mouse and so does not exist on a phone.
    final button = find.byKey(const Key('coachQuickActionsButton'));
    expect(button, findsOneWidget, reason: 'a visible ⋮ button inside the note');

    // Grandmother test: big enough to hit.
    final size = tester.getSize(button);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));
  });

  testWidgets('tapping it opens the quick actions sheet', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await arrived(tester);

    await tester.tap(find.byKey(const Key('coachQuickActionsButton')), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text('📝 Log what I did'), findsOneWidget);
    expect(find.text('Ride the urge'), findsOneWidget);
    expect(find.text('Coach'), findsWidgets);
  });

  testWidgets('the quick actions sheet survives a small screen and 2.0 text', (tester) async {
    // A bottom sheet is capped at 9/16 of the screen unless it is
    // scroll-controlled, and this app lets text scale to 2.0 for older eyes.
    // The four actions plus the title overflowed — a RenderFlex error that
    // this test now pins down for good.
    tester.view.physicalSize = const Size(900, 1200);
    tester.view.devicePixelRatio = 3.0; // 300x400 logical: a small phone
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(2.0)),
        child: host(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    await tester.tap(find.byKey(const Key('coachQuickActionsButton')), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));

    expect(tester.takeException(), isNull, reason: 'nothing may overflow at 2.0 text scale');
    expect(find.text('Ride the urge'), findsOneWidget);
  });

  testWidgets('recovery is reachable from the home coach actions without a form', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await arrived(tester);

    // From the home screen: the visible ⋮ action, then «I slipped». There is
    // no settings detour and no long-press-only route.
    await tester.tap(find.byKey(const Key('coachQuickActionsButton')), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('I slipped'), findsOneWidget);

    await tester.tap(find.text('I slipped'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('It happened. We can understand it together.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(TextFormField), findsNothing);
  });

  testWidgets('the note does NOT bob up and down forever (WCAG 2.2.2)', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await tester.pump();
    // Well past the entrance animation.
    await tester.pump(const Duration(seconds: 4));
    final first = tester.getTopLeft(find.text('Coach'));
    // Two seconds later the old code was at a different height, because it
    // looped `moveY(begin: 0, end: -3)` with repeat(reverse: true) forever.
    // A 2000 ms step is 0.625 of that 3200 ms cycle, so the two positions
    // could not have coincided — this test would have caught it.
    await tester.pump(const Duration(seconds: 2));
    final second = tester.getTopLeft(find.text('Coach'));

    expect(second.dy, first.dy, reason: 'the coach note must keep still once it has arrived');
    expect(second.dx, first.dx);
  });

  testWidgets('reduced motion: it is simply there, with no entrance at all', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(reduceMotion: true));
    await tester.pump();
    final atStart = tester.getTopLeft(find.text('Coach'));
    await tester.pump(const Duration(milliseconds: 60));
    final aBitLater = tester.getTopLeft(find.text('Coach'));

    expect(aBitLater.dy, atStart.dy, reason: 'no slide-in when the system asks for reduced motion');
  });

  testWidgets('there is exactly one screen-reader label, and it is in English', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(lang: 'en'));
    await arrived(tester);

    // Read the label straight off the Semantics widget — unambiguous, and it
    // proves what a screen reader will actually be handed.
    // Semantics keeps its flags inside `properties`, not as plain getters.
    final props = tester.widget<Semantics>(find.byKey(const Key('coachSemantics'))).properties;
    expect(props.label, contains('Open the coach'));
    expect(props.label, isNot(contains('اضغطي')),
        reason: 'the hint used to be hardcoded Arabic in every language');
    expect(props.button, isTrue);

    // And there is no second label competing with it: the duplicate Tooltip
    // that used to announce the coach twice is gone.
    expect(find.byType(Tooltip), findsNothing);
  });

  testWidgets('Arabic gets the Arabic word and the Arabic label', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(lang: 'ar'));
    await arrived(tester);

    expect(find.text('المرشد'), findsOneWidget);
    final props = tester.widget<Semantics>(find.byKey(const Key('coachSemantics'))).properties;
    expect(props.label, contains('افتحي المدرب'));
    expect(find.byType(Tooltip), findsNothing);
  });

  testWidgets('the note really does settle, and stays settled', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host());
    await tester.pump();
    // The entrance is a one-shot TweenAnimationBuilder of 420ms.
    await tester.pump(const Duration(seconds: 2));
    final a = tester.getTopLeft(find.byType(TapScale).first);
    await tester.pump(const Duration(seconds: 3));
    final b = tester.getTopLeft(find.byType(TapScale).first);
    expect(b.dy, a.dy);
    expect(b.dx, a.dx);
  });

  testWidgets('screen reader: note is activatable and ⋮ is its own node', (tester) async {
    bigScreen(tester);
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(host());
    await arrived(tester);

    // The label node must carry a tap action — before, it wrapped
    // ExcludeSemantics with no onTap, so double-tap activate did nothing.
    final props = tester.widget<Semantics>(find.byKey(const Key('coachSemantics'))).properties;
    expect(props.onTap, isNotNull);
    expect(props.onLongPress, isNotNull);

    // And the quick-actions button is reachable beside it, not excluded.
    expect(find.bySemanticsLabel('Quick actions'), findsOneWidget);
    handle.dispose();
  });

  testWidgets('dark mode does not paint a glaring cream patch', (tester) async {
    bigScreen(tester);
    await tester.pumpWidget(host(dark: true));
    await arrived(tester);

    // The note used to be hardcoded 0xFFF4EBDD in both themes — a bright cream
    // rectangle at the bottom of a dark page, looked at most at night.
    final note = tester.widget<StickyNote>(find.byType(StickyNote));
    expect(note.color, isNot(const Color(0xFFF4EBDD)));

    // …and in light mode it still is the cream paper.
    await tester.pumpWidget(host());
    await arrived(tester);
    final light = tester.widget<StickyNote>(find.byType(StickyNote));
    expect(light.color, const Color(0xFFF4EBDD));
  });
}
