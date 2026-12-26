import 'customs.dart';
import 'seasonal_resolver.dart';

/// How far along the year's feasts are, for what grows and changes with them:
/// the sheep, Ramadan's lanterns, the moon.
class Feast {
  final SeasonalEvent event;

  /// The Hijri day of the month; 0 when unknown.
  final int day;

  /// The sheep's size, from 0 (just arrived) to 1 (the day of Eid); null when
  /// there is none.
  final double? sheep;

  /// Days until Eid al-Adha while the sheep is here.
  final int left;
  final Customs? customs;
  const Feast({this.event = SeasonalEvent.none, this.day = 0, this.sheep, this.left = 0, this.customs});

  /// The sheep comes ten days before Dhul-Hijjah, grows every day, and is at
  /// its biggest on the day of Eid. After it there's food for the neighbours.
  static const _comes = 21, _days = 19;

  factory Feast.on({required int month, required int day, SeasonalEvent event = SeasonalEvent.none, int monthDays = 30, Customs? customs}) {
    final int? grown = switch (month) {
      11 when day >= _comes => day - _comes,
      12 when day <= 10 => day + 9,
      _ => null,
    };
    return Feast(
      event: event,
      day: day,
      sheep: grown == null ? null : grown / _days,
      left: grown == null ? 0 : (month == 12 ? 10 - day : monthDays - day + 10),
      customs: customs,
    );
  }

  /// A day in the middle of a season that was picked by hand.
  factory Feast.sample(SeasonalEvent event, {Customs? customs}) {
    final (month, day) = switch (event) {
      SeasonalEvent.none => (0, 0),
      SeasonalEvent.ramadan => (9, 12),
      SeasonalEvent.lastTenNights => (9, 27),
      SeasonalEvent.eidFitr => (10, 1),
      SeasonalEvent.dhulHijjah => (12, 5),
      SeasonalEvent.eidAdha => (12, 10),
      SeasonalEvent.muharram => (1, 1),
      SeasonalEvent.israMiraj => (7, 27),
    };
    return Feast.on(month: month, day: day, event: event, customs: customs);
  }

  bool get ramadan => event == SeasonalEvent.ramadan || event == SeasonalEvent.lastTenNights;

  /// Days of Ramadan already behind us, by the calendar and not by what anyone
  /// fasted.
  int get lamps => ramadan ? (day - 1).clamp(0, 30) : 0;

  /// Dressed up for the feast, on its eve and its day.
  bool get dressed => sheep != null && left <= 1;

  /// The days after the feast, when plates go round to the neighbours.
  bool get sharing => event == SeasonalEvent.eidAdha && sheep == null;

  @override
  bool operator ==(Object other) => other is Feast && other.event == event && other.day == day && other.sheep == sheep && other.left == left && other.customs == customs;

  @override
  int get hashCode => Object.hash(event, day, sheep, left, customs);
}
