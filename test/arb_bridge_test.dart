import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// ARB bridge (flutter_official_practices: ARB + generated localizations).
///
/// The hand-written map is still the runtime source; the ARB files are
/// generated from it by tool/generate_arb.py. This test fails the moment
/// they drift, so the eventual gen-l10n migration starts from truth.
void main() {
  Map<String, dynamic> arb(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;

  test('ARB files carry the same keys in both languages', () {
    final en = arb('lib/l10n/app_en.arb')..remove('@@locale');
    final ar = arb('lib/l10n/app_ar.arb')..remove('@@locale');
    expect(en.length, greaterThan(1000));
    expect(en.keys.toSet(), ar.keys.toSet());
    for (final e in en.entries) {
      expect((e.value as String).trim(), isNotEmpty, reason: e.key);
      expect((ar[e.key] as String).trim(), isNotEmpty, reason: e.key);
    }
  });

  test('ARB keys match the runtime map keys (no drift)', () {
    final source = File('lib/l10n/app_localizations.dart').readAsStringSync();
    final enStart = source.indexOf("'en': {");
    final arStart = source.indexOf("'ar': {");
    Set<String> mapKeys(String body) => RegExp(
          r"^\s*'([A-Za-z0-9_]+)'\s*:",
          multiLine: true,
        ).allMatches(body).map((m) => m.group(1)!).toSet();
    final enMap = mapKeys(source.substring(enStart, arStart))..remove('en');
    final arMap = mapKeys(source.substring(arStart))..remove('ar');
    final enArb = arb('lib/l10n/app_en.arb').keys.toSet()..remove('@@locale');
    final arArb = arb('lib/l10n/app_ar.arb').keys.toSet()..remove('@@locale');
    expect(enArb, enMap,
        reason: 'run python3 tool/generate_arb.py after editing strings');
    expect(arArb, arMap,
        reason: 'run python3 tool/generate_arb.py after editing strings');
  });
}
