import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Respectful display label options for the daily gamification counter.
/// The underlying Hive/sync field stays `totalXP` / `DayScore.hasanat` so no
/// migration or backup format change is needed.
///
/// **The risk is not the word, it is the claim.** Naming a *reward from Allah*
/// and then putting a number next to it is a claim this app cannot make — it
/// does not know, count or grant anything. What it can honestly count is the
/// deed. So the terms fall into three groups, and the picker shows all of them
/// because removing a word somebody wants would be its own kind of disrespect:
///
/// - **Names the act or the growth** — `amal`, `sunbulah`, `fasilah`, `ghars`,
///   `zad`, `athar`, `points`. These the app can say while being completely
///   truthful.
/// - **Names a reward** — `hasanat`, `ajr`, `thawab`. Correct Qur'anic words,
///   offered but never the default, and the note under the picker says plainly
///   that reward is with Allah alone and this is not a count of it.
/// - **Names a blessing** — `nimah`, `barakah`. Fine as a frame; carried as a
///   unit only because a reader might prefer it.
///
/// `sunbulah` (البقرة ٢٦١) and `fasilah` (الأدب المفرد) were added here because
/// the app was *already* naming growth with them in `deed_metaphor.dart` — and
/// then labelling the counter «حسنات». One app should not disagree with itself
/// about what its own metaphor is.
enum RewardTerm {
  hasanat('goodDeeds'),
  ajr('termAjr'),
  thawab('termThawab'),
  amal('termAmal'),
  sunbulah('termSunbulah'),
  fasilah('termFasilah'),
  ghars('termGhars'),
  zad('termZad'),
  athar('termAthar'),
  nimah('termNimah'),
  barakah('termBarakah'),
  points('termPoints');

  const RewardTerm(this.l10nKey);
  final String l10nKey;

  /// Whether this term names a reward from Allah rather than something the app
  /// can honestly count. The picker marks these, so choosing one is informed.
  bool get namesARewardFromAllah =>
      this == RewardTerm.hasanat || this == RewardTerm.ajr || this == RewardTerm.thawab;

  /// What a child is shown. Children get the plant words — never a word that
  /// names divine reward, and never a fixed label they cannot change.
  String get kidL10nKey => 'stars';
}

const _kRewardTerm = 'rewardTerm';

final rewardTermProvider = StateNotifierProvider<RewardTermNotifier, RewardTerm>((ref) {
  return RewardTermNotifier();
});

class RewardTermNotifier extends StateNotifier<RewardTerm> {
  RewardTermNotifier() : super(RewardTerm.hasanat) {
    final saved = Hive.box('settings').get(_kRewardTerm, defaultValue: RewardTerm.hasanat.name) as String;
    state = RewardTerm.values.firstWhere((t) => t.name == saved, orElse: () => RewardTerm.hasanat);
  }

  void set(RewardTerm term) {
    state = term;
    Hive.box('settings').put(_kRewardTerm, term.name);
  }
}
