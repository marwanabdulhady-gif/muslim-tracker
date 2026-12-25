import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Supabase RLS audit (supabase_agent_skills): every table in the exposed
/// schema gets RLS, policies are role-scoped, SECURITY DEFINER always pins
/// search_path, and nothing is granted to anon by accident. Static checks
/// over the migrations — they do not replace testing RLS with a real user
/// before production (docs/supabase-deploy-checklist.md).
void main() {
  final dir = Directory('supabase/migrations');
  final files = dir.listSync().whereType<File>().toList()
    ..sort((a, b) => a.path.compareTo(b.path));
  final all = files.map((f) => f.readAsStringSync()).join('\n').toLowerCase();

  test('every created table has RLS enabled', () {
    final tables = RegExp(r'create table (?:if not exists )?public\.(\w+)')
        .allMatches(all)
        .map((m) => m.group(1)!)
        .toSet();
    expect(tables.length, greaterThanOrEqualTo(11));
    for (final t in tables) {
      expect(
        all,
        contains('alter table public.$t enable row level security'),
        reason: 'public.$t has no RLS — exposed schema tables must',
      );
    }
  });

  test('no policy is open to anon or public', () {
    expect(RegExp(r'create policy[^;]*\bto (anon|public)\b').hasMatch(all),
        isFalse);
    expect(RegExp(r'grant [^;]*\bto anon\b').hasMatch(all), isFalse);
  });

  test('every SECURITY DEFINER function pins search_path', () {
    final definers = 'security definer'.allMatches(all).length;
    final pinned = "set search_path = ''".allMatches(all).length;
    expect(definers, greaterThan(0));
    expect(pinned, greaterThanOrEqualTo(definers),
        reason: 'a DEFINER function without search_path is hijackable');
  });

  test('authorization never reads user_metadata', () {
    expect(all.contains('user_metadata'), isFalse,
        reason: 'user_metadata is user-editable; never authorize from it');
  });
}
