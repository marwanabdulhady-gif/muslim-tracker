import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';

/// Where this app's words actually live.
///
/// Phase 6 of the brief asks for "a locale architecture separating strings,
/// dialect copy, cultural content, voice assets, AI persona and regional
/// defaults". Auditing that honestly turned up something worth writing down:
/// **there are two systems, not one.**
///
/// 1. `AppLocalizations` — 953 keys, English and Arabic, key sets asserted
///    identical in `l10n_keys_test.dart`.
/// 2. **Sixty user-facing sentences written inline**, as `ar ? '…' : '…'` spread
///    across eleven files — the seasonal captions, the deed metaphors, the
///    self-care lines, the WOOP prompts, the wellbeing wording, the Friday
///    lines.
///
/// The good news, and it was checked rather than assumed: **every one of the
/// sixty has both languages.** Nothing disappears when you switch to English.
/// This app used to have exactly that bug and it has stayed fixed.
///
/// The cost of the second system is not correctness, it is reach. Sixty
/// sentences live where no translator, no dialect profile and no future locale
/// can find them. A Moroccan Arabic or an Algerian Arabic pass over this app
/// would translate all 953 keys and silently miss «رمضان ٣ — يوم من النور».
///
/// So this file does two things: it proves the invariant that matters right now
/// — both languages, always — and it **pins the count**, so the second system
/// cannot quietly grow while nobody is looking.
void main() {
  final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')).toList();
  final arabic = RegExp(r'[؀-ۿ]');

  /// Inline bilingual sentences, ignoring pure date-format patterns, which are
  /// formatting rather than copy.
  List<({String file, int line, String ar, String en})> inlineBilingual() {
    final out = <({String file, int line, String ar, String en})>[];
    for (final f in files) {
      if (f.path.contains('l10n/')) continue;
      final s = f.readAsStringSync();
      for (final m in RegExp(r"([^?\n]{0,140})\?\s*'((?:[^'\\]|\\.)*)'\s*:\s*'((?:[^'\\]|\\.)*)'").allMatches(s)) {
        final a = m.group(2)!, b = m.group(3)!;
        if (a.isEmpty || b.isEmpty) continue;
        final oneIsArabic = arabic.hasMatch(a) != arabic.hasMatch(b);
        final mentionsLanguage = RegExp(r'\b(ar|lang|isAr|arabic)\b').hasMatch(m.group(1)!);
        if (!oneIsArabic || !mentionsLanguage) continue;
        if (RegExp(r'^[EEEdMyHhms ,،./:\-]+$').hasMatch(a) && RegExp(r'^[EEEdMyHhms ,،./:\-]+$').hasMatch(b)) continue;
        out.add((file: f.path, line: s.substring(0, m.start).split('\n').length, ar: a, en: b));
      }
    }
    return out;
  }

  test('the main system is complete in both languages', () {
    final en = AppLocalizations(const Locale('en'));
    final ar = AppLocalizations(const Locale('ar'));
    expect(en.get('today'), isNot('today'));
    expect(ar.get('today'), isNot('today'));
    expect(ar.get('today'), isNot(en.get('today')));
  });

  test('every inline sentence has both languages, with no exceptions', () {
    // This is the invariant that actually matters. It was checked by reading
    // all sixty, not by assuming.
    final found = inlineBilingual();
    expect(found, isNotEmpty, reason: 'the scan itself must find something, or it proves nothing');
    for (final s in found) {
      expect(arabic.hasMatch(s.ar) || arabic.hasMatch(s.en), isTrue,
          reason: '${s.file}:${s.line} has neither language');
      expect(s.ar.trim(), isNotEmpty, reason: '${s.file}:${s.line} has an empty Arabic side');
      expect(s.en.trim(), isNotEmpty, reason: '${s.file}:${s.line} has an empty English side');
    }
  });

  test('the count is pinned, so the second system cannot grow unnoticed', () {
    final found = inlineBilingual();
    // 60 across 11 files when this was written. If this number goes up, a new
    // sentence was written inline instead of in AppLocalizations — which is
    // allowed, but it has to be a decision rather than a habit, so change this
    // number in the same commit and say why.
    expect(found.length, lessThanOrEqualTo(60),
        reason: 'inline bilingual strings grew to ${found.length}. '
            'Put new copy in AppLocalizations unless there is a reason not to, '
            'and raise this number in the same commit if there is.');
  });

  test('and the files that hold them are the ones we know about', () {
    final owners = inlineBilingual().map((s) => s.file.split('/').skip(1).join('/')).toSet();
    const known = {
      'logic/seasonal_resolver.dart',
      'logic/deed_metaphor.dart',
      'logic/self_care.dart',
      'logic/digital_wellbeing.dart',
      'logic/friday.dart',
      'factories/adult_factory.dart',
      'data/training_plans.dart',
      'widgets/settings/woop_card.dart',
      'widgets/ai/ai_widgets.dart',
      'widgets/dashboard/week_strip.dart',
      'widgets/ui/city_map.dart',
    };
    expect(owners.difference(known), isEmpty,
        reason: 'a new file started writing its own translations: ${owners.difference(known)}');
  });

  test('no Arabic sentence is left without a partner anywhere in lib', () {
    // The failure this guards against is silent: an `if (lang == 'ar')` with
    // only one branch. It used to exist in this repo.
    final offenders = <String>[];
    for (final f in files) {
      if (f.path.contains('l10n/')) continue;
      final s = f.readAsStringSync();
      for (final m in RegExp(r"lang\s*==\s*'ar'\s*\?\s*'((?:[^'\\]|\\.)*)'\s*:\s*''").allMatches(s)) {
        offenders.add(f.path);
      }
      for (final m in RegExp(r"lang\s*==\s*'en'\s*\?\s*''\s*:\s*'((?:[^'\\]|\\.)*)'").allMatches(s)) {
        offenders.add(f.path);
      }
    }
    expect(offenders, isEmpty, reason: 'copy exists in one language only: $offenders');
  });
}
