import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:muslim_leader/logic/seasonal_resolver.dart';
import 'package:muslim_leader/models/daily_entry.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/app_providers.dart';
import 'package:muslim_leader/theme/app_palette.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/week_strip.dart';
import 'package:muslim_leader/widgets/ui/motion.dart';

import 'helpers/test_helper.dart';

/// Deeper a11y round: muted-ink contrast, reduced motion in the shared
/// motion primitives, OS bold-text, and the week strip's spoken state.
/// Layout tests pin a 360dp phone at text scale 2.0, RTL and LTR, one
/// testWidgets per tuple so overflow cannot hide inside a loop.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    await initializeDateFormatting();
    SharedPreferences.setMockInitialValues({});
    await openTestBoxes();
    // dailyEntryProvider reaches Supabase.instance through the auth chain.
    Supabase.initialize(
      url: 'https://example.supabase.co',
      anonKey: 'fake-anon-key',
      debug: false,
    );
  });

  tearDownAll(() async => Hive.close());

  void useDevice(WidgetTester tester) {
    tester.view.devicePixelRatio = 3.0;
    tester.view.physicalSize = const Size(360, 800) * 3.0;
    addTearDown(tester.view.reset);
  }

  Widget host(
    Widget home, {
    TextDirection dir = TextDirection.rtl,
    bool disableAnimations = false,
    bool boldText = false,
  }) =>
      MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultFemale,
            lang: dir == TextDirection.rtl ? 'ar' : 'en'),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: const TextScaler.linear(2.0),
            disableAnimations: disableAnimations,
            boldText: boldText,
          ),
          child: Directionality(textDirection: dir, child: child!),
        ),
        home: Scaffold(body: home),
      );

  group('muted ink clears WCAG AA on every surface it is written on', () {
    // palette.muted is the small-print colour (labelSmall captions, hints)
    // in ~244 places. Dark palettes already clear 4.5:1; the three light
    // ones sat at 3.2-3.9:1, under AA for body text.
    for (final role in UserRole.values) {
      for (final brightness in Brightness.values) {
        for (final season in SeasonalEvent.values) {
          test('${role.name}/${brightness.name}/${season.name}', () {
            final theme = AppThemes.getTheme(role,
                brightness: brightness, season: season);
            final p = theme.extension<AppPalette>()!;
            for (final (name, surface) in [
              ('paper', p.paper),
              ('card', p.card),
              ('cardAlt', p.cardAlt),
            ]) {
              final r = AppInk.contrastRatio(p.muted, surface);
              expect(r, greaterThanOrEqualTo(4.5),
                  reason:
                      'muted ${p.muted} on $name $surface is ${r.toStringAsFixed(2)}:1');
            }
          });
        }
      }
    }
  });

  group('reduced motion reaches the shared motion primitives', () {
    for (final dir in TextDirection.values) {
      testWidgets('AnimatedCount lands instantly, $dir, 360dp, scale 2.0',
          (tester) async {
        useDevice(tester);
        await tester.pumpWidget(host(const AnimatedCount(value: 10),
            dir: dir, disableAnimations: true));
        await tester.pumpWidget(host(const AnimatedCount(value: 42),
            dir: dir, disableAnimations: true));
        // One frame only: with reduced motion there is no count-up to wait
        // through, and a screen reader never hears intermediate numbers.
        await tester.pump();
        expect(find.text('42'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });

      testWidgets('TapScale does not shrink, $dir, 360dp, scale 2.0',
          (tester) async {
        useDevice(tester);
        await tester.pumpWidget(host(
          TapScale(
            onTap: () {},
            semanticLabel: dir == TextDirection.rtl ? 'زر' : 'button',
            child: const SizedBox(width: 48, height: 48),
          ),
          dir: dir,
          disableAnimations: true,
        ));
        final gesture =
            await tester.startGesture(tester.getCenter(find.byType(TapScale)));
        await tester.pump(const Duration(milliseconds: 200));
        final scale = tester.widget<AnimatedScale>(find.descendant(
            of: find.byType(TapScale), matching: find.byType(AnimatedScale)));
        expect(scale.scale, 1.0,
            reason: 'press-shrink is motion the OS asked to remove');
        await gesture.up();
        await tester.pump();
      });
    }
  });

  group('OS bold text is honoured', () {
    for (final dir in TextDirection.values) {
      testWidgets('body weight steps up, $dir, 360dp, scale 2.0',
          (tester) async {
        useDevice(tester);
        late TextTheme seen;
        await tester.pumpWidget(MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultFemale,
              lang: dir == TextDirection.rtl ? 'ar' : 'en'),
          builder: (context, child) {
            final mq = MediaQuery.of(context).copyWith(
              textScaler: const TextScaler.linear(2.0),
              boldText: true,
            );
            return MediaQuery(
              data: mq,
              child: Theme(
                data: AppThemes.withBoldText(Theme.of(context),
                    bold: mq.boldText),
                child: Directionality(textDirection: dir, child: child!),
              ),
            );
          },
          home: Builder(builder: (context) {
            seen = Theme.of(context).textTheme;
            return const Scaffold(body: Text('نص تجريبي sample'));
          }),
        ));
        await tester.pump();
        expect(seen.bodyMedium!.fontWeight!.value,
            greaterThan(FontWeight.w400.value),
            reason: 'boldText on, body text must actually get bolder');
        expect(seen.labelSmall!.fontWeight!.value,
            greaterThan(FontWeight.w500.value));
        expect(tester.takeException(), isNull);
      });
    }

    test('main.dart wires boldText into the theme (source guard)', () {
      final src = File('lib/main.dart').readAsStringSync();
      expect(src, contains('boldTextOf'));
      expect(src, contains('withBoldText'));
    });
  });

  group('week strip speaks date, progress and today', () {
    for (final (lang, dir, todayWord, percentMark) in [
      ('ar', TextDirection.rtl, 'اليوم', '٪'),
      ('en', TextDirection.ltr, 'Today', '%'),
    ]) {
      testWidgets('$lang, 360dp, scale 2.0', (tester) async {
        useDevice(tester);
        await Hive.box<DailyEntry>('daily_entries').clear();
        final semantics = tester.ensureSemantics();
        await tester.pumpWidget(ProviderScope(
          overrides: [
            userRoleProvider.overrideWith(
                (ref) => UserRoleNotifier()..setRole(UserRole.adultFemale)),
            localeProvider
                .overrideWith((ref) => LocaleNotifier()..setLocale(lang)),
          ],
          child: host(const WeekStrip(), dir: dir),
        ));
        await tester.pump();
        // The ring's fill is progress shown only as a drawn arc; the spoken
        // label must carry it, plus which day is today. Before this round
        // the label was the weekday alone.
        expect(find.bySemanticsLabel(RegExp('$todayWord.*0$percentMark')),
            findsOneWidget);
        expect(tester.takeException(), isNull);
        semantics.dispose();
      });
    }
  });
}
