import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/theme/app_tokens.dart';

/// How small a thing you are allowed to ask somebody to tap.
///
/// The brief for this work makes the standard non-negotiable: design so that
/// somebody with almost no experience of technology can use it. That person is
/// also, very often, somebody whose hands are not steady, who is holding the
/// phone in one hand, and who is wearing reading glasses.
///
/// 48dp is both the Material guidance and the WCAG 2.5.5 target size. It is a
/// named token now rather than a habit, because two things in this app were
/// below it — and one of them was the button that answers «أنا فين؟» on the
/// first run.
///
/// ## Why this test is shaped the way it is
///
/// The first version of this check was a scanner with a fifteen-line lookahead,
/// and it produced **six hits of which four were false**. A `GestureDetector`
/// wrapping a whole card's contents is a large target even though nothing in
/// the next fifteen lines says so. `TapScale` is a primitive that takes its
/// size from its child.
///
/// A guard that cries wolf is worse than no guard — this repo has learned that
/// four times now — so this test does not try to be clever about arbitrary
/// widget trees. It checks the two things that can be checked honestly: that
/// the floor exists and is the right number, and that the specific sites that
/// were below it have not gone back.
void main() {
  final lib = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')).toList();
  String read(String path) => File(path).readAsStringSync();

  group('the floor is a number, not a habit', () {
    test('it is 48, which is both Material and WCAG', () {
      expect(AppSpace.touch, 48);
      expect(AppSpace.touchCompact, 44);
      expect(AppSpace.touchCompact, lessThanOrEqualTo(AppSpace.touch));
      expect(AppSpace.touch, greaterThanOrEqualTo(AppSpace.touchCompact));
    });

    test('and it is written down where the other measurements are', () {
      expect(read('lib/theme/app_tokens.dart'), contains('static const double touch = 48;'));
    });
  });

  group('the two that were below it', () {
    test('the GPS button is a full target now', () {
      // Was Padding(all: 8) around an 18dp icon: 34dp across. This is the
      // button that answers «أنا فين؟» on the first run.
      final s = read('lib/widgets/ui/city_map.dart');
      expect(s, contains('AppSpace.touch'), reason: 'the GPS button must be a full 48dp target');
      expect(s, isNot(contains('padding: const EdgeInsets.all(8),\n            child: Doodle(Icons.my_location')),
          reason: 'the 34dp version must not come back');
    });

    test('the category emoji in the bank list is a target, not just a picture', () {
      // Was a bare 26pt Text in a GestureDetector. The emoji is the same size;
      // what changed is the area that answers a thumb.
      final s = read('lib/widgets/money/money_widgets.dart');
      expect(s, contains('AppSpace.touchCompact'));
      expect(s, contains("label: l10n.get('changeCategory')"),
          reason: 'an icon-only control needs a name, and this one had none');
    });
  });

  group('icon-only controls have a size and a name', () {
    test('every IconButton in the app still carries a tooltip', () {
      // Held here as well as in ui_consistency_test because a control with no
      // name is the same failure as a control you cannot hit.
      var missing = <String>[];
      for (final f in lib) {
        final s = f.readAsStringSync();
        for (final m in RegExp(r'IconButton\s*\(').allMatches(s)) {
          final start = m.start;
          final window = s.substring(start, (start + 400).clamp(0, s.length));
          if (!window.contains('tooltip:')) missing.add('${f.path}@${start}');
        }
      }
      expect(missing, isEmpty, reason: 'IconButton with no tooltip: $missing');
    });
  });

  test('nothing anywhere sets a tap target smaller than the floor by accident', () {
    // A narrow, honest rule: a SizedBox used as the *direct* child of an
    // onTap-bearing widget must not be smaller than 44 on either side. Narrow
    // on purpose — a broad version of this flagged four innocent widgets.
    final offenders = <String>[];
    for (final f in lib) {
      final s = f.readAsStringSync();
      for (final m in RegExp(r'SizedBox\.square\(\s*dimension:\s*(\d+(?:\.\d+)?)').allMatches(s)) {
        final size = double.parse(m.group(1)!);
        final window = s.substring((m.start - 200).clamp(0, s.length), m.start);
        final isTappable = window.contains('onTap:') || window.contains('InkWell(') || window.contains('GestureDetector(');
        if (isTappable && size < 44) offenders.add('${f.path}: ${size}dp');
      }
    }
    expect(offenders, isEmpty, reason: 'tap targets below 44dp: $offenders');
  });
}
