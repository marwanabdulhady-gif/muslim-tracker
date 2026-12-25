import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/seasonal_resolver.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/reward_term_provider.dart';
import 'package:muslim_leader/theme/app_palette.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/theme/seasonal_palettes.dart';
import 'package:muslim_leader/widgets/ui/seasonal_ornament.dart';

double _relativeLuminance(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double _contrastRatio(Color fg, Color bg) {
  final la = _relativeLuminance(fg);
  final lb = _relativeLuminance(bg);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

void main() {
  group('SeasonalDress WCAG AA contrast', () {
    for (final event in SeasonalEvent.values) {
      for (final brightness in Brightness.values) {
        test('${event.name} (${brightness.name}) meets AA >= 4.5:1 for ink and pen on paper & card', () {
          final dress = SeasonalDress.of(event, brightness);
          expect(
            _contrastRatio(dress.ink, dress.paper),
            greaterThanOrEqualTo(4.5),
            reason: 'ink on paper too low for ${event.name}/${brightness.name}',
          );
          expect(
            _contrastRatio(dress.pen, dress.paper),
            greaterThanOrEqualTo(4.5),
            reason: 'pen on paper too low for ${event.name}/${brightness.name}',
          );
          expect(
            _contrastRatio(dress.ink, dress.card),
            greaterThanOrEqualTo(4.5),
            reason: 'ink on card too low for ${event.name}/${brightness.name}',
          );
          expect(
            _contrastRatio(dress.pen, dress.card),
            greaterThanOrEqualTo(4.5),
            reason: 'pen on card too low for ${event.name}/${brightness.name}',
          );
        });
      }
    }
  });

  group('AppThemes seasonal integration', () {
    test('passes phase flags and harmonizes palette for adults', () {
      const phase = SeasonalPhase(
        hijriYear: 1448,
        hijriMonth: 12,
        hijriDay: 9,
        isArafah: true,
      );
      final theme = AppThemes.getTheme(
        UserRole.adultMale,
        brightness: Brightness.dark,
        season: SeasonalEvent.dhulHijjah,
        phase: phase,
      );
      final decor = theme.extension<SeasonalDecor>()!;
      final palette = theme.extension<AppPalette>()!;
      final dress = SeasonalDress.of(SeasonalEvent.dhulHijjah, Brightness.dark);
      expect(decor.isSeasonal, isTrue);
      expect(decor.isArafah, isTrue);
      expect(decor.tashreeqDay, isFalse);
      expect(palette.paper, dress.paper);
      expect(palette.card, dress.card);
      expect(palette.pen, dress.pen);
      expect(palette.heroGradient, dress.heroGradient);
    });

    test('child role keeps kid theme unchanged', () {
      final plain = AppThemes.getTheme(UserRole.child);
      final ramadan = AppThemes.getTheme(UserRole.child, season: SeasonalEvent.ramadan);
      expect(
        ramadan.extension<AppPalette>()!.paper,
        plain.extension<AppPalette>()!.paper,
      );
    });
  });

  group('SeasonalOrnamentLayer & TenNightsStars', () {
    testWidgets('paints every ornament type cleanly without BlendMode.clear crash', (tester) async {
      for (final event in SeasonalEvent.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppThemes.getTheme(
              UserRole.adultMale,
              season: event,
              phase: const SeasonalPhase(isArafah: true, tashreeqDay: true),
            ),
            home: const Scaffold(
              body: SeasonalOrnamentLayer(
                progress: 0.6,
                child: SizedBox(width: 360, height: 60),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull, reason: 'Failed painting ${event.name}');
      }
    });

    testWidgets('TenNightsStars renders 10 stars cleanly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: TenNightsStars(currentNight: 27, accent: Colors.amber),
          ),
        ),
      );
      expect(find.byIcon(Icons.star_rounded), findsNWidgets(7));
      expect(find.byIcon(Icons.star_outline_rounded), findsNWidgets(3));
    });
  });

  group('RewardTerm l10n coverage', () {
    test('every RewardTerm has non-empty Arabic and English labels', () {
      final ar = AppLocalizations(const Locale('ar'));
      final en = AppLocalizations(const Locale('en'));
      for (final term in RewardTerm.values) {
        expect(ar.get(term.l10nKey), isNotEmpty);
        expect(en.get(term.l10nKey), isNotEmpty);
      }
    });
  });

  group('Seasonal intensity (deeper themes)', () {
    test('ramadan ramps up through the month', () {
      final d1 = seasonalIntensity(SeasonalEvent.ramadan, const SeasonalPhase(hijriMonth: 9, hijriDay: 1));
      final d10 = seasonalIntensity(SeasonalEvent.ramadan, const SeasonalPhase(hijriMonth: 9, hijriDay: 10));
      final d20 = seasonalIntensity(SeasonalEvent.ramadan, const SeasonalPhase(hijriMonth: 9, hijriDay: 20));
      expect(d1, lessThan(d10));
      expect(d10, lessThan(d20));
      expect(d20, lessThanOrEqualTo(1.0));
    });

    test('last ten: odd nights glow brighter than even', () {
      const odd = SeasonalPhase(hijriMonth: 9, hijriDay: 27, oddNight: true);
      const even = SeasonalPhase(hijriMonth: 9, hijriDay: 26, oddNight: false);
      expect(
        seasonalIntensity(SeasonalEvent.lastTenNights, odd),
        greaterThan(seasonalIntensity(SeasonalEvent.lastTenNights, even)),
      );
    });

    test('none season is zero, isra miraj is full', () {
      expect(seasonalIntensity(SeasonalEvent.none, SeasonalPhase.none), 0);
      expect(seasonalIntensity(SeasonalEvent.israMiraj, SeasonalPhase.none), 1.0);
    });

    test('theme decor carries intensity and oddNight', () {
      const phase = SeasonalPhase(hijriMonth: 9, hijriDay: 27, oddNight: true);
      final theme = AppThemes.getTheme(
        UserRole.adultMale,
        season: SeasonalEvent.lastTenNights,
        phase: phase,
      );
      final decor = theme.extension<SeasonalDecor>()!;
      expect(decor.intensity, greaterThan(0.8));
      expect(decor.oddNight, isTrue);
    });
  });

  group('Grandmother + adhan l10n coverage', () {
    test('new keys exist in both locales', () {
      final ar = AppLocalizations(const Locale('ar'));
      final en = AppLocalizations(const Locale('en'));
      for (final key in [
        'notifAdhanTitle',
        'notifAdhanBody',
        'adhanReminders',
        'habitHidden',
        'taskRemoved',
        'todayStepTitle',
        'todayStepTap',
        'todayStepDone',
        'recitationTitle',
        'recitationSub',
        'recitationPlay',
        'recitationPause',
        'recitationMore',
        'recitationNeedsNet',
        'recitationNeedsNetNote',
      ]) {
        // get() falls back to the key itself — so assert the real string exists.
        expect(ar.get(key), isNot(key), reason: 'ar $key missing');
        expect(en.get(key), isNot(key), reason: 'en $key missing');
        expect(ar.get(key), isNotEmpty, reason: 'ar $key');
        expect(en.get(key), isNotEmpty, reason: 'en $key');
      }
      expect(en.get('notifAdhanTitle'), contains('{p}'));
      expect(ar.get('notifAdhanTitle'), contains('{p}'));
    });
  });
}
