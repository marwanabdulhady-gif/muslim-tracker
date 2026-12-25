import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The one placement rule the brief states outright:
///
/// > Implement a visible Fatigue / Excuse Mode. … **This must be accessible from
/// > the home screen. Do not hide it inside settings.**
///
/// A rule like that is exactly the kind of thing that erodes — somebody tidies
/// the dashboard six months from now, moves the row into Settings because it
/// looks calmer there, and nobody notices that a written requirement has been
/// broken. So it is asserted against the real files on disk.
void main() {
  late final String dashboard;
  late final String settings;
  late final String card;

  setUpAll(() {
    for (final path in [
      'lib/screens/dashboard_screen.dart',
      'lib/screens/settings_screen.dart',
      'lib/widgets/dashboard/fatigue_card.dart',
    ]) {
      expect(File(path).existsSync(), isTrue, reason: '$path must exist');
    }
    dashboard = File('lib/screens/dashboard_screen.dart').readAsStringSync();
    settings = File('lib/screens/settings_screen.dart').readAsStringSync();
    card = File('lib/widgets/dashboard/fatigue_card.dart').readAsStringSync();
  });

  group('the excuse button is on the home screen', () {
    test('the dashboard actually builds it', () {
      expect(dashboard, contains('FatigueCard()'));
    });

    test('and it comes before the period switch, so it is in the first screenful', () {
      final header = dashboard.indexOf('const HeroHeader()');
      final fatigue = dashboard.indexOf('const FatigueCard()');
      final period = dashboard.indexOf('const PeriodSwitch()');
      expect(header, greaterThan(-1));
      expect(fatigue, greaterThan(header), reason: 'it sits under the header');
      expect(fatigue, lessThan(period), reason: 'and above everything else');
    });

    test('it is inside the adult guard, because a child is never given an excuse', () {
      // A child has no habits to be excused from, and offering one would teach
      // that worship is optional. The condition is asserted so it stays.
      expect(dashboard, contains('if (adult) const FatigueCard()'));
    });
  });

  group('and it is not hidden inside settings', () {
    test('settings does not build the fatigue card', () {
      expect(settings.contains('FatigueCard'), isFalse,
          reason: 'the brief says in as many words: do not hide it inside settings');
    });

    test('settings does not import it either', () {
      expect(settings.contains('fatigue_card.dart'), isFalse);
    });
  });

  group('the card itself keeps its promises', () {
    test('it is a real tap target, not a bare gesture', () {
      // The Grandma Test requires 48dp. `AppSpace.touch` is that token.
      expect(card, contains('AppSpace.touch'));
      expect(card, contains('TapScale'));
    });

    test('it can always be ended from where it was started', () {
      // A mode with no visible exit is a trap, however kindly it was meant.
      expect(card, contains('fatigueEndNow'));
      expect(card, contains('.stop()'));
    });

    test('it asks rather than diagnoses', () {
      // "Today is hard" is a question she answers. The app never decides it for
      // her, so no inference may appear here.
      expect(card, contains('fatigueAsk'));
      for (final forbidden in ['infer', 'predict', 'detect', 'diagnos']) {
        expect(card.toLowerCase().contains(forbidden), isFalse,
            reason: 'the app must not work out that she is struggling');
      }
    });

    test('it never sends anything anywhere', () {
      for (final forbidden in ['http', 'supabase', 'Supabase', 'api', 'Analytics']) {
        expect(card.contains(forbidden), isFalse, reason: 'a hard day is nobody else\u2019s business');
      }
    });
  });

  group('the optional zones really do step back', () {
    test('the dashboard filters its sections through the plan', () {
      expect(dashboard, contains('zoneVisible(d.id, fatigue)'));
    });

    test('and only when the mode is actually on', () {
      // Otherwise a person who never pressed the button would lose sections.
      expect(dashboard, contains('fatigue.active'));
    });
  });
}
