import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final source = File('supabase/functions/mcp/index.ts').readAsStringSync();

  test('the MCP coach call uses the edge function contract', () {
    expect(source, contains('action: "chat"'));
    expect(source, contains('messages: [{ role: "user", content: msg }]'));
    expect(source, contains('data?.data?.reply'));
    expect(source, contains('typeof replyText !== "string"'));
  });

  test('a private reflection can never be acknowledged as a cloud write', () {
    final start = source.indexOf('case "log_reflection"');
    final end = source.indexOf('case "ask_coach"', start);
    expect(start, greaterThan(-1));
    expect(end, greaterThan(start));
    final block = source.substring(start, end);
    expect(block, contains('isError: true'));
    expect(block, isNot(contains('saved: true')));
    expect(block, isNot(contains('.from("coach_notes")')));
  });
}
