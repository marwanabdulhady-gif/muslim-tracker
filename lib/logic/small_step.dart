import 'dart:convert';

import '../data/docs/synced_doc.dart' show dayKey;
import '../models/daily_entry.dart';

/// What a small step can be. Each is read from what the day already records,
/// so there's nothing extra to tick.
enum StepKind {
  fajr('prayer', null),
  quran('quran', 'quran'),
  azkar('quran', 'quran'),
  move('fitness', 'fitness'),
  family('parents', 'parents');

  final String section; // where it's recorded

  /// The area the user must be following for it to be offered; null = always.
  final String? habit;
  const StepKind(this.section, this.habit);

  /// Brings something to the house besides its tree. What is worship grows its
  /// tree and no more: the radio isn't wages for a prayer.
  bool get brings => this == move || this == family;

  /// Waits, without a word, while she rests from prayer.
  bool get waitsInRest => this == fajr || this == quran;

  bool doneOn(DailyEntry d) => switch (this) {
        fajr => d.prayerStatus['fajr']?.fard == true,
        quran => d.quranRead || d.quranPages > 0,
        azkar => d.azkar['morning'] == true || d.azkar['evening'] == true,
        move => d.fitnessDuration > 0,
        family => d.silatRahim,
      };
}

/// The trees that stand for finished steps, in the order they're planted. All
/// five are named in the Quran.
enum GardenTree { olive, pomegranate, fig, grape, palm }

/// One step at a time: a few days of one small thing. The days needn't follow
/// each other, there's no last date, and a day without it takes nothing back.
class SmallStep {
  final StepKind kind;
  final int goal; // days
  final String from; // `yyyy-MM-dd`
  const SmallStep(this.kind, this.goal, this.from);

  /// It starts tiny and grows slowly, each size the last two put together.
  static const sizes = [3, 5, 8, 13, 21];

  /// The next size up; the biggest stays as it is.
  static int after(int goal) => sizes.firstWhere((s) => s > goal, orElse: () => sizes.last);

  int doneIn(Iterable<DailyEntry> days) => {
        for (final d in days)
          if (_day(d).compareTo(from) >= 0 && kind.doneOn(d)) _day(d),
      }.length.clamp(0, goal);

  static String _day(DailyEntry d) => d.id.split('_').first;
}

/// The step under way, and the trees of those that are finished.
class SmallSteps {
  static const key = 'smallSteps';

  final SmallStep? now;
  final List<(StepKind, int)> planted; // and how many days each one took
  const SmallSteps({this.now, this.planted = const []});

  GardenTree treeAt(int i) => GardenTree.values[i % GardenTree.values.length];

  /// The size to offer for [kind]: the next one up from the last it reached.
  int sizeFor(StepKind kind) {
    final done = [for (final (k, goal) in planted) if (k == kind) goal];
    return done.isEmpty ? SmallStep.sizes.first : SmallStep.after(done.reduce((a, b) => a > b ? a : b));
  }

  SmallSteps begin(StepKind kind, DateTime today, {int? goal}) => SmallSteps(now: SmallStep(kind, goal ?? sizeFor(kind), dayKey(today)), planted: planted);
  SmallSteps leave() => SmallSteps(planted: planted);
  SmallSteps plant() => now == null ? this : SmallSteps(planted: [...planted, (now!.kind, now!.goal)]);

  String encode() => jsonEncode({
        if (now case final n?) 'now': {'kind': n.kind.name, 'goal': n.goal, 'from': n.from},
        'planted': [for (final (k, goal) in planted) {'kind': k.name, 'goal': goal}],
      });

  static SmallSteps decode(Object? saved) {
    try {
      final j = jsonDecode(saved as String) as Map;
      StepKind? kind(Object? name) => StepKind.values.where((k) => k.name == name).firstOrNull;
      final now = j['now'] as Map?, k = kind(now?['kind']);
      return SmallSteps(
        now: k == null ? null : SmallStep(k, now!['goal'] as int, now['from'] as String),
        planted: [
          for (final t in j['planted'] as List)
            if (kind((t as Map)['kind']) case final k?) (k, t['goal'] as int),
        ],
      );
    } catch (_) {
      return const SmallSteps();
    }
  }
}
