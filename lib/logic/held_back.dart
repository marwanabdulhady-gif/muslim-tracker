import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

import '../data/docs/synced_doc.dart' show authUserIdProvider;
import '../providers/app_providers.dart' show currentUserIdProvider;
import 'companion.dart' show Say;

/// What a reason leads to, one small thing at a time.
enum HeldStep { lightDay, tasks, sport, write, family, agree }

/// What can hold someone back from a thing they meant to do. The user picks
/// one; the app never guesses it from their pages.
enum HeldBack {
  tired(
    Say('تعبان', 'Tired', 'تعبانة'),
    Say('الجسم ليه حق عليك. ناخد النهارده على قدّه.', 'Your body has a right over you. Let us take today as it is.', 'الجسم ليه حق عليكي. ناخد النهارده على قدّه.'),
    Say('خلّي يومي خفيف', 'Make my day light'),
    HeldStep.lightDay,
  ),
  busy(
    Say('زحمة وضغط', 'Too much on'),
    Say('مش لازم كله النهارده. اختار حاجة واحدة، والباقي يستنى.', "Not everything has to be today. Pick one thing; the rest can wait.", 'مش لازم كله النهارده. اختاري حاجة واحدة، والباقي يستنى.'),
    Say('أختار حاجة واحدة', 'Pick one thing'),
    HeldStep.tasks,
  ),
  lazy(
    Say('مكسّل', 'No push in me', 'مكسّلة'),
    Say('ما تستناش المزاج. قوم من مكانك دقيقة، والباقي بييجي لوحده.', "Don't wait for the mood. Get up for a minute, and the rest follows.", 'ما تستنيش المزاج. قومي من مكانك دقيقة، والباقي بييجي لوحده.'),
    Say('نتحرّك سوا', 'Move together'),
    HeldStep.sport,
  ),
  phone(
    Say('الموبايل خدني', 'The phone took me'),
    Say('بياخدنا كلنا. اقلبه على وشه، وقوم اعمل الحاجة اللي وراك الأول.', 'It takes us all. Turn it face down, and do that one thing first.', 'بياخدنا كلنا. اقلبيه على وشه، وقومي اعملي الحاجة اللي وراكي الأول.'),
    Say('اتفقنا', 'Deal'),
    HeldStep.agree,
  ),
  worried(
    Say('قلقان من اللي جاي', 'Worried about what is next', 'قلقانة من اللي جاي'),
    Say('اللي جاي بإيد ربنا. اكتب اللي شاغلك في سطر، وسيبه على الورق شوية.', "What comes is in God's hands. Write what's on your mind in a line, and leave it on the paper for a while.", 'اللي جاي بإيد ربنا. اكتبي اللي شاغلك في سطر، وسيبيه على الورق شوية.'),
    Say('أكتبها', 'Write it down'),
    HeldStep.write,
  ),
  sad(
    Say('زعلان', 'Sad', 'زعلانة'),
    Say('حقك تزعل، ومش لازم تعدّيها لوحدك. كلمة واحدة لحد بتحبه بتفرق.', "It's all right to be sad, and you don't have to carry it alone. One word to someone you love helps.", 'حقك تزعلي، ومش لازم تعدّيها لوحدك. كلمة واحدة لحد بتحبيه بتفرق.'),
    Say('أكلّم حد قريب مني', 'Reach someone close'),
    HeldStep.family,
  ),
  alone(
    Say('حاسس إني لوحدي', 'Feeling alone', 'حاسة إني لوحدي'),
    Say('أنا معاك هنا، بس صوت حد بيحبك أحسن مني.', "I'm here with you, but the voice of someone who loves you is better than me.", 'أنا معاكي هنا، بس صوت حد بيحبك أحسن مني.'),
    Say('أكلّم حد قريب مني', 'Reach someone close'),
    HeldStep.family,
  ),
  afraid(
    Say('خايف تطلع وحشة', "Afraid I'll do it badly", 'خايفة تطلع وحشة'),
    Say('خليها وحشة، بس تبدأ. دقيقتين بس، ونصلّح بعدين.', 'Let it be bad, as long as it starts. Two minutes, and we fix it later.'),
    Say('أبدأ دقيقتين', 'Start with two minutes'),
    HeldStep.agree,
  );

  final Say label, line, button;
  final HeldStep step;
  const HeldBack(this.label, this.line, this.button, this.step);
}

typedef HeldEntry = ({DateTime at, HeldBack why});

/// The reason that came up at least three times in the last two weeks, if one
/// did. Something to notice, not a verdict.
HeldBack? comesBack(List<HeldEntry> log, DateTime now) {
  final since = now.subtract(const Duration(days: 14));
  for (final w in HeldBack.values) {
    if (log.where((e) => e.why == w && e.at.isAfter(since)).length >= 3) return w;
  }
  return null;
}

final heldBackProvider = StateNotifierProvider<HeldBackNotifier, List<HeldEntry>>((ref) {
  ref.watch(authUserIdProvider);
  return HeldBackNotifier(ref.read(currentUserIdProvider));
});

/// The last answers. They stay on this phone: not backed up, not shared, and
/// never read by the coach's model.
class HeldBackNotifier extends StateNotifier<List<HeldEntry>> {
  static const most = 30;
  final String _key; // one for each account that uses this phone
  HeldBackNotifier(String user)
      : _key = keyFor(user),
        super(_load(keyFor(user)));

  static String keyFor(String user) => 'heldBack_$user';

  static List<HeldEntry> _load(String key) {
    final names = HeldBack.values.asNameMap();
    return [
      for (final e in (Hive.box('settings').get(key) as List?) ?? const [])
        if (e is Map && names[e['why']] != null && DateTime.tryParse('${e['at']}') != null) (at: DateTime.parse('${e['at']}'), why: names[e['why']]!),
    ];
  }

  void add(HeldBack why, DateTime now) => _keep([(at: now, why: why), ...state].take(most).toList());

  void _keep(List<HeldEntry> log) {
    state = log;
    Hive.box('settings').put(_key, [for (final e in state) {'at': e.at.toIso8601String(), 'why': e.why.name}]);
  }

  /// Taken back: a tap on the wrong card isn't an answer.
  void drop(HeldEntry entry) => _keep([for (final e in state) if (e != entry) e]);

  void clear() {
    state = const [];
    Hive.box('settings').delete(_key);
  }
}
