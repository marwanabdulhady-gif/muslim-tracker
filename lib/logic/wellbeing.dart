import 'companion.dart' show Say;
import 'coach_tone.dart';

/// Some time the phone was in use.
typedef Span = ({DateTime from, DateTime to});

/// The sleep to aim for.
const sleepGoal = Duration(hours: 7);

/// One night: when the user went to sleep and got up, and how long they slept
/// in between. It belongs to the day they got up on.
class Night {
  final DateTime from, to;
  final Duration asleep;
  final bool sure; // the user said so; otherwise it's a guess from the phone
  const Night({required this.from, required this.to, required this.asleep, this.sure = false});

  /// As the user told it.
  Night.told(this.from, this.to)
      : asleep = to.difference(from),
        sure = true;

  Night confirmed() => Night(from: from, to: to, asleep: asleep, sure: true);

  Map<String, dynamic> toJson() => {'from': from.toIso8601String(), 'to': to.toIso8601String(), 'min': asleep.inMinutes, 'sure': sure};
  static Night? fromJson(dynamic j) {
    if (j case {'from': final String a, 'to': final String b, 'min': final int m}) {
      final from = DateTime.tryParse(a), to = DateTime.tryParse(b);
      if (from != null && to != null) return Night(from: from, to: to, asleep: Duration(minutes: m), sure: j['sure'] == true);
    }
    return null;
  }

  @override
  bool operator ==(Object other) => other is Night && other.from == from && other.to == to && other.asleep == asleep && other.sure == sure;
  @override
  int get hashCode => Object.hash(from, to, asleep, sure);
}

/// Where to look for the night before [day]: from seven in the evening until
/// two in the afternoon.
Span nightWindow(DateTime day) => (from: DateTime(day.year, day.month, day.day - 1, 19), to: DateTime(day.year, day.month, day.day, 14));

/// Guesses the night before [day] from when the phone was in use: the longest
/// time it was left alone, starting between the evening and dawn. Getting up
/// for Fajr and going back to bed stays one night, without the time awake.
/// Leaving for work without the phone is not: only what begins soon after
/// [fajr] counts. Null when there's nothing like a night, or it isn't over by [now].
Night? guessNight(List<Span> used, DateTime day, DateTime now, {required DateTime fajr}) {
  final window = nightWindow(day);
  final spans = [for (final s in used) if (s.to.isAfter(window.from) && s.from.isBefore(window.to)) s]..sort((a, b) => a.from.compareTo(b.from));
  // With no use before it, there's no telling when the night began.
  if (spans.length < 2) return null;

  // Times between two uses. One the phone hasn't come back from isn't over.
  final rests = <Span>[];
  var end = spans.first.to;
  for (final s in spans.skip(1)) {
    if (s.from.difference(end) >= const Duration(minutes: 40)) rests.add((from: end, to: s.from));
    if (s.to.isAfter(end)) end = s.to;
  }

  Duration length(Span s) => s.to.difference(s.from);
  final dawn = DateTime(day.year, day.month, day.day, 7);
  var best = -1;
  for (final (i, r) in rests.indexed) {
    if (r.from.isBefore(dawn) && length(r) >= const Duration(hours: 2) && (best < 0 || length(r) > length(rests[best]))) best = i;
  }
  if (best < 0) return null;

  const awake = Duration(minutes: 40); // up for prayer, or a look at the time
  final ten = DateTime(day.year, day.month, day.day - 1, 22), backToBed = fajr.add(const Duration(minutes: 75));
  var a = best, b = best;
  while (a > 0 && rests[a].from.difference(rests[a - 1].to) <= awake && !rests[a - 1].from.isBefore(ten)) {
    a--;
  }
  while (b + 1 < rests.length && rests[b + 1].from.difference(rests[b].to) <= awake && rests[b + 1].from.isBefore(backToBed)) {
    b++;
  }
  final asleep = [for (var i = a; i <= b; i++) length(rests[i])].fold(Duration.zero, (x, y) => x + y);
  if (asleep < const Duration(hours: 3) || rests[b].to.isAfter(now)) return null;
  return Night(from: rests[a].from, to: rests[b].to, asleep: asleep);
}

/// How long the phone was in use on [day].
Duration usedOn(List<Span> used, DateTime day) {
  final start = DateTime(day.year, day.month, day.day), end = DateTime(day.year, day.month, day.day + 1);
  var sum = Duration.zero;
  for (final s in used) {
    final a = s.from.isBefore(start) ? start : s.from, b = s.to.isAfter(end) ? end : s.to;
    if (b.isAfter(a)) sum += b.difference(a);
  }
  return sum;
}

/// The user's bedtime on the evening of [day]; [minutes] after midnight. One
/// before noon is after that evening's midnight.
DateTime bedtimeOn(DateTime day, int minutes) => DateTime(day.year, day.month, day.day + (minutes < 12 * 60 ? 1 : 0), 0, minutes);

/// What there is to talk about, most important first.
enum WellTopic { shortNight, lateNight, muchPhone, move, goodNight, fine, unknown }

/// What the coach picks from today's numbers. [usual] is the user's own time
/// on the phone on other days: the coach compares them with nobody else.
WellTopic wellTopic({Night? night, required int bedAt, required Duration? phone, Duration? usual, required int moved, required DateTime now}) {
  if (night != null && now.hour < 15) {
    if (night.asleep < const Duration(hours: 6)) return WellTopic.shortNight;
    final day = DateTime(night.to.year, night.to.month, night.to.day - 1);
    if (night.from.difference(bedtimeOn(day, bedAt)) > const Duration(minutes: 60)) return WellTopic.lateNight;
  }
  if (usual != null && phone != null && phone > const Duration(hours: 2) && phone > usual * 1.25) return WellTopic.muchPhone;
  if (moved == 0 && now.hour >= 15) return WellTopic.move;
  if (night != null && night.asleep >= sleepGoal && now.hour < 15) return WellTopic.goodNight;
  // Nothing to praise when nothing is known.
  return night == null && phone == null && moved == 0 ? WellTopic.unknown : WellTopic.fine;
}

