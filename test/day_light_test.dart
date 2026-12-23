import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/day_light.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_palette.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/illustrations/base.dart';
import 'package:muslim_leader/widgets/illustrations/figures.dart';
import 'package:muslim_leader/widgets/sky/sky_strip.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return ((x > y ? x : y) + 0.05) / ((x > y ? y : x) + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final day = DateTime(2026, 12, 23);
  final s = PrayerSchedule.of(cityById(null), day);

  test('each prayer opens its own part of the day', () {
    DayPart at(DateTime t) => DayLight.at(s, t).part;
    expect(at(s.fajr.subtract(const Duration(minutes: 1))), DayPart.night);
    expect(at(s.fajr), DayPart.fajr);
    expect(at(s.sunrise), DayPart.duha);
    expect(at(s.dhuhr), DayPart.dhuhr);
    expect(at(s.asr), DayPart.asr);
    expect(at(s.maghrib), DayPart.maghrib);
    expect(at(s.isha), DayPart.isha);
  });

  test('the sun is up from sunrise to Maghrib and the moon the rest', () {
    expect(DayLight.at(s, s.sunrise).sun, 0);
    expect(DayLight.at(s, s.dhuhr).sun, closeTo(0.5, 0.03));
    expect(DayLight.at(s, s.maghrib).sun, isNull);
    expect(DayLight.at(s, s.maghrib).moon, 0);
    expect(DayLight.at(s, s.fajr).moon, inInclusiveRange(0.8, 1));
    expect(DayLight.at(s, s.asr.add(const Duration(minutes: 5))).adhan, isTrue);
    expect(DayLight.at(s, s.asr.add(const Duration(minutes: 11))).adhan, isFalse);
  });

  test('the light changes gradually, with no jumps', () {
    for (var m = 0; m < 24 * 60 - 5; m += 5) {
      final a = DayLight.at(s, day.add(Duration(minutes: m))), b = DayLight.at(s, day.add(Duration(minutes: m + 5)));
      for (final (x, y) in [(a.skyTop, b.skyTop), (a.skyLow, b.skyLow), (a.tint, b.tint)]) {
        final step = [(x.r - y.r).abs(), (x.g - y.g).abs(), (x.b - y.b).abs()].reduce((p, q) => p > q ? p : q);
        expect(step, lessThan(0.12), reason: 'minute $m');
      }
    }
  });

  testWidgets('writing stays readable at every hour', (tester) async {
    for (final role in UserRole.values) {
      final plain = AppThemes.getTheme(role, brightness: Brightness.light).extension<AppPalette>()!;
      for (var m = 0; m < 24 * 60; m += 20) {
        final l = DayLight.at(s, day.add(Duration(minutes: m)));
        final p = plain.under(PaperTint(l.tint, l.tintAmount));
        expect(_contrast(p.ink, p.paper), greaterThan(8), reason: '$role $m');
        expect(_contrast(p.ink, p.card), greaterThan(8), reason: '$role $m');
        expect(_contrast(p.muted, p.paper), greaterThan(_contrast(plain.muted, plain.paper) * 0.9), reason: '$role $m');
      }
    }
  });

  test('the moon grows to the middle of the month and shrinks after it', () {
    double lit(int d) {
      final shape = moonShape(Offset.zero, 10, d);
      var n = 0;
      for (var x = -10; x <= 10; x++) {
        for (var y = -10; y <= 10; y++) {
          if (shape.contains(Offset(x + 0.01, y + 0.01))) n++;
        }
      }
      return n / 317;
    }

    expect(lit(2), lessThan(0.15));
    expect(lit(8), closeTo(0.5, 0.15));
    expect(lit(15), greaterThan(0.93));
    expect(lit(28), lessThan(0.15));
    expect(moonShape(Offset.zero, 10, 4).contains(const Offset(9.5, 0)), isTrue); // lit from the right
    expect(moonShape(Offset.zero, 10, 26).contains(const Offset(-9.5, 0)), isTrue);
  });

  testWidgets('the roof draws at every hour, for every coach, and lights a lantern as a prayer is recorded', (tester) async {
    Widget scene(DateTime at, List<bool> lanterns, {FigureStyle coach = FigureStyle.man, int water = 3}) => MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultMale, lang: 'ar'),
          home: Column(children: [
            SkyPicture(
              light: DayLight.at(s, at),
              moonDay: 14,
              roof: Roof(lanterns: lanterns, water: water, coach: coach, mood: CoachMood.calm),
            ),
            SkyPicture(light: DayLight.at(s, at), moonDay: 14),
          ]),
        );
    const none = [false, false, false, false, false], one = [true, false, false, false, false];
    for (final at in [s.fajr, s.sunrise, s.dhuhr, s.asr, s.maghrib, s.isha]) {
      for (final coach in FigureStyle.values) {
        await tester.pumpWidget(scene(at, none, coach: coach, water: 8));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pumpWidget(scene(at, one, coach: coach, water: 0));
        await tester.pump(const Duration(milliseconds: 300)); // while it's being lit
        expect(tester.takeException(), isNull);
      }
    }
    expect(tester.getSize(find.byType(SkyPicture).first).height, SkyStrip.height);
    expect(tester.getSize(find.byType(SkyPicture).last).height, SkyStrip.lowHeight);
    await tester.tap(find.byType(Illustration)); // the coach waves back
    await tester.pump();
    await tester.pump(const Duration(seconds: 3));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
