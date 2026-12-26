import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show SemanticsNode;
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/l10n/generated/app_localizations_gen.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/settings/fun_reminders.dart';

/// gen-l10n bridge + plural audit + fallback + one a11y surface.
///
/// Skills applied: flutter_official_practices (ARB + generated
/// localizations, key parity), flutter_i18n_rtl_performance (placeholder
/// parity, ICU plurals over concatenation, Arabic's six CLDR forms),
/// flutter_accessibility_as_code (48dp targets, semantics on every
/// interactive node, state never colour-only), and
/// flutter_widget_golden_a11y_testing (pinned 360dp device, Arabic RTL,
/// computed geometry instead of blessed pixels).
///
/// The runtime source is still the hand-written stringly map
/// (925 get()/fmt() call sites, some dynamic-keyed). l10n.yaml sends
/// official gen-l10n output to lib/l10n/generated/ under a distinct class
/// name, unwired from MaterialApp. These tests prove the generated class
/// agrees with the runtime map, so migrating call sites later is a
/// mechanical step with a safety net, not a leap.
void main() {
  Map<String, dynamic> arb(String loc) =>
      jsonDecode(File('lib/l10n/app_$loc.arb').readAsStringSync())
          as Map<String, dynamic>;
  final enArb = arb('en')..remove('@@locale');
  final arArb = arb('ar')..remove('@@locale');
  final en = AppLocalizations(const Locale('en'));
  final ar = AppLocalizations(const Locale('ar'));
  final genEn = lookupAppLocalizationsGen(const Locale('en'));
  final genAr = lookupAppLocalizationsGen(const Locale('ar'));

  group('gen-l10n bridge', () {
    test('generated class covers exactly en + ar, non-nullable getter', () {
      expect(
        AppLocalizationsGen.supportedLocales.map((l) => l.languageCode),
        containsAll(<String>['en', 'ar']),
      );
      expect(genEn.today, en.get('today'));
      expect(genAr.today, ar.get('today'));
    });

    test('plain and placeholder strings agree with the runtime map', () {
      // Plain getters, including an apostrophe string (ICU quoting trap).
      expect(genEn.appTitle, en.get('appTitle'));
      expect(genAr.appTitle, ar.get('appTitle'));
      expect(genEn.rakaat, en.get('rakaat'));
      expect(genAr.fajr, ar.get('fajr'));
      // Placeholder methods: gen-l10n defaults undeclared placeholders to
      // Object, which matches fmt()'s Map<String, Object> contract.
      expect(genEn.readPages(3), en.fmt('readPages', {'n': 3}));
      expect(genAr.readPages(3), ar.fmt('readPages', {'n': 3}));
      expect(
        genEn.hoursMinutesShort(2, 30),
        en.fmt('hoursMinutesShort', {'h': 2, 'm': 30}),
      );
      expect(
        genAr.hoursMinutesShort(2, 30),
        ar.fmt('hoursMinutesShort', {'h': 2, 'm': 30}),
      );
      expect(genEn.nDays(7), en.fmt('nDays', {'n': 7}));
      expect(genAr.nDays(7), ar.fmt('nDays', {'n': 7}));
    });

    test('every placeholder name matches across locales (all placeholder keys)', () {
      Set<String> placeholders(Object? v) =>
          RegExp(r'\{(\w+)\}').allMatches(v as String).map((m) => m.group(1)!).toSet();
      var withPlaceholders = 0;
      for (final key in enArb.keys) {
        final e = placeholders(enArb[key]);
        if (e.isNotEmpty) withPlaceholders++;
        expect(placeholders(arArb[key]), e,
            reason: '$key: a renamed placeholder breaks one locale at runtime');
      }
      // 77 since 2026-12-25: dayPercentComplete ({pct}) for the week
      // strip's spoken progress.
      expect(withPlaceholders, 77,
          reason: 'placeholder-key count changed; update this pin deliberately');
    });
  });

  group('plural audit', () {
    test('no ICU plurals yet, and the count-key debt is pinned', () {
      // Arabic has six CLDR plural categories (zero/one/two/few/many/
      // other); English has two. Today ZERO keys use ICU {n, plural, …}:
      // every counted noun is a single fixed form with {n} substituted,
      // which is grammatically wrong for some counts in Arabic
      // (e.g. readPages «قرأت {n} صفحات» for n=1 or n=2). Converting all
      // of them is a copy decision for Marwan, not a mechanical edit, so
      // this pins the debt: a NEW count-placeholder key must either use
      // ICU plural or consciously raise this number in the same change.
      final icuPlural = RegExp(r'\{\w+,\s*plural,');
      final countKey = RegExp(r'\{(n|count|days|m|num|x)\}');
      var plurals = 0;
      var countKeys = 0;
      for (final key in enArb.keys) {
        if (icuPlural.hasMatch(enArb[key] as String) ||
            icuPlural.hasMatch(arArb[key] as String)) {
          plurals++;
        }
        if (countKey.hasMatch(enArb[key] as String)) countKeys++;
      }
      expect(plurals, 0,
          reason: 'an ICU plural appeared — good; update this audit and '
              'check the Arabic side carries all six CLDR forms');
      expect(countKeys, lessThanOrEqualTo(49),
          reason: 'count-placeholder keys grew to $countKeys without ICU '
              'plurals; Arabic grammar for 1/2/3-10/11+ will be wrong');
    });
  });

  group('fallback chain', () {
    test('unsupported locale falls back to English, not raw keys', () {
      final fr = AppLocalizations(const Locale('fr'));
      expect(fr.get('today'), en.get('today'));
      expect(fr.get('today'), isNot('today'));
    });

    test('a key missing everywhere still returns the key (dynamic-key probe)',
        () {
      // rel_*/cur_* call sites compare get() against the key to detect a
      // missing entry; that contract must survive the fallback chain.
      expect(en.get('thisKeyDoesNotExist'), 'thisKeyDoesNotExist');
      expect(ar.get('thisKeyDoesNotExist'), 'thisKeyDoesNotExist');
      expect(AppLocalizations(const Locale('fr')).get('thisKeyDoesNotExist'),
          'thisKeyDoesNotExist');
    });
  });

  group('fun reminders a11y (Arabic RTL, pinned 360dp)', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      if (!Hive.isBoxOpen('settings')) {
        await Hive.openBox('settings', bytes: Uint8List(0));
      }
    });

    testWidgets('toggle and option pills meet 48dp with spoken state',
        (tester) async {
      // Pin the device first (flutter_widget_golden_a11y_testing): the
      // default 800x600 surface is wider than any phone.
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(360 * 3, 800 * 3);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(tester.view.reset);
      // Water nudge on, so its option pills are on screen.
      await Hive.box('settings').put('remindWater', true);
      addTearDown(() => Hive.box('settings').delete('remindWater'));

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
            locale: const Locale('ar'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('ar'), Locale('en')],
            home: const Scaffold(
              body: SingleChildScrollView(child: FunRemindersCard()),
            ),
          ),
        ),
      );
      // Step the clock: one big pump leaves flutter_animate at opacity 0,
      // which excludes the tiles from the semantics tree entirely.
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pump(const Duration(milliseconds: 600));

      // The mood toggle: drawn 62x34, hit area must be >=48dp tall, and
      // its toggled state must be spoken, not colour/emoji only.

      // Walk the real semantics tree (ExcludeSemantics between the
      // Semantics widget and its GestureDetector defeats getSemantics).
      SemanticsNode nodeWithLabel(String label) {
        SemanticsNode? found;
        void walk(SemanticsNode node) {
          if (node.label == label) found = node;
          node.visitChildren((child) {
            walk(child);
            return true;
          });
        }
        walk(tester.binding.pipelineOwner.semanticsOwner!.rootSemanticsNode!);
        expect(found, isNotNull, reason: 'no semantics node labelled $label');
        return found!;
      }
      Finder semanticsWith(String label) => find.byWidgetPredicate(
            (w) => w is Semantics && w.properties.label == label,
          );
      final toggleLabel = ar.get('waterNudge');
      final toggle = semanticsWith(toggleLabel);
      expect(toggle, findsOneWidget);
      expect(tester.getSize(toggle).height, greaterThanOrEqualTo(48),
          reason: 'toggle hit area under the 48dp standard');
      expect(
        nodeWithLabel(toggleLabel),
        matchesSemantics(
          label: toggleLabel,
          isButton: true,
          hasToggledState: true,
          isToggled: true,
          hasTapAction: true,
        ),
      );

      // The "every 2h" pill is the selected default (waterEvery = 2):
      // selected must reach a screen reader, and the target is 48dp.
      final pillLabel = ar.get('every2h');
      final pill = semanticsWith(pillLabel);
      expect(pill, findsOneWidget);
      expect(tester.getSize(pill).height, greaterThanOrEqualTo(48),
          reason: 'pill hit area under the 48dp standard');
      expect(
        nodeWithLabel(pillLabel),
        matchesSemantics(
          label: pillLabel,
          isButton: true,
          hasSelectedState: true,
          isSelected: true,
          hasTapAction: true,
        ),
      );
      semantics.dispose();
    });
  });
}
