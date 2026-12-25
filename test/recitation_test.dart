import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:muslim_leader/logic/recitation.dart';

void main() {
  group('recitation URLs', () {
    test('zero-pads surah to 3 digits', () {
      expect(surahPad(1), '001');
      expect(surahPad(9), '009');
      expect(surahPad(114), '114');
    });

    test('joins server + NNN.mp3 with one slash', () {
      const r = Reciter('x', 'س', 'S', 'https://server8.mp3quran.net/afs/');
      expect(surahUrl(r, 1), 'https://server8.mp3quran.net/afs/001.mp3');
      const noSlash = Reciter('x', 'س', 'S', 'https://server8.mp3quran.net/afs');
      expect(surahUrl(noSlash, 112), 'https://server8.mp3quran.net/afs/112.mp3');
    });

    test('default reciters are https and complete servers', () {
      expect(defaultReciters.length, greaterThanOrEqualTo(3));
      for (final r in defaultReciters) {
        expect(r.server.startsWith('https://'), isTrue, reason: r.id);
        expect(surahUrl(r, 1), startsWith(r.server));
      }
    });

    test('short surahs are valid ids', () {
      for (final id in shortSurahs) {
        expect(id >= 1 && id <= 114, isTrue, reason: '$id');
      }
      expect(shortSurahs.first, 1);
    });

    test('mp3quran language code maps ar vs eng', () {
      expect(mp3Lang('ar'), 'ar');
      expect(mp3Lang('en'), 'eng');
      expect(mp3Lang('fr'), 'eng');
    });
  });

  group('builtin surahs', () {
    test('has 114 entries in order', () {
      expect(builtinSurahs.length, 114);
      expect(builtinSurahs.first.id, 1);
      expect(builtinSurahs.last.id, 114);
      for (var i = 0; i < 114; i++) {
        expect(builtinSurahs[i].id, i + 1);
        expect(builtinSurahs[i].nameAr, isNotEmpty);
        expect(builtinSurahs[i].nameEn, isNotEmpty);
      }
    });

    test('surahById falls back safely', () {
      expect(surahById(112).nameAr, 'الإخلاص');
      expect(surahById(999).id, 1);
    });
  });

  group('Mp3QuranGateway', () {
    test('parses API suwar when complete', () async {
      final payload = {
        'suwar': [
          for (var i = 1; i <= 114; i++) {'id': i, 'name': 'S$i', 'name_ar': 'ع$i', 'name_en': 'S$i'},
        ],
      };
      final client = MockClient((req) async {
        expect(req.url.toString(), contains('language=eng'));
        return http.Response(jsonEncode(payload), 200, headers: {'content-type': 'application/json; charset=utf-8'});
      });
      final list = await Mp3QuranGateway(client: client).surahs('en');
      expect(list.length, 114);
      expect(list.first.nameEn, 'S1');
    });

    test('falls back to builtin on HTTP error / bad body', () async {
      final bad = MockClient((req) async => http.Response('nope', 500));
      expect((await Mp3QuranGateway(client: bad).surahs('ar')).length, 114);
      final empty = MockClient((req) async => http.Response('{"suwar":[]}', 200));
      expect((await Mp3QuranGateway(client: empty).surahs('ar')).length, 114);
      final short = MockClient((req) async => http.Response(jsonEncode({'suwar': [{'id': 1, 'name': 'x'}]}), 200));
      expect((await Mp3QuranGateway(client: short).surahs('ar')).length, 114);
    });
  });
}
