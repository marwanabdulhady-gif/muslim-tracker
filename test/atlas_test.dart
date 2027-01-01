import 'dart:io';
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:muslim_leader/data/atlas_data.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/coach_look.dart';
import 'package:muslim_leader/providers/companion_provider.dart';
import 'package:muslim_leader/widgets/illustrations/atlas_house.dart';
import 'package:muslim_leader/widgets/illustrations/base.dart';

void main() {
  setUpAll(() async => Hive.openBox('settings', bytes: Uint8List(0)));
  setUp(() => Hive.box('settings').clear());

  AppLocalizations l10n(String code) => AppLocalizations(Locale(code));

  test('the atlas holds the fifteen countries, each in the wardrobe in order', () {
    expect(atlasCountries.length, 15);
    expect(atlasCountries.map((c) => c.id).toSet().length, 15);
    for (final (i, country) in atlasCountries.indexed) {
      expect(country.person, i);
      expect(country.look.name, country.id);
      expect(CoachLook(person: i).encode(), CoachLook.decode(CoachLook(person: i).encode()).encode());
    }
  });

  test('every plate is in the bundle', () {
    for (final country in atlasCountries) {
      expect(File(country.roomAsset).existsSync(), isTrue, reason: country.roomAsset);
      expect(File(country.houseAsset).existsSync(), isTrue, reason: country.houseAsset);
    }
    for (final plate in atlasPlates) {
      expect(File(plate.asset).existsSync(), isTrue, reason: plate.asset);
    }
  });

  test('each country has its whole page in Arabic and English', () {
    for (final country in atlasCountries) {
      for (final l in [l10n('ar'), l10n('en')]) {
        for (final line in [
          country.houseTitle(l),
          country.marks(l),
          country.arch(l),
          country.attire(l),
          country.beard(l),
          country.hijab(l),
          country.extras(l),
        ]) {
          expect(line.isNotEmpty, isTrue, reason: country.id);
        }
      }
    }
  });

  test('a look from before the atlas moves into its new place', () {
    // the old wardrobe: Saudi, Egyptian, Moroccan, Pakistani, Sudanese
    expect(CoachLook.migrated('0,-1,-1,-1,-1,-1,0,0,1,2,0'), startsWith('1,'));
    expect(CoachLook.migrated('1,-1,-1,-1,-1,-1,0,0,1,2,0'), startsWith('0,'));
    expect(CoachLook.migrated('4,-1,-1,-1,-1,-1,0,0,1,2,0'), startsWith('7,'));
    expect(CoachLook.migrated('12,-1,-1,-1,-1,-1,0,0,1,2,0'), startsWith('12,'));
  });

  test('the chosen attire is kept', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    c.read(coachLookProvider.notifier).set(const CoachLook(person: 9, clothes: 2));
    expect(c.read(coachLookProvider), const CoachLook(person: 9, clothes: 2));
    expect(Hive.box('settings').get('coachLook2'), const CoachLook(person: 9, clothes: 2).encode());
  });

  test('the names of the countries and their attires are spoken in both tongues', () {
    final ar = l10n('ar'), en = l10n('en');
    for (var i = 0; i < CoachLook.people; i++) {
      expect(ar.get('lookPerson$i'), isNot('lookPerson$i'), reason: 'ar lookPerson$i');
      expect(en.get('lookPerson$i'), isNot('lookPerson$i'), reason: 'en lookPerson$i');
    }
    for (final country in atlasCountries) {
      expect(ar.get('roomLook_${country.id}'), isNot('roomLook_${country.id}'), reason: country.id);
    }
    expect(ar.get('atlasTitle'), isNot('atlasTitle'));
    expect(en.get('atlasTitle'), isNot('atlasTitle'));
  });

  test('the drawn houses paint without trouble, in ink and water', () {
    const c = IlloColors(ink: Color(0xFF33261E), accent: Color(0xFFB8564B), paper: Color(0xFFFFFBF2), soft: Color(0x22B8564B));
    for (final country in atlasCountries) {
      final recorder = PictureRecorder();
      country.house(Canvas(recorder), const Size(100, 100), 0.5, 0, c);
      recorder.endRecording();
    }
  });
}
