import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/docs/month.dart';
import '../data/docs/plans.dart';

export '../data/docs/month.dart' show MonthNotes, MonthSaid, monthNotesProvider;

/// `yyyy-MM`, as the start of a day's own key.
String monthKey(DateTime d) => '${d.year}-${d.month.toString().padLeft(2, '0')}';

bool isLastDay(DateTime d) => DateTime(d.year, d.month, d.day + 1).month != d.month;

/// How a month's page begins.
enum MonthHead {
  /// Two empty pots and the packets to choose from.
  begins,

  /// It was asked to begin with none: one word to change that.
  quiet,

  /// The pots in hand.
  grows,

  /// Over, or on its last day, with something in hand still to speak of.
  ends,

  /// What came of a month that's gone.
  gone,

  /// Nothing to say: a month to come, or one with nothing in it.
  none,
}

/// The plans of [month], and what its page says at its head on [today].
class MonthPlans {
  final String month;
  final MonthHead head;
  final List<Plan> held, finished;

  /// Of [held]: put away when the month ended.
  final List<Plan> set;

  /// The month before can still be closed.
  final bool closesLast;

  /// Something came along from the month before.
  final bool carried;
  const MonthPlans._(this.month, this.head, this.held, this.finished, this.set, {this.closesLast = false, this.carried = false});

  /// How many days of the next month its page can still be closed in.
  static const grace = 7;

  factory MonthPlans.of(List<Plan> plans, MonthNotes notes, DateTime monthDay, DateTime today) {
    final month = monthKey(monthDay), now = monthKey(today), before = monthKey(DateTime(today.year, today.month, 0));
    final finished = [for (final p in plans) if (p.finishedOn.startsWith(month)) p];
    if (month.compareTo(now) > 0) return MonthPlans._(month, MonthHead.none, const [], const [], const []);

    List<Plan> heldIn(String m) => [for (final p in plans) if (p.inHand && p.heldFrom.substring(0, 7).compareTo(m) <= 0) p];
    List<Plan> setIn(String m) => [for (final p in plans) if (!p.inHand && notes.of(m).containsKey(p.id) && !p.finishedOn.startsWith(m)) p];
    bool open(String m) => heldIn(m).any((p) => !notes.of(m).containsKey(p.id));

    if (month == now) {
      final held = heldIn(month);
      final closes = today.day <= grace && open(before), carried = today.day <= 3 && held.any((p) => p.heldFrom.compareTo(month) < 0);
      if (isLastDay(today) && (held.isNotEmpty || setIn(month).isNotEmpty)) return MonthPlans._(month, MonthHead.ends, held, finished, setIn(month));
      if (held.isEmpty) return MonthPlans._(month, notes.skipped == month ? MonthHead.quiet : MonthHead.begins, held, finished, const []);
      return MonthPlans._(month, MonthHead.grows, held, finished, const [], closesLast: closes, carried: carried);
    }
    if (month == before && today.day <= grace && (heldIn(month).isNotEmpty || setIn(month).isNotEmpty)) return MonthPlans._(month, MonthHead.ends, heldIn(month), finished, setIn(month));
    final grew = [for (final p in plans) if (!finished.contains(p) && p.doneIn(month) > 0) p];
    return MonthPlans._(month, grew.isEmpty && finished.isEmpty ? MonthHead.none : MonthHead.gone, grew, finished, const []);
  }
}

/// The plan whose papers are open in «خططي», 'drawer' for the drawer, or null.
final planOpenProvider = StateProvider<String?>((ref) => null);
