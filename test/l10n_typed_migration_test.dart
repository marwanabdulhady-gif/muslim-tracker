import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/l10n/generated/app_localizations_gen.dart';
import 'package:muslim_leader/logic/fatigue_mode.dart';
import 'package:muslim_leader/logic/vitality.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/widgets/dashboard/fatigue_card.dart';
import 'package:muslim_leader/widgets/dashboard/vitality_card.dart';

import 'helpers/test_helper.dart';

/// Typed l10n migration, first call-site group: fatigue copy + card +
/// saved-days note. Second group: vitality card + entry sheet + health
/// snackbars + suggestion copy (26 call sites, 30 keys; the two dynamic
/// titleKey/bodyKey sites become a typed kind switch, same as FatigueCopy).
/// No vitality string carries a placeholder, so no plural copy is invented
/// or altered — the baked minute counts stay byte-identical.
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
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await openTestBoxes();
  });

  const migratedFiles = [
    'lib/logic/fatigue_mode.dart',
    'lib/widgets/dashboard/fatigue_card.dart',
    'lib/widgets/dashboard/saved_days_note.dart',
    'lib/logic/vitality.dart',
    'lib/widgets/dashboard/vitality_card.dart',
  ];

  group('migration pin', () {
    test('migrated files have no stringly get()/fmt() or legacy import', () {
      for (final path in migratedFiles) {
        final source = File(path).readAsStringSync();
        // Hive.box(...).get('…') is storage, not localization — pin only
        // the l10n receiver.
        expect(source, isNot(contains("l10n.get('")),
            reason: '$path still stringly');
        expect(source, isNot(contains("l10n.fmt('")),
            reason: '$path still stringly');
        expect(source, isNot(contains("AppLocalizations.of(context).get('")),
            reason: '$path still stringly');
        expect(source, isNot(contains('l10n/app_localizations.dart')),
            reason: '$path still imports the legacy map');
        // Dynamic-key fields are the other stringly door: a suggestion
        // carrying 'vitalityWalk' as data can typo silently. Typed kinds
        // switch to generated getters instead.
        expect(source, isNot(contains('titleKey')),
            reason: '$path still stringly');
        expect(source, isNot(contains('bodyKey')),
            reason: '$path still stringly');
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
        plain.forEach(
            (key, value) => expect(value, legacy.get(key), reason: key));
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

      test('$code: every vitality string is byte-identical', () {
        final legacy = AppLocalizations(Locale(code));
        final gen = lookupAppLocalizationsGen(Locale(code));
        final plain = <String, String>{
          'vitalityTitle': gen.vitalityTitle,
          'vitalityHint': gen.vitalityHint,
          'vitalityLocalNote': gen.vitalityLocalNote,
          'vitalityEmpty': gen.vitalityEmpty,
          'vitalityAddManual': gen.vitalityAddManual,
          'vitalityReadHealth': gen.vitalityReadHealth,
          'vitalitySteps': gen.vitalitySteps,
          'vitalitySleep': gen.vitalitySleep,
          'vitalityExercise': gen.vitalityExercise,
          'vitalityFastingOn': gen.vitalityFastingOn,
          'vitalityStrengthNote': gen.vitalityStrengthNote,
          'vitalityEdit': gen.vitalityEdit,
          'vitalityClear': gen.vitalityClear,
          'vitalityEntryTitle': gen.vitalityEntryTitle,
          'vitalityEntryHint': gen.vitalityEntryHint,
          'vitalitySleepMinutes': gen.vitalitySleepMinutes,
          'vitalityExerciseMinutes': gen.vitalityExerciseMinutes,
          'vitalityFasting': gen.vitalityFasting,
          'save': gen.save,
          'vitalityHealthDenied': gen.vitalityHealthDenied,
          'vitalityHealthEmpty': gen.vitalityHealthEmpty,
          'vitalityHealthUnavailable': gen.vitalityHealthUnavailable,
        };
        plain.forEach(
            (key, value) => expect(value, legacy.get(key), reason: key));
        // The four suggestion kinds resolve to the exact legacy pairs the
        // old titleKey/bodyKey data named.
        final suggestions = <(VitalitySuggestion, String, String)>[
          (
            VitalitySuggestion.unavailable,
            'vitalityUnavailable',
            'vitalityUnavailableBody'
          ),
          (
            vitalitySuggestion(const VitalityDay(fasting: true)),
            'vitalityStretch',
            'vitalityStretchBody'
          ),
          (
            vitalitySuggestion(const VitalityDay()),
            'vitalityWalk',
            'vitalityWalkBody'
          ),
          (
            vitalityStrengthSuggestion,
            'vitalityStrength',
            'vitalityStrengthBody'
          ),
        ];
        for (final (suggestion, titleKey, bodyKey) in suggestions) {
          expect(
              VitalityCopy.title(suggestion, l10n: gen), legacy.get(titleKey),
              reason: titleKey);
          expect(VitalityCopy.body(suggestion, l10n: gen), legacy.get(bodyKey),
              reason: bodyKey);
        }
      });
    }
  });

  // One testWidgets per (locale, scale) tuple — never a loop inside.
  for (final (code, dir) in [
    ('ar', TextDirection.rtl),
    ('en', TextDirection.ltr)
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'FatigueCard $code at 360dp, textScale $scale: direction + copy',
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

  // VitalityCard, same pinned-surface discipline. The settings box starts
  // empty, so the card renders its unavailable/empty branch; the title and
  // empty copy prove the typed getters, Directionality proves RTL follows
  // the locale. The gen delegate is deliberately omitted here — older
  // harnesses (vitality_test.dart) pump this card without it, and the
  // genL10n fallback must keep them rendering in the ambient locale.
  for (final (code, dir) in [
    ('ar', TextDirection.rtl),
    ('en', TextDirection.ltr)
  ]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets(
          'VitalityCard $code at 360dp, textScale $scale: direction + copy',
          (tester) async {
        tester.view.devicePixelRatio = 2.0;
        tester.view.physicalSize = const Size(360 * 2, 640 * 2);
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              theme: AppThemes.getTheme(UserRole.adultFemale, lang: code),
              locale: Locale(code),
              supportedLocales: const [Locale('en'), Locale('ar')],
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(scale)),
                child: child!,
              ),
              home: const Scaffold(
                body: SingleChildScrollView(child: VitalityCard()),
              ),
            ),
          ),
        );
        await tester.pump();
        final context = tester.element(find.byType(VitalityCard));
        expect(Directionality.of(context), dir,
            reason: 'direction must follow the locale, not a hardcoded root');
        final legacy = AppLocalizations(Locale(code));
        expect(find.text(legacy.get('vitalityTitle')), findsOneWidget,
            reason: 'typed getter must render the exact legacy copy');
        expect(find.text(legacy.get('vitalityEmpty')), findsOneWidget,
            reason: 'typed getter must render the exact legacy copy');
      });
    }
  }
}
