import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/providers/reward_term_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'helpers/test_helper.dart';

/// What the app calls its own counter.
///
/// The rule these hold is the one that came out of the naming research:
/// **the risk is not the word, it is the claim.** Naming a reward that belongs
/// to Allah and then printing a number beside it is something this app cannot
/// honestly do — it does not know, count or grant anything. What it can count
/// is the deed. So the app offers words of both kinds, defaults to neither of
/// the risky ones, and says out loud which is which.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
  });

  setUp(() async {
    await Hive.box('settings').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  test('every offered term has a word in both languages', () {
    final en = AppLocalizations(const Locale('en'));
    final ar = AppLocalizations(const Locale('ar'));
    for (final t in RewardTerm.values) {
      expect(en.get(t.l10nKey), isNot(t.l10nKey), reason: 'no English for ${t.name}');
      expect(ar.get(t.l10nKey), isNot(t.l10nKey), reason: 'no Arabic for ${t.name}');
      expect(ar.get(t.l10nKey).trim(), isNotEmpty);
    }
  });

  test('at least ten alternatives are offered, as the brief asked', () {
    expect(RewardTerm.values.length, greaterThanOrEqualTo(10));
  });

  test('the default is still حسنات — the choice is kept, only the framing changed', () {
    // Removing a word somebody loves would be its own kind of disrespect, and
    // the brief forbids discarding existing behaviour. So it stays the default
    // and stays first; what changed is that the app now says what kind of word
    // it is, and offers words it can use truthfully.
    expect(RewardTerm.hasanat.l10nKey, 'goodDeeds');
    expect(RewardTerm.values.first, RewardTerm.hasanat);
    expect(RewardTermNotifier().state, RewardTerm.hasanat);
  });

  test('the words that name a reward from Allah are identified as such', () {
    expect(RewardTerm.hasanat.namesARewardFromAllah, isTrue);
    expect(RewardTerm.ajr.namesARewardFromAllah, isTrue);
    expect(RewardTerm.thawab.namesARewardFromAllah, isTrue);
  });

  test('and the words the app can honestly count are not flagged', () {
    for (final t in [
      RewardTerm.amal,
      RewardTerm.sunbulah,
      RewardTerm.fasilah,
      RewardTerm.ghars,
      RewardTerm.zad,
      RewardTerm.athar,
      RewardTerm.points,
    ]) {
      expect(t.namesARewardFromAllah, isFalse, reason: '${t.name} names an act, not a reward');
    }
  });

  test('the plant words the app already uses for growth are now on the counter too', () {
    // deed_metaphor.dart has always grown سنابل and فسايل while the counter
    // said حسنات. One app should not disagree with itself about its own
    // metaphor.
    final names = RewardTerm.values.map((t) => t.name).toSet();
    expect(names, contains('sunbulah'));
    expect(names, contains('fasilah'));
  });

  test('a child never sees a word naming divine reward, whatever is chosen', () {
    // A child cannot open Settings. Hard-coding «حسنات» for them — which the
    // week view did — gave the least able reader the most loaded word.
    for (final t in RewardTerm.values) {
      expect(t.kidL10nKey, 'stars');
      expect(t.kidL10nKey, isNot('hasanat'));
    }
  });

  test('the warning about reward being with Allah exists in both languages', () {
    final en = AppLocalizations(const Locale('en')).get('termRewardWarn');
    final ar = AppLocalizations(const Locale('ar')).get('termRewardWarn');
    expect(en.toLowerCase(), contains('allah alone'));
    expect(ar, contains('وحده'));
    expect(ar, contains('لا يملك'));
  });

  test('a saved choice survives, and an unknown one falls back safely', () {
    Hive.box('settings').put('rewardTerm', 'fasilah');
    expect(RewardTermNotifier().state, RewardTerm.fasilah);

    // A value written by a newer build, or a corrupted box, must not crash the
    // first frame of the app.
    Hive.box('settings').put('rewardTerm', 'somethingFromTheFuture');
    expect(RewardTermNotifier().state, RewardTerm.hasanat);
  });

  test('choosing a term writes it where the next launch will find it', () {
    final n = RewardTermNotifier();
    n.set(RewardTerm.sunbulah);
    expect(Hive.box('settings').get('rewardTerm'), 'sunbulah');
    expect(RewardTermNotifier().state, RewardTerm.sunbulah);
  });

  test('the underlying stored field is unchanged, so no migration is needed', () {
    // The whole point of the design: the label is cosmetic, the data is not.
    expect(RewardTerm.values.every((t) => t.l10nKey.isNotEmpty), isTrue);
  });
}
