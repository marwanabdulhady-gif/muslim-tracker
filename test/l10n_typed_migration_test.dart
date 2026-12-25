import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/l10n/generated/app_localizations_gen.dart';
import 'package:muslim_leader/logic/fatigue_mode.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/widgets/dashboard/fatigue_card.dart';

/// Typed l10n migration, first call-site group: fatigue copy + card +
/// saved-days note.
///
/// Skills applied:
/// - superpowers_coding_workflow: this file was written first and watched
///   fail (gen delegate unwired, stringly get()/fmt() still present), then
///   the smallest migration that passes it was made.
/// - flutter_official_practices: ARB + generated localizations consumed via
///   AppLocalizationsGen.of(context); a missing key is now a compile error
///   (nullable-getter: false in l10n.yaml), not a raw key on screen.
/// - flutter_i18n_rtl_performance: direction comes from the locale, never a
///   hardcoded Directionality; parity with the legacy map is asserted for
///   every migrated key in both locales, placeholders included. Plural
///   copy is untouched — fatigueEndsIn/savedDaysBody keep their exact
///   wording; Arabic ICU plurals remain Marwan's copy decision.
/// - flutter_widget_golden_a11y_testing: pinned 360dp surface
///   (physicalSize = logical * dpr, reset in tearDown), one testWidgets
///   per (locale, textScale) tuple, pump() not pumpAndSettle(), and no
///   overflow suppression anywhere.
void main() {
  const migratedFiles = [
    'lib/logic/fatigue_mode.dart',
    'lib/widgets/dashboard/fatigue_card.dart',
    'lib/widgets/dashboard/saved_days_note.dart',
  ];

  group('migration pin', () {
    test('migrated files have no stringly get()/fmt() or legacy import', () {
      for (final path in migratedFiles) {
        final source = File(path).readAsStringSync();
        // Hive.box(...).get('…') is storage, not localization — pin only
        // the l10n receiver.
        expect(source, isNot(contains("l10n.get('")), reason: '$path still stringly');
        expect(source, isNot(contains("l10n.fmt('")), reason: '$path still stringly');
        expect(source, isNot(contains("AppLocalizations.of(context).get('")),
            reason: '$path still stringly');
        expect(source, isNot(contains('l10n/app_localizations.dart')),
            reason: '$path still imports the legacy map');
        // gen_lookup.dart is the null-safe doorway to the generated class;
        // either import proves the file reads typed localizations.
        expect(
            source.contains('app_localizations_gen.dart') ||
                source.contains('l10n/gen_lookup.dart'),
            isTrue,
            reason: '$path must read the generated class');
      }
    });

    test('MaterialApp wires the generated delegate beside the legacy one', () {
      final main = File('lib/main.dart').readAsStringSync();
      expect(main, contains('AppLocalizationsGen.delegate'));
      // Legacy stays until the remaining ~900 call sites migrate.
      expect(main, contains('AppLocalizations.delegate'));
    });
  });

  group('parity with the legacy map (no copy change)', () {
    for (final code in ['en', 'ar']) {
      test('$code: every migrated string is byte-identical', () {
        final legacy = AppLocalizations(Locale(code));
        final gen = lookupAppLocalizationsGen(Locale(code));
        final plain = <String, String>{
          'fatigueAsk': gen.fatigueAsk,
          'fatigueOnNow': gen.fatigueOnNow,
          'fatigueEndNow': gen.fatigueEndNow,
          'fatigueHeadlineTired': gen.fatigueHeadlineTired,
          'fatigueHeadlineUnwell': gen.fatigueHeadlineUnwell,
          'fatigueHeadlinePressure': gen.fatigueHeadlinePressure,
          'fatigueHeadlineLow': gen.fatigueHeadlineLow,
          'fatigueHeadlineTravelling': gen.fatigueHeadlineTravelling,
          'fatigueHeadlineUnsaid': gen.fatigueHeadlineUnsaid,
          'fatigueBody': gen.fatigueBody,
          'fatigueEnded': gen.fatigueEnded,
          'savedDaysTitle': gen.savedDaysTitle,
          'savedDaysOpen': gen.savedDaysOpen,
          'insDismiss': gen.insDismiss,
        };
        plain.forEach((key, value) => expect(value, legacy.get(key), reason: key));
        // Placeholder methods. NOTE argument order: gen-l10n sorts
        // placeholders, so savedDaysBody(last, n) — not the ARB's {n}…{last}
        // reading order. Swapping them is the classic silent migration bug;
        // distinct values make a swap fail here.
        expect(gen.fatigueEndsIn('3'), legacy.fmt('fatigueEndsIn', {'n': '3'}));
        expect(
          gen.savedDaysBody('LASTDAY', 7),
          legacy.fmt('savedDaysBody', {'n': 7, 'last': 'LASTDAY'}),
        );
        // FatigueCopy now takes the generated type end to end.
        for (final r in FatigueReason.values) {
          expect(FatigueCopy.headline(r, l10n: gen), isNotEmpty);
        }
        expect(FatigueCopy.body(l10n: gen), legacy.get('fatigueBody'));
        expect(FatigueCopy.ended(l10n: gen), legacy.get('fatigueEnded'));
      });
    }
  });

  // One testWidgets per (locale, scale) tuple — never a loop inside.
  for (final (code, dir) in [('ar', TextDirection.rtl), ('en', TextDirection.ltr)]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('FatigueCard $code at 360dp, textScale $scale: direction + copy',
          (tester) async {
        tester.view.devicePixelRatio = 2.0;
        tester.view.physicalSize = const Size(360 * 2, 640 * 2);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppThemes.getTheme(UserRole.adultMale, lang: code),
              locale: Locale(code),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                AppLocalizationsGen.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const Scaffold(body: FatigueCard()),
            ),
          ),
        );
        await tester.pump();
        final context = tester.element(find.byType(FatigueCard));
        expect(Directionality.of(context), dir,
            reason: 'direction must follow the locale, not a hardcoded root');
        expect(
          find.text(AppLocalizations(Locale(code)).get('fatigueAsk')),
          findsOneWidget,
          reason: 'typed getter must render the exact legacy copy',
        );
      });
    }
  }
}
