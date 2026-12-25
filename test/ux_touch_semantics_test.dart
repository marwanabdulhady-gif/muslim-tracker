import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';

/// UX/a11y guards (ui-ux-pro-max ux domain: 48dp Android touch targets):
/// the date chip and the cards/full toggle on Today were ~24-28dp with no
/// semantics. Pin the fix in source, like fatigue_placement_test does.
void main() {
  final hero = File('lib/widgets/dashboard/hero_header.dart').readAsStringSync();
  final dashboard = File('lib/screens/dashboard_screen.dart').readAsStringSync();

  test('date button: 48dp target and a spoken label', () {
    expect(hero, contains('BoxConstraints(minWidth: 48, minHeight: 48)'));
    expect(hero, contains("label: AppLocalizations.of(context).get('pickDate')"));
    expect(AppLocalizations(const Locale('en')).get('pickDate'), isNot('pickDate'));
    expect(AppLocalizations(const Locale('ar')).get('pickDate'), isNot('pickDate'));
  });

  test('cards/full toggle: 48dp target, button+selected semantics', () {
    expect(dashboard, contains('BoxConstraints(minHeight: 48)'));
    expect(dashboard, contains('selected: sel'));
  });
}
