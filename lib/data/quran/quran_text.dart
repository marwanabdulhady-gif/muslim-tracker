import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// The Quran's text, from Tanzil (tanzil.net), copied verbatim, with where
/// each of the 604 pages of the Madani mushaf starts and ends.
class QuranText {
  final List<String> names; // the surahs' names, from 1
  final List<List<String>> ayahs; // [surah - 1][ayah - 1]
  final List<List<({int surah, int from, int to})>> pages; // [page - 1]
  const QuranText(this.names, this.ayahs, this.pages);

  static QuranText? _loaded;
  static Future<QuranText> load() async {
    if (_loaded case final q?) return q;
    final j = jsonDecode(await rootBundle.loadString('assets/quran/quran.json')) as Map<String, dynamic>;
    return _loaded = QuranText(
      [for (final n in j['names'] as List) n as String],
      [for (final s in j['ayahs'] as List) [for (final a in s as List) a as String]],
      [for (final p in j['pages'] as List) [for (final r in p as List) (surah: (r as List)[0] as int, from: r[1] as int, to: r[2] as int)]],
    );
  }

  String ayah(int surah, int ayah) => ayahs[surah - 1][ayah - 1];
  String name(int surah) => names[surah - 1];
  int count(int surah) => ayahs[surah - 1].length;

  /// The page (from 1) that holds [ayah] of [surah].
  int pageOf(int surah, [int ayah = 1]) {
    for (var i = 0; i < pages.length; i++) {
      for (final r in pages[i]) {
        if (r.surah == surah && ayah >= r.from && ayah <= r.to) return i + 1;
      }
    }
    return 1;
  }

  /// The page (from 1) where the juz (from 1) begins, by the usual starts.
  static const juzStarts = [
    (1, 1), (2, 142), (2, 253), (3, 93), (4, 24), (4, 148), (5, 82), (6, 111), (7, 88), (8, 41), //
    (9, 93), (11, 6), (12, 53), (15, 1), (17, 1), (18, 75), (21, 1), (23, 1), (25, 21), (27, 56),
    (29, 46), (33, 31), (36, 28), (39, 32), (41, 47), (46, 1), (51, 31), (58, 1), (67, 1), (78, 1),
  ];

  /// Which juz (from 1) [page] is in.
  int juzOf(int page) {
    var juz = 1;
    for (var i = 0; i < juzStarts.length; i++) {
      if (pageOf(juzStarts[i].$1, juzStarts[i].$2) <= page) juz = i + 1;
    }
    return juz;
  }
}

final quranTextProvider = FutureProvider<QuranText>((ref) => QuranText.load());

/// Eastern Arabic digits, as printed in the mushaf.
String arabicDigits(int n) => n.toString().split('').map((d) => String.fromCharCode(0x0660 + int.parse(d))).join();

/// Some of the Quran's words kept in the app were written for another font,
/// which draws its open tanween with other letters' codes. The app's font
/// would show an empty box, or another mark, in their place: this gives each
/// its own code. The word itself is the same.
String openTanween(String text) => text.replaceAll('\u0657', '\u08F0').replaceAll('\u065E', '\u08F1').replaceAll('\u0656', '\u08F2');
