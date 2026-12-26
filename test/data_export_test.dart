import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/logic/data_export.dart';

void main() {
  final at = DateTime(2026, 12, 25, 18, 0);

  test('export is structured, versioned and entries are date-sorted', () {
    final out = DataExport.build(
      dailyEntries: [
        {'id': '2026-12-25', 'waterIntake': 3},
        {'id': '2026-12-24', 'waterIntake': 5},
      ],
      settings: {'locale': 'ar'},
      userDocs: {'heart': {'mood': 'calm'}},
      exportedAt: at,
    );
    expect(out['schemaVersion'], DataExport.schemaVersion);
    expect(out['exportedAt'], at.toIso8601String());
    final entries = out['dailyEntries'] as List;
    expect((entries.first as Map)['id'], '2026-12-24');
    // Round-trips as real JSON.
    expect(jsonDecode(DataExport.encode(out)), isA<Map>());
  });

  test('credential-shaped keys are dropped at any depth', () {
    final out = DataExport.build(
      dailyEntries: const [],
      settings: {
        'locale': 'ar',
        'authToken': 'should-not-leak',
        'nested': {'password': 'nope', 'refresh_token': 'nope', 'cityId': 'jeddah'},
      },
      userDocs: {'apiKey': 'nope'},
      exportedAt: at,
    );
    final text = DataExport.encode(out);
    expect(text, isNot(contains('should-not-leak')));
    expect(text, isNot(contains('nope')));
    expect(text, contains('jeddah'));
    expect(text, contains('ar'));
  });

  test('non-JSON values are converted, not crashed on', () {
    final out = DataExport.build(
      dailyEntries: const [],
      settings: {
        'when': DateTime(2026, 1, 2),
        'tags': {'a', 'b'},
        7: 'numeric key',
      },
      userDocs: const {},
      exportedAt: at,
    );
    final settings = out['settings'] as Map;
    expect(settings['when'], DateTime(2026, 1, 2).toIso8601String());
    expect(settings['tags'], containsAll(['a', 'b']));
    expect(settings['7'], 'numeric key');
    expect(() => DataExport.encode(out), returnsNormally);
  });

  test('gamification is included only when present', () {
    final without = DataExport.build(
      dailyEntries: const [],
      settings: const {},
      userDocs: const {},
      exportedAt: at,
    );
    expect(without.containsKey('gamification'), isFalse);
    final withStats = DataExport.build(
      dailyEntries: const [],
      settings: const {},
      userDocs: const {},
      gamification: {'total_xp': 42},
      exportedAt: at,
    );
    expect((withStats['gamification'] as Map)['total_xp'], 42);
  });
}