/// What the coach says about [topic]. After a short night it asks for less
/// movement.
Say wellLine(WellTopic topic, {bool tired = false}) => switch (topic) {
      WellTopic.shortNight => const Say('نومك كان قليل{n}. خفّف على نفسك النهارده، ونام بدري الليلة.', 'A short night{n}. Go easy today, and sleep early tonight.',
          'نومك كان قليل{n}. خفّفي على نفسك النهارده، ونامي بدري الليلة.'),
      WellTopic.lateNight => const Say('سهرت شوية امبارح{n}. نجرّب الليلة نقفل الموبايل أبدر؟', 'A late one last night{n}. Shall we put the phone away earlier tonight?',
          'سهرتِ شوية امبارح{n}. نجرّب الليلة نقفل الموبايل أبدر؟'),
      WellTopic.muchPhone => const Say('الموبايل واخدك النهارده أكتر من العادي{n}. سيبه شوية وارجعله.', 'The phone has had more of you than usual today{n}. Leave it for a bit.',
          'الموبايل واخدك النهارده أكتر من العادي{n}. سيبيه شوية وارجعيله.'),
      WellTopic.move when tired => const Say('نومك كان قليل، فمشية عشر دقايق كفاية النهارده{n}.', 'You slept little, so a ten-minute walk is enough today{n}.'),
      WellTopic.move => const Say('جسمك لسه ما اتحركش النهارده{n}. ربع ساعة مشي ونبقى تمام؟', "You haven't moved yet today{n}. A 15-minute walk?"),
      WellTopic.goodNight => const Say('نمت كويس{n}. ده باين على يومك من أوله.', 'You slept well{n}. A good start to the day.', 'نمتِ كويس{n}. ده باين على يومك من أوله.'),
      WellTopic.unknown => const Say('نمت كام ساعة امبارح{n}؟ اكتبها هنا وأنا أتابع معاك.', 'How long did you sleep last night{n}? Write it here and I will keep track.',
          'نمتِ كام ساعة امبارح{n}؟ اكتبيها هنا وأنا أتابع معاكِ.'),
      WellTopic.fine => const Say('ماشي كويس النهارده{n}.', "You're doing well today{n}.", 'ماشية كويس النهارده{n}.'),
    };

/// Said while the phone has been in use for long, from tender to firm. They
/// may show over anything, so no numbers in them.
const breakLines = <CoachTone, CoachNudge>{
  CoachTone.tender: (
    Say('ريّح عينيك شوية{n}', 'Rest your eyes a little{n}', 'ريّحي عينيكِ شوية{n}'),
    Say('سيب الموبايل خمس دقايق، وبُص لبعيد.', 'Put the phone down for five minutes and look into the distance.', 'سيبي الموبايل خمس دقايق، وبُصي لبعيد.')
  ),
  CoachTone.sympathetic: (
    Say('عارف إنه بيشد{n}', 'I know, it pulls you in{n}', 'عارفة إنه بيشد{n}'),
    Say('قوم اشرب مياه وافرد ضهرك، وهو مش هيطير.', "Get some water and stretch your back. It isn't going anywhere.", 'قومي اشربي مياه وافردي ضهرك، وهو مش هيطير.')
  ),
  CoachTone.playful: (
    Say('الموبايل سخن يا وحش!', 'The phone is heating up, champ!', 'الموبايل سخن يا قمر!'),
    Say('سيبه يبرد، وقوم اتمشّى لفّتين في البيت.', 'Let it cool down and take two laps around the house.', 'سيبيه يبرد، وقومي اتمشّي لفّتين في البيت.')
  ),
  CoachTone.firm: (
    Say('كفاية موبايل دلوقتي{n}', 'Enough phone for now{n}'),
    Say('اقفله وحطه بعيد ربع ساعة. وقتك أغلى منه.', 'Close it and leave it far away for 15 minutes. Your time is worth more.', 'اقفليه وحطيه بعيد ربع ساعة. وقتك أغلى منه.')
  ),
};

/// Said when the phone is still in use after bedtime.
const bedLines = <CoachTone, CoachNudge>{
  CoachTone.tender: (
    Say('وقت النوم جه{n}', "It's bedtime{n}"),
    Say('قفّل اللي في إيدك على مهلك. نوم هادي يستاهله يومك.', 'Wind down slowly. Your day deserves a calm sleep.', 'قفّلي اللي في إيدك على مهلك. نوم هادي يستاهله يومك.')
  ),
  CoachTone.sympathetic: (
    Say('لسه صاحي{n}؟', 'Still up{n}?', 'لسه صاحية{n}؟'),
    Say('جسمك محتاج النوم ده. أي حاجة هنا تستنى للصبح.', 'Your body needs this sleep. Anything here can wait until morning.')
  ),
  CoachTone.playful: (
    Say('الموبايل نفسه عايز ينام يا وحش!', 'Even the phone wants to sleep, champ!', 'الموبايل نفسه عايز ينام يا قمر!'),
    Say('حطه يشحن، وانت كمان اشحن.', 'Put it on the charger, and recharge yourself.', 'حطيه يشحن، وانتِ كمان اشحني.')
  ),
};
