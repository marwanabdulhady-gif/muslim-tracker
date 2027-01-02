import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/atlas_data.dart';
import 'package:muslim_leader/data/three_scene.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/coach_look.dart';
import 'package:muslim_leader/logic/room_look.dart';

void main() {
  AppLocalizations l10n(String code) => AppLocalizations(Locale(code));

  test('the book holds the fifteen countries in the wardrobe order', () {
    expect(threeSceneCountries.length, 15);
    expect(threeSceneCountries.map((c) => c.id).toSet().length, 15);
    for (final (i, c) in threeSceneCountries.indexed) {
      // A person index means the same country in the wardrobe and in the book.
      expect(c.person, i, reason: c.id);
      // And its room is the room the wardrobe gives that country.
      expect(atlasCountries[i].look, c.room, reason: c.id);
    }
  });

  test('every drawing is in the bundle', () {
    for (final c in threeSceneCountries) {
      for (final asset in [c.houseAsset, c.personAsset(her: false), c.personAsset(her: true), c.roomAsset]) {
        expect(File(asset).existsSync(), isTrue, reason: asset);
        expect(File(asset).lengthSync(), greaterThan(2000), reason: asset);
      }
    }
    for (final asset in [threeSceneGuideHis, threeSceneGuideHers]) {
      expect(File(asset).existsSync(), isTrue, reason: asset);
    }
  });

  test('the bundle registers the folder the drawings live in', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/three/'));
  });

  test('every country has its names and its clothes in both tongues', () {
    for (final c in threeSceneCountries) {
      for (final field in [c.ar, c.en, c.houseAr, c.houseEn, c.wearM, c.wearF]) {
        expect(field.trim().isNotEmpty, isTrue, reason: c.id);
      }
      expect(c.ar, isNot(c.en), reason: c.id);
    }
  });

  test('a country is found by its id and a room by its look', () {
    for (final c in threeSceneCountries) {
      expect(threeSceneOf(c.id).id, c.id);
      expect(threeSceneId(c.room), c.id);
      expect(RoomLook.values.contains(c.room), isTrue, reason: c.id);
    }
    // An id the book does not know falls back to the first house, not a crash.
    expect(threeSceneOf('nowhere').id, 'egypt');
  });

  test('the names of the book’s pages open in both tongues', () {
    final ar = l10n('ar'), en = l10n('en');
    for (final key in [
      'sceneRoomOpen',
      'sceneOpenLook',
      'sceneRoomTitle',
      'sceneRoomNote',
      'sceneLookTitle',
      'sceneLookNote',
      'sceneOwnRoom',
      'sceneOwnRoomNote',
      'sceneBookTitle',
    ]) {
      expect(ar.get(key), isNot(key), reason: 'ar $key');
      expect(en.get(key), isNot(key), reason: 'en $key');
    }
  });

  test('picking a country from the book dresses the coach in its clothes', () {
    const look = CoachLook(person: 0);
    final picked = look.copyWith(person: threeSceneCountries[9].person, head: -1, headColor: -1, clothes: -1, skin: -1);
    expect(picked.person, 9);
    expect(CoachLook.decode(picked.encode()).person, 9);
    expect(CoachLook.people, threeSceneCountries.length);
  });
}
