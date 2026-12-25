import 'package:flutter/material.dart' show Locale;

import '../data/cities.dart';
import '../l10n/app_localizations.dart';
import 'prayer_schedule.dart';

/// Write-only calendar bridge: the app hands the user's calendar a standard
/// .ics file with prayer times. It never asks to read their calendar, so
/// there is no calendar permission to grant or revoke — importing (or not)
/// is entirely their tap in their own calendar app.
String prayerCalendarIcs({
  required City city,
  required String lang,
  required DateTime from,
  int days = 7,
  DateTime? stamp,
}) {
  final l10n = AppLocalizations(Locale(lang));
  final out = StringBuffer()
    ..writeln('BEGIN:VCALENDAR')
    ..writeln('VERSION:2.0')
    ..writeln('PRODID:-//Korrasti//Prayer times//EN')
    ..writeln('CALSCALE:GREGORIAN');
  final dtstamp = _utc(stamp ?? DateTime.now());
  for (var i = 0; i < days.clamp(1, 31); i++) {
    final day = DateTime(from.year, from.month, from.day + i);
    final schedule = PrayerSchedule.of(city, day);
    for (final key in const ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha']) {
      final start = schedule.timeOf(key)!;
      final end = schedule.windowOf(key)!.$2;
      out
        ..writeln('BEGIN:VEVENT')
        ..writeln('UID:korrasti-$key-${_day(day)}@muslimtracker')
        ..writeln('DTSTAMP:$dtstamp')
        ..writeln('DTSTART:${_utc(start)}')
        ..writeln('DTEND:${_utc(end.isAfter(start) ? end : start.add(const Duration(minutes: 30)))}')
        ..writeln('SUMMARY:${_escape(l10n.get(key))}')
        ..writeln('DESCRIPTION:${_escape(city.name(lang))}')
        ..writeln('BEGIN:VALARM')
        ..writeln('TRIGGER:-PT10M')
        ..writeln('ACTION:DISPLAY')
        ..writeln('DESCRIPTION:${_escape(l10n.get(key))}')
        ..writeln('END:VALARM')
        ..writeln('END:VEVENT');
    }
  }
  out.writeln('END:VCALENDAR');
  // RFC 5545 wants CRLF line endings.
  return out.toString().replaceAll('\n', '\r\n');
}

String _day(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

String _utc(DateTime d) {
  final u = d.toUtc();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${_day(u)}T${two(u.hour)}${two(u.minute)}${two(u.second)}Z';
}

String _escape(String s) => s
    .replaceAll('\\', '\\\\')
    .replaceAll(';', '\\;')
    .replaceAll(',', '\\,')
    .replaceAll('\n', '\\n');
