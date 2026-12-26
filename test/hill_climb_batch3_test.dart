import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/data/cities.dart';
import 'package:muslim_leader/logic/ai_deep_link.dart';
import 'package:muslim_leader/logic/calendar_ics.dart';
import 'package:muslim_leader/services/home_widget_sync.dart';

void main() {
  test('prayer calendar ICS: 7 days, CRLF, stable UIDs, alarms', () {
    final ics = prayerCalendarIcs(
      city: cities.firstWhere((c) => c.id == 'jeddah'),
      lang: 'ar',
      from: DateTime(2026, 12, 26),
      stamp: DateTime.utc(2026, 12, 25, 12),
    );
    expect(ics, startsWith('BEGIN:VCALENDAR\r\n'));
    expect(ics, endsWith('END:VCALENDAR\r\n'));
    expect('BEGIN:VEVENT'.allMatches(ics).length, 35);
    expect(ics, contains('UID:korrasti-fajr-20261226@muslimtracker'));
    expect(ics, contains('DTSTAMP:20261225T120000Z'));
    expect(ics, contains('TRIGGER:-PT10M'));
    expect(ics.replaceAll('\r\n', ''), isNot(contains('\n')));
  });

  test('calendar days are clamped', () {
    final ics = prayerCalendarIcs(
      city: cities.first,
      lang: 'en',
      from: DateTime(2026, 1, 1),
      days: 999,
    );
    expect('BEGIN:VEVENT'.allMatches(ics).length, 31 * 5);
  });

  test('add-health proposal parses, round-trips, rejects bad values', () {
    final d = AssistantDeepLink.parseHealth(
        Uri.parse('muslimtracker://add-health?steps=8000&sleep=420'));
    expect(d, isNotNull);
    expect(d!.steps, 8000);
    expect(d.sleepMinutes, 420);
    expect(d.exerciseMinutes, isNull);
    expect(d.requiresConfirmation, isTrue);
    final again = AssistantDeepLink.parseHealth(AssistantDeepLink.buildHealthLink(d));
    expect(again!.steps, 8000);
    expect(AssistantDeepLink.parseHealth(Uri.parse('muslimtracker://add-health')), isNull);
    expect(AssistantDeepLink.parseHealth(Uri.parse('muslimtracker://add-health?steps=-1')), isNull);
    expect(AssistantDeepLink.parseHealth(Uri.parse('muslimtracker://add-health?sleep=2000')), isNull);
    expect(AssistantDeepLink.parseHealth(Uri.parse('https://add-health?steps=5')), isNull);
  });

  test('widget task tap opens today, never completes silently', () {
    expect(HomeWidgetSync.isOpenTask(Uri.parse('muslimleader://task')), isTrue);
    expect(HomeWidgetSync.isOpenTask(Uri.parse('muslimleader://water')), isFalse);
    expect(HomeWidgetSync.isOpenTask(null), isFalse);
  });
}
