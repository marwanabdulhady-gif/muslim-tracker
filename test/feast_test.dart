import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/feast.dart';
import 'package:muslim_leader/logic/seasonal_resolver.dart';
import 'package:muslim_leader/providers/feast_provider.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/providers/seasonal_provider.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(openTestBoxes);

  test('the sheep comes small before Dhul-Hijjah, grows daily, and is gone after Eid', () {
    double? size(int month, int day) => Feast.on(month: month, day: day).sheep;
    expect(size(11, 20), isNull);
    expect(size(11, 21), 0);
    final days = [for (var d = 21; d <= 30; d++) size(11, d)!, for (var d = 1; d <= 10; d++) size(12, d)!];
    for (var i = 1; i < days.length; i++) {
      expect(days[i], greaterThan(days[i - 1]));
    }
    expect(days.last, 1);
    expect(size(12, 11), isNull);
    expect(Feast.on(month: 12, day: 11, event: SeasonalEvent.eidAdha).sharing, isTrue);
    expect([Feast.on(month: 12, day: 8).dressed, Feast.on(month: 12, day: 9).dressed], [false, true]);
  });

  test('the days left are right in a month of 29 and of 30', () {
    expect(Feast.on(month: 11, day: 29, monthDays: 29).left, 10);
    expect(Feast.on(month: 11, day: 29).left, 11);
    expect(Feast.on(month: 12, day: 10).left, 0);
  });

  test('a lantern for every day of Ramadan already gone', () {
    int lamps(int day) => Feast.on(month: 9, day: day, event: day > 20 ? SeasonalEvent.lastTenNights : SeasonalEvent.ramadan).lamps;
    expect([lamps(1), lamps(2), lamps(21), lamps(30)], [0, 1, 20, 29]);
    expect(Feast.on(month: 10, day: 5).lamps, 0);
  });

  Future<ProviderContainer> at(DateTime now, {SeasonalMode mode = SeasonalMode.automatic, SeasonalEvent pinned = SeasonalEvent.ramadan}) async {
    final c = ProviderContainer(overrides: clockAt(now));
    addTearDown(c.dispose);
    c.read(seasonalModeProvider.notifier).set(mode);
    c.read(seasonalPinnedProvider.notifier).set(pinned);
    c.listen(nowProvider, (_, __) {});
    await c.read(nowProvider.future);
    return c;
  }

  // 10 Dhul-Hijjah 1448 is 16 May 2027 in the calendar the app uses
  final eid = SeasonalResolver.hijri(DateTime(2027, 5, 16, 9));
  test('the real calendar: before the season, on the day, and at its maghrib', () async {
    expect((eid.month, eid.day), (12, 10));
    final before = await at(DateTime(2027, 5, 1, 9));
    expect(before.read(seasonalProvider).event, SeasonalEvent.none);
    expect(before.read(feastProvider).sheep, inInclusiveRange(0.1, 0.5));
    expect(before.read(feastProvider).left, 15);
    expect((await at(DateTime(2027, 5, 16, 9))).read(feastProvider).sheep, 1);
    expect((await at(DateTime(2027, 5, 16, 21))).read(feastProvider).sharing, isTrue);
  });

  test('nothing when the seasons are off, and a picked season has its own day', () async {
    expect((await at(DateTime(2027, 5, 1, 9), mode: SeasonalMode.off)).read(feastProvider).sheep, isNull);
    expect((await at(DateTime(2027, 1, 1, 9), mode: SeasonalMode.pinned, pinned: SeasonalEvent.eidAdha)).read(feastProvider).sheep, 1);
  });
}
