/// Days on which a woman asked not to be reminded of prayer: [from] the day she
/// asked, up to the day before [until]. The app never says or stores why.
class PrayerRest {
  final DateTime from;
  final DateTime until;
  const PrayerRest(this.from, this.until);

  bool covers(DateTime at) => !at.isBefore(from) && at.isBefore(until);

  @override
  bool operator ==(Object other) => other is PrayerRest && other.from == from && other.until == until;

  @override
  int get hashCode => Object.hash(from, until);
}
