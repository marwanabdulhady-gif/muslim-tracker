import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/ambience.dart';
import 'package:muslim_leader/logic/day_light.dart';
import 'package:muslim_leader/logic/prayer_schedule.dart';
import 'package:muslim_leader/logic/room_look.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(openTestBoxes);
  setUp(() => Hive.box('settings').clear());

  RoomLook now() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c.read(roomLookProvider);
  }

  test('the room follows the city', () {
    expect(RoomLook.of(cityById('cairo')), RoomLook.egypt);
    expect(RoomLook.of(cityById('makkah')), RoomLook.hijaz);
    expect(RoomLook.of(cityById('madinah')), RoomLook.hijaz);
    expect(RoomLook.of(cityById('jeddah')), RoomLook.jeddah);
    expect(RoomLook.of(cityById('riyadh')), RoomLook.sa);
    expect(RoomLook.of(cityById('casablanca')), RoomLook.ma);
    expect(RoomLook.of(cityById('tunis')), RoomLook.tn);
  });

  test('without a city the room keeps its own look, and a chosen one wins over the city', () async {
    expect(now(), RoomLook.korrasti);
    await Hive.box('settings').put('cityId', 'cairo');
    expect(now(), RoomLook.egypt);

    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(roomLookChoiceProvider.notifier).set(RoomLook.jeddah);
    expect(c.read(roomLookProvider), RoomLook.jeddah);
    expect(now(), RoomLook.jeddah);
    c.read(roomLookChoiceProvider.notifier).set(null);
    expect(c.read(roomLookProvider), RoomLook.egypt);
  });

  test('a printed page says nothing of the days of rest or fasting', () {
    final sun = PrayerSchedule.of(cityById(null), DateTime(2026, 12, 27));
    final light = DayLight.at(sun, sun.isha), noon = DayLight.at(sun, sun.dhuhr);
    final paper = Ambience(light: light, resting: true, fasting: true, look: RoomLook.egypt).onPaper(noon);
    expect((paper.resting, paper.fasting, paper.look), (false, false, RoomLook.egypt));
    expect(paper.light, noon);
  });
}
