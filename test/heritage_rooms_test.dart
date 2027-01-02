import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/heritage_rooms.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/widgets/illustrations/room.dart';
import 'package:muslim_leader/widgets/room/heritage_room.dart';

void main() {
  AppLocalizations l10n(String code) => AppLocalizations(Locale(code));

  test('the atlases hold thirty rooms, numbered as the atlases number them', () {
    expect(heritageRooms.length, 30);
    expect(heritageRooms.map((r) => r.id).toSet().length, 30);
    expect(heritageOf(HeritageAtlas.egypt).length, 8);
    expect(heritageOf(HeritageAtlas.levant).length, 5);
    expect(heritageOf(HeritageAtlas.morocco).length, 7);
    expect(heritageOf(HeritageAtlas.saudi).length, 10);
    for (final r in heritageRooms) {
      expect(r.id.startsWith('${r.atlas}_'), isTrue, reason: r.id);
    }
  });

  test('every room picture is in the bundle', () {
    for (final r in heritageRooms) {
      final file = File(r.asset);
      expect(file.existsSync(), isTrue, reason: r.asset);
      expect(file.lengthSync(), greaterThan(4000), reason: r.asset);
    }
  });

  test('the bundle registers the folder the pictures live in', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/heritage/'));
  });

  test('every room has its names in both tongues', () {
    for (final r in heritageRooms) {
      expect(r.ar.trim().isNotEmpty, isTrue, reason: r.id);
      expect(r.en.trim().isNotEmpty, isTrue, reason: r.id);
      expect(r.ar, isNot(r.en), reason: r.id);
      expect(r.name(l10n('ar')), r.ar, reason: r.id);
      expect(r.name(l10n('en')), r.en, reason: r.id);
    }
    for (final a in HeritageAtlas.values) {
      expect(a.name(l10n('ar')), a.ar);
      expect(a.name(l10n('en')), a.en);
    }
  });

  test('every room’s floor was read off its picture', () {
    for (final r in heritageRooms) {
      // the picture's own size, and the three corners of its floor
      expect(r.width, greaterThan(300), reason: r.id);
      expect(r.height, greaterThan(150), reason: r.id);
      for (final corner in [r.near, r.left, r.right]) {
        expect(corner.dx, inInclusiveRange(0.0, 1.0), reason: r.id);
        expect(corner.dy, inInclusiveRange(0.0, 1.0), reason: r.id);
      }
      // the front point is at the bottom of the room and between its two corners
      expect(r.near.dy, greaterThan(r.left.dy), reason: r.id);
      expect(r.near.dy, greaterThan(r.right.dy), reason: r.id);
      expect(r.left.dx, lessThan(r.near.dx), reason: r.id);
      expect(r.right.dx, greaterThan(r.near.dx), reason: r.id);
    }
  });

  test('a room is found by its id, and nothing else is', () {
    for (final r in heritageRooms) {
      expect(heritageRoom(r.id), same(r), reason: r.id);
    }
    expect(heritageRoom('nowhere'), isNull);
    expect(heritageRoom(''), isNull);
  });

  test('every picture is put down on the room’s own floor', () {
    for (final r in heritageRooms) {
      final box = heritageRect(r);
      // the picture's front floor point lands where the drawn room's is
      final near = roomAt(10, 10);
      expect(box.left + r.near.dx * box.width, closeTo(near.dx, 0.001), reason: r.id);
      expect(box.top + r.near.dy * box.height, closeTo(near.dy, 0.001), reason: r.id);
      // and it is drawn at the picture's own proportions
      expect(box.width / box.height, closeTo(r.width / r.height, 0.001), reason: r.id);
      // it stays inside the room's box, so nothing of it is cut off
      expect(box.left, greaterThanOrEqualTo(-0.001), reason: r.id);
      expect(box.top, greaterThanOrEqualTo(-0.001), reason: r.id);
      expect(box.right, lessThanOrEqualTo(roomSize.width + 0.001), reason: r.id);
      expect(box.bottom, lessThanOrEqualTo(roomSize.height + 0.001), reason: r.id);
    }
  });

  test('the names of the atlases’ pages open in both tongues', () {
    final ar = l10n('ar'), en = l10n('en');
    for (final key in ['heritageRoomOpen', 'heritageRoomPicked', 'heritageRoomTitle', 'heritageRoomNote']) {
      expect(ar.get(key), isNot(key), reason: 'ar $key');
      expect(en.get(key), isNot(key), reason: 'en $key');
    }
  });
}
