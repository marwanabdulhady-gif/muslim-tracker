import 'package:adhan/adhan.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// When Asr begins: the majority's time, or the later Hanafi one.
enum AsrSchool {
  majority,
  hanafi;

  Madhab get madhab => this == hanafi ? Madhab.hanafi : Madhab.shafi;
}

/// Whose angles set Fajr and Isha. [city] is the chosen city's own method.
enum TimesMethod {
  city(null),
  ummAlQura(CalculationMethod.umm_al_qura),
  egyptian(CalculationMethod.egyptian),
  muslimWorldLeague(CalculationMethod.muslim_world_league),
  dubai(CalculationMethod.dubai),
  kuwait(CalculationMethod.kuwait),
  qatar(CalculationMethod.qatar),
  turkey(CalculationMethod.turkey),
  karachi(CalculationMethod.karachi),
  northAmerica(CalculationMethod.north_america);

  final CalculationMethod? method;
  const TimesMethod(this.method);
}

/// The user's choices about prayer times. The defaults are the times the app
/// always had, and nothing is guessed from where someone lives.
class PrayerRules {
  static const schoolKey = 'asrMadhab', methodKey = 'calculationMethod';

  final AsrSchool school;
  final TimesMethod method;
  const PrayerRules({this.school = AsrSchool.majority, this.method = TimesMethod.city});

  /// What is saved on this phone; the defaults if nothing is, or it can't be read.
  static PrayerRules saved() {
    if (!Hive.isBoxOpen('settings')) return const PrayerRules();
    final box = Hive.box('settings');
    return PrayerRules(
      school: AsrSchool.values.asNameMap()[box.get(schoolKey)] ?? AsrSchool.majority,
      method: TimesMethod.values.asNameMap()[box.get(methodKey)] ?? TimesMethod.city,
    );
  }

  @override
  bool operator ==(Object other) => other is PrayerRules && other.school == school && other.method == method;

  @override
  int get hashCode => Object.hash(school, method);
}

final prayerRulesProvider = StateNotifierProvider<PrayerRulesNotifier, PrayerRules>((ref) => PrayerRulesNotifier());

class PrayerRulesNotifier extends StateNotifier<PrayerRules> {
  PrayerRulesNotifier() : super(PrayerRules.saved());

  void setSchool(AsrSchool school) => _set(PrayerRules(school: school, method: state.method));
  void setMethod(TimesMethod method) => _set(PrayerRules(school: state.school, method: method));

  // Saved before anyone is told, because PrayerSchedule reads the saved choice.
  void _set(PrayerRules next) {
    Hive.box('settings').putAll({PrayerRules.schoolKey: next.school.name, PrayerRules.methodKey: next.method.name});
    state = next;
  }
}
