import '../logic/companion.dart' show Say;
import '../widgets/illustrations/coach.dart' show CoachMood;

enum IdeaKind {
  /// Goes on the day's list.
  todo,

  /// About a relative: they join the people to reach today.
  person,

  /// Needs a day and an hour: opens a new "it's agreed".
  meet,
}

/// One small thing worth doing today.
class Idea {
  final String id;
  final IdeaKind kind;
  final CoachMood mood;
  final Say text; // {who} is the relative
  const Idea(this.id, this.mood, this.text, [this.kind = IdeaKind.todo]);
}

const ideas = [
  Idea('call', CoachMood.call, Say('كلّم {who}، ولو دقيقتين', 'Call {who}, even for two minutes', 'كلّمي {who}، ولو دقيقتين'), IdeaKind.person),
  Idea('tea', CoachMood.tea, Say('اعزم حد بتحبه على شاي', 'Invite someone you love for tea', 'اعزمي حد بتحبيه على شاي'), IdeaKind.meet),
  Idea('walk', CoachMood.walk, Say('اتمشّى ربع ساعة من غير موبايل', 'Walk for a quarter of an hour, phone away', 'اتمشّي ربع ساعة من غير موبايل')),
  Idea('drawer', CoachMood.sweep, Say('رتّب درج واحد بس', 'Tidy just one drawer', 'رتّبي درج واحد بس')),
  Idea('thanks', CoachMood.flower, Say('قول شكرًا لحد ساعدك', 'Say thank you to someone who helped you', 'قولي شكرًا لحد ساعدك')),
  Idea('visit', CoachMood.gift, Say('زور {who} ومعاك حاجة بسيطة', 'Visit {who} and bring something small', 'زوري {who} ومعاكي حاجة بسيطة'), IdeaKind.person),
  Idea('read', CoachMood.read, Say('اقرا صفحتين من كتاب مركون', 'Read two pages of a book you left', 'اقري صفحتين من كتاب مركون')),
  Idea('plant', CoachMood.pour, Say('اسقي زرعة، أو ازرع واحدة', 'Water a plant, or plant one', 'اسقي زرعة، أو ازرعي واحدة')),
  Idea('cook', CoachMood.dates, Say('جهّز أكلة بتحبها لأهل البيت', 'Make a dish your home loves', 'جهّزي أكلة بتحبيها لأهل البيت')),
  Idea('friend', CoachMood.wave, Say('اتفق مع صاحبك القديم تتقابلوا', 'Set a day to see an old friend', 'اتفقي مع صاحبتك القديمة تتقابلوا'), IdeaKind.meet),
  Idea('early', CoachMood.sleepy, Say('نام بدري نص ساعة الليلة', 'Sleep half an hour earlier tonight', 'نامي بدري نص ساعة الليلة')),
  Idea('stretch', CoachMood.strong, Say('افرد جسمك خمس دقايق', 'Stretch for five minutes', 'افردي جسمك خمس دقايق')),
  Idea('listen', CoachMood.listen, Say('اسأل {who} عن حكاية قديمة', 'Ask {who} for an old story', 'اسألي {who} عن حكاية قديمة'), IdeaKind.person),
  Idea('save', CoachMood.money, Say('شيل مبلغ صغير على جنب', 'Put a small sum aside', 'شيلي مبلغ صغير على جنب')),
  Idea('quiet', CoachMood.hush, Say('عشر دقايق هدوء، ليك لوحدك', 'Ten quiet minutes, just for you', 'عشر دقايق هدوء، ليكي لوحدك')),
  Idea('note', CoachMood.write, Say('اكتب 3 حاجات حلوة حصلت', 'Write down three good things that happened', 'اكتبي 3 حاجات حلوة حصلت')),
  Idea('laugh', CoachMood.laugh, Say('ابعت لحد حاجة تضحّكه', 'Send someone something to laugh at', 'ابعتي لحد حاجة تضحّكه')),
  Idea('family', CoachMood.hug, Say('خرّج أهل بيتك خروجة صغيرة', 'Take your family on a small outing', 'اخرجوا كلكم خروجة صغيرة'), IdeaKind.meet),
];

/// Today's cards: the same all day, in another order tomorrow. Without a
/// relative to name, those about one stay out.
List<Idea> ideasFor(DateTime day, {required bool someone}) {
  final n = DateTime.utc(day.year, day.month, day.day).millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
  final from = [for (final i in ideas) if (someone || i.kind != IdeaKind.person) i];
  // seven a day, starting where yesterday stopped
  return [for (var i = 0; i < 7; i++) from[(n * 7 + i) % from.length]];
}
