import 'package:hive_flutter/hive_flutter.dart';

import 'habit_reminders.dart';

/// When the app is allowed to speak, and which of the things it wanted to say
/// actually gets said.
///
/// The brief asks for a proactive companion "with quiet hours, prioritisation
/// and easy opt-out". Auditing what was there gave a split verdict:
///
/// **Opt-out was already excellent.** Every kind of reminder is its own flag in
/// `ReminderPrefs`, every one of them **defaults to off**, `reschedule` returns
/// immediately when nothing was asked for, and Android gets a separate channel
/// per kind so each can be silenced from the system settings without touching
/// the app. That is genuinely well built and none of it is changed here.
///
/// **Quiet hours did not exist.** Water nudges honour their own `waterFrom` and
/// `waterTo`, exercise and the family call have their own times — but there was
/// no single answer to "do not wake me", and nothing at all stopped four
/// reminders landing within a few minutes of each other on a busy evening.
///
/// **Prioritisation did not exist either.** Nothing said that a prayer reminder
/// outranks a reminder to drink water, so on a bad evening the app could produce
/// a small pile of notifications about good things, which is a fast way to get
/// all of them switched off forever.
///
/// This file is the governor. It is pure logic over a list of planned nudges,
/// so it can be tested exhaustively without a phone, and it changes nothing
/// until somebody turns quiet hours on.
///
/// ## The two rules it holds
///
/// 1. **Inside quiet hours, nothing is delivered.** Not even the thing that
///    would have been most useful. Silence that has an exception is not silence,
///    and a person who set a quiet window has already decided.
/// 2. **When several things want the same moment, the most important one wins
///    and the others are dropped, not queued.** Queuing would mean a burst at
///    the moment the quiet ends, which is worse than either.

/// How much a kind of nudge matters.
///
/// Prayer first, because that is what the app is for. Water last, because it is
/// the one thing here that will still be true in an hour.
enum NudgePriority {
  /// The prayer itself. Nothing outranks it.
  prayer,

  /// Morning and evening dhikr, tied to a prayer's time.
  azkar,

  /// The weekly call to family.
  silat,

  /// Moving the body.
  exercise,

  /// A glass of water.
  water,
}

/// The priority of a habit nudge. Prayer and azkar are scheduled separately and
/// always win; this covers the three that come through [planHabitNudges].
NudgePriority priorityOf(Nudge k) => switch (k) {
      Nudge.silat => NudgePriority.silat,
      Nudge.exercise => NudgePriority.exercise,
      Nudge.water => NudgePriority.water,
    };

/// A daily window in which the app must stay silent.
///
/// Stored as minutes past midnight so it survives a restart and needs no
/// timezone. A window that starts after it ends — 22:00 to 06:00 — wraps over
/// midnight, which is the normal case and is handled here rather than left to
/// every caller to remember.
class QuietHours {
  /// Minutes past midnight, 0–1439.
  final int fromMinutes;
  final int toMinutes;
  final bool enabled;

  const QuietHours({required this.fromMinutes, required this.toMinutes, this.enabled = false});

  /// Off by default, and when it is switched on it starts at a sensible night:
  /// ten at night until six in the morning.
  static const off = QuietHours(fromMinutes: 22 * 60, toMinutes: 6 * 60);

  int get fromHour => fromMinutes ~/ 60;
  int get toHour => toMinutes ~/ 60;

  /// Whether [when] falls inside the window.
  bool covers(DateTime when) {
    if (!enabled) return false;
    final m = when.hour * 60 + when.minute;
    if (fromMinutes == toMinutes) return false; // a zero-length window is not a window
    if (fromMinutes < toMinutes) return m >= fromMinutes && m < toMinutes;
    // Wraps over midnight: covered if it is after the start OR before the end.
    return m >= fromMinutes || m < toMinutes;
  }

  Map<String, Object> toMap() => {'f': fromMinutes, 't': toMinutes, 'e': enabled};

  static QuietHours fromMap(Object? raw) {
    if (raw is! Map) return off;
    final f = raw['f'], t = raw['t'], e = raw['e'];
    if (f is! int || t is! int || e is! bool) return off;
    if (f < 0 || f > 1439 || t < 0 || t > 1439) return off;
    return QuietHours(fromMinutes: f, toMinutes: t, enabled: e);
  }

