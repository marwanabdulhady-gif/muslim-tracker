import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/farm.dart';
import 'package:muslim_leader/widgets/illustrations/flipbook.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart' show FarmPlaces;
import 'package:muslim_leader/widgets/room/country_life.dart';
import 'package:muslim_leader/widgets/room/country_outside.dart';

void main() {
  const beat = 1 / 3, hour = 36000.0; // in pages
  final moving = <String, Offset Function(double t)>{
    for (var i = 0; i < 2; i++) ...{'hen $i': (t) => CountryLife.hen(i, t).at, 'duck $i': (t) => CountryLife.duck(i, t).at},
    for (var i = 0; i < 3; i++) ...{'chick $i': (t) => CountryLife.chick(i, t).at, 'bee $i': (t) => CountryLife.bee(i, t)},
    'boat': (t) => CountryLife.boat(t).$1,
  };

  test('everything begins where it is drawn when nothing moves', () {
    expect(CountryLife.hen(0, 0).at, FarmPlaces.thing(FarmThing.hens) + CountryLife.henHome[0]);
    expect(CountryLife.hen(1, 0).at, FarmPlaces.thing(FarmThing.hens) + CountryLife.henHome[1]);
    for (final (i, o) in CountryLife.chickHome.indexed) {
      expect(CountryLife.chick(i, 0).at, FarmPlaces.thing(FarmThing.hens) + o);
    }
    expect(CountryLife.boat(0), (FarmPlaces.thing(FarmThing.boat), 0.0, 0.0));
    final d = CountryLife.donkey(0);
    expect((d.head, d.ear, d.tail, CountryLife.goat(0), CountryLife.breeze(0, 120)), (0, 0, 0, 0, 0));
    expect(CountryLife.kid(0), (0, 0));
  });

  test('nothing jumps, in the first ten minutes or after an hour', () {
    for (final MapEntry(key: name, value: at) in moving.entries) {
      for (final from in [0.0, hour]) {
        for (var t = from; t < from + 6000; t += beat) {
          expect((at(t + beat) - at(t)).distance, lessThan(1.7), reason: '$name at $t');
        }
      }
    }
    for (var t = 0.0; t < 6000; t += beat) {
      final a = CountryLife.donkey(t), b = CountryLife.donkey(t + beat);
      expect((a.head - b.head).abs(), lessThan(0.02));
      expect((a.tail - b.tail).abs(), lessThan(0.3));
      expect((CountryLife.goat(t) - CountryLife.goat(t + beat)).abs(), lessThan(0.06));
      expect((CountryLife.kid(t).$1 - CountryLife.kid(t + beat).$1).abs(), lessThan(1.7));
      expect((CountryLife.breeze(t, 90) - CountryLife.breeze(t + beat, 90)).abs(), lessThan(0.04));
    }
  });

  test('the ducks stay on the water, and the hens out of it', () {
    for (var t = 0.0; t < 3000; t += 1) {
      for (var i = 0; i < 2; i++) {
        expect(FarmPlaces.canal.contains(CountryLife.duck(i, t).at), isTrue, reason: 'duck $i at $t');
        expect(FarmPlaces.canal.contains(CountryLife.hen(i, t).at), isFalse, reason: 'hen $i at $t');
      }
      for (var i = 0; i < 3; i++) {
        expect(FarmPlaces.canal.contains(CountryLife.chick(i, t).at), isFalse, reason: 'chick $i at $t');
      }
    }
  });

  test('there is always something, and never everything', () {
    bool goes(Offset Function(double) at, double t) => (at(t + 1) - at(t)).distance > 0.25;
    final walkers = [moving['hen 0']!, moving['hen 1']!, moving['duck 0']!, moving['duck 1']!];
    var all = 0, n = 0;
    for (var t = 60.0; t < 6000; t += 5) {
      n++;
      if (walkers.every((w) => goes(w, t))) all++;
    }
    expect(all / n, lessThan(0.1));
  });

  test('the wheel goes round in fifteen seconds, and once more for whoever touches it, without a jump', () {
    expect(CountryLife.wheel(150), closeTo(2 * 3.14159265, 1e-5));
    expect(CountryLife.wheel(200, 1) - CountryLife.wheel(200), closeTo(2 * 3.14159265, 1e-5));
  });

  test('only what has come can be touched, where it is now', () {
    final few = {for (final (n, _) in CountryOutside.things(const Farm(things: 1, brings: true), 0)) n}, full = {for (final (n, _) in CountryOutside.things(const Farm(things: 8), 400)) n};
    expect(few, {'cat', 'wheel', 'ducks', 'donkey', 'tower', 'fire'});
    expect(full, {...few, 'hens', 'goat', 'boat', 'scarecrow', 'hives'});
    expect(CountryOutside.lasts.keys, containsAll(full));
    final t = 300.0, duck = CountryLife.duck(0, t).at;
    expect(CountryOutside.things(null, t).firstWhere((e) => e.$2.contains(duck)).$1, 'ducks');
  });

  test('the land is watched for longer, and still for less when the phone saves its battery', () {
    expect(Flipbook.watchedPatience, greaterThan(Flipbook.patience));
    expect(Flipbook.savingWatched, lessThan(Flipbook.patience));
  });
}
