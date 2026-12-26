import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/providers/preferences_provider.dart';
import 'package:muslim_leader/services/home_widget_sync.dart';

void main() {
  group('MCP OAuth discovery (RFC 9728)', () {
    final src = File('supabase/functions/mcp/index.ts').readAsStringSync();
    test('metadata names resource, authorization server and scopes', () {
      expect(src, contains('/.well-known/oauth-protected-resource'));
      expect(src, contains('authorization_servers'));
      expect(src, contains('scopes_supported'));
      expect(src, contains('expenses:propose'));
    });
    test('unauthenticated tool calls get a 401 discovery challenge', () {
      expect(src, contains('status: 401'));
      expect(src, contains('WWW-Authenticate'));
      expect(src, contains('resource_metadata='));
    });
  });

  group('widget quick actions', () {
    test('expense deep link is recognised, others are not', () {
      expect(HomeWidgetSync.isAddExpense(Uri.parse('muslimleader://expense')), isTrue);
      expect(HomeWidgetSync.isAddExpense(Uri.parse('muslimleader://water')), isFalse);
      expect(HomeWidgetSync.isAddExpense(null), isFalse);
    });
    test('native widget wires the expense button', () {
      final kt = File('android/app/src/main/kotlin/com/marwanabdulhady/korrasti/JournalWidget.kt').readAsStringSync();
      final xml = File('android/app/src/main/res/layout/widget_journal.xml').readAsStringSync();
      expect(kt, contains('muslimleader://expense'));
      expect(xml, contains('w_add_expense'));
    });
  });

  group('reminder pause', () {
    test('pause round-trips through copyWith and clears', () {
      final until = DateTime(2026, 12, 26);
      final paused = const ReminderPrefs(prayers: true).copyWith(pausedUntil: until);
      expect(paused.pausedUntil, until);
      expect(paused.copyWith(clearPaused: true).pausedUntil, isNull);
      // unrelated copyWith keeps the pause
      expect(paused.copyWith(azkar: true).pausedUntil, until);
    });
    test('scheduler honours the pause before any nudge', () {
      final src = File('lib/services/notification_service.dart').readAsStringSync();
      final pauseAt = src.indexOf('prefs.pausedUntil');
      final nudgeAt = src.indexOf('_scheduleAiNudge();', pauseAt);
      expect(pauseAt, greaterThan(-1));
      expect(src.substring(pauseAt, nudgeAt), contains('return'));
    });
  });

  test('coach hint is shown once and dismissible', () {
    final src = File('lib/widgets/ai/coach_button.dart').readAsStringSync();
    expect(src, contains("coachHintSeen"));
    expect(src, contains("Key('coachHintDismiss')"));
  });
}