  QuietHours copyWith({int? fromMinutes, int? toMinutes, bool? enabled}) => QuietHours(
        fromMinutes: fromMinutes ?? this.fromMinutes,
        toMinutes: toMinutes ?? this.toMinutes,
        enabled: enabled ?? this.enabled,
      );

  @override
  bool operator ==(Object other) =>
      other is QuietHours && other.fromMinutes == fromMinutes && other.toMinutes == toMinutes && other.enabled == enabled;

  @override
  int get hashCode => Object.hash(fromMinutes, toMinutes, enabled);
}

/// What the governor decided, and what it refused, so a caller can explain it
/// rather than silently dropping things on the floor.
class GovernedNudges {
  final List<PlannedNudge> kept;
  final List<PlannedNudge> silencedByQuietHours;
  final List<PlannedNudge> droppedForCrowding;

  const GovernedNudges({
    required this.kept,
    required this.silencedByQuietHours,
    required this.droppedForCrowding,
  });

  bool get isEmpty => kept.isEmpty;
}

/// Apply quiet hours and prioritisation to a list of planned nudges.
///
/// [minGap] is how close two notifications may be before the less important one
/// is dropped. Twenty minutes by default: close enough that prayer and its own
/// azkar are both heard, far enough that nothing arrives in a cluster.
///
/// [reserved] are moments already claimed by something more important — the
/// prayer and azkar reminders, which are scheduled on a different path. Passing
/// them in is what lets a water nudge step aside for a prayer reminder it would
/// otherwise collide with.
GovernedNudges governNudges(
  List<PlannedNudge> planned, {
  QuietHours quiet = QuietHours.off,
  Duration minGap = const Duration(minutes: 20),
  List<DateTime> reserved = const [],
}) {
  final silenced = <PlannedNudge>[];
  final awake = <PlannedNudge>[];
  for (final n in planned) {
    if (quiet.covers(n.when)) {
      silenced.add(n);
    } else {
      awake.add(n);
    }
  }

  // Most important first; ties broken by the earlier time, so the order is
  // deterministic and a test can rely on it.
  awake.sort((a, b) {
    final byPriority = priorityOf(a.kind).index.compareTo(priorityOf(b.kind).index);
    if (byPriority != 0) return byPriority;
    return a.when.compareTo(b.when);
  });

  final claimed = <DateTime>[...reserved];
  final kept = <PlannedNudge>[];
  final crowded = <PlannedNudge>[];

  for (final n in awake) {
    final collides = claimed.any((t) => t.difference(n.when).abs() < minGap);
    if (collides) {
      crowded.add(n);
    } else {
      kept.add(n);
      claimed.add(n.when);
    }
  }

  kept.sort((a, b) => a.when.compareTo(b.when));
  return GovernedNudges(kept: kept, silencedByQuietHours: silenced, droppedForCrowding: crowded);
}

/// How many notifications this app will ever produce in one day, once the
/// governor has run. Stated as a number so it can be asserted, and so the answer
/// to "how often will this thing interrupt me?" is not a shrug.
int mostInOneDay(List<PlannedNudge> kept) {
  final perDay = <String, int>{};
  for (final n in kept) {
    final k = '${n.when.year}-${n.when.month}-${n.when.day}';
    perDay[k] = (perDay[k] ?? 0) + 1;
  }
  var most = 0;
  for (final v in perDay.values) {
    if (v > most) most = v;
  }
  return most;
}


const _kQuietHours = 'quietHours';

/// Read the quiet-hours choice. Off unless somebody has turned it on, so
/// nothing about the app's behaviour changes for a person who never asks.
QuietHours readQuietHours() {
  try {
    return QuietHours.fromMap(Hive.box('settings').get(_kQuietHours));
  } catch (_) {
    // A shut or missing box is not a reason to refuse to schedule anything.
    return QuietHours.off;
  }
}

void writeQuietHours(QuietHours q) {
  try {
    Hive.box('settings').put(_kQuietHours, q.toMap());
  } catch (_) {}
}
