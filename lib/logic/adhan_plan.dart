import '../data/cities.dart';
import '../data/docs/synced_doc.dart' show dayKey;
import 'prayer_schedule.dart';

const adhanPrayers = ['fajr', 'dhuhr', 'asr', 'maghrib', 'isha'];

enum AdhanVolume {
  quiet(0.2),
  medium(0.5),
  loud(1);

  final double level;
  const AdhanVolume(this.level);
}

class AdhanPrefs {
  final bool on;
  final Set<String> prayers;
  final AdhanVolume volume;
  final bool evenSilent;

  /// Names of the files the user picked, kept on this phone only.
  final String? file, fajrFile;

  const AdhanPrefs({
    this.on = false,
    this.prayers = const {...adhanPrayers},
    this.volume = AdhanVolume.medium,
    this.evenSilent = false,
    this.file,
    this.fajrFile,
  });

  AdhanPrefs copyWith({bool? on, Set<String>? prayers, AdhanVolume? volume, bool? evenSilent, String? file, String? fajrFile}) => AdhanPrefs(
        on: on ?? this.on,
        prayers: prayers ?? this.prayers,
        volume: volume ?? this.volume,
        evenSilent: evenSilent ?? this.evenSilent,
        file: file ?? this.file,
        fajrFile: fajrFile ?? this.fajrFile,
      );

  /// The app has no recording of its own: Marwan wants one that can't be shipped
  /// without permission, so nothing is called until a file is picked.
  bool get ready => on && file != null;

  /// Which of the two files is played for [prayer]. Fajr has a line of its own
  /// ("prayer is better than sleep"), so it can have its own recording.
  String slotFor(String prayer) => prayer == 'fajr' && fajrFile != null ? 'fajr' : '';
}

typedef AdhanCall = ({String prayer, DateTime at});

/// The adhans of the coming [days], so they keep coming for whoever doesn't
/// open the app for a while. None on days of rest, nor for a prayer already in
/// today's page.
List<AdhanCall> adhanCalls({
  required City city,
  required DateTime now,
  required AdhanPrefs prefs,
  Set<String> loggedToday = const {},
  bool resting = false,
  int days = 30,
}) {
  if (!prefs.ready || resting) return const [];
  final today = dayKey(now);
  return [
    for (var i = 0; i < days; i++)
      if (DateTime(now.year, now.month, now.day + i) case final day)
        for (final (k, t) in prayersComingIn(PrayerSchedule.of(city, day), now, dayKey(day) == today ? loggedToday : const {}))
          if (prefs.prayers.contains(k)) (prayer: k, at: t),
  ];
}
