import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// Respectful display label options for the daily gamification counter.
/// The underlying Hive/sync field stays `totalXP` / `DayScore.hasanat` so no
/// migration or backup format change is needed.
enum RewardTerm {
  hasanat('goodDeeds'),
  ajr('termAjr'),
  thawab('termThawab'),
  amal('termAmal'),
  nimah('termNimah'),
  barakah('termBarakah'),
  points('termPoints');

  const RewardTerm(this.l10nKey);
  final String l10nKey;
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
