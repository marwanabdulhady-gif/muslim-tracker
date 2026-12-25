import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/hide_numbers_provider.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/settings/hide_numbers_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/test_helper.dart';

/// Roadmap 26: hide-numbers toggle — off by default, digits only.
void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    HttpOverrides.global = TestHttpOverrides();
    SharedPreferences.setMockInitialValues({});
    await initializeDateFormatting();
    await openTestBoxes();
  });
  setUp(() async => Hive.box('settings').clear());

  test('off by default, persists when chosen', () {
    expect(readHideNumbers(), isFalse);
    HideNumbersNotifier().set(true);
    expect(readHideNumbers(), isTrue);
    expect(HideNumbersNotifier().state, isTrue);
  });

  testWidgets('card toggle flips the provider', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AppThemes.getTheme(UserRole.adultFemale, lang: 'en'),
        locale: const Locale('en'),
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: const [Locale('en'), Locale('ar')],
        home: const Scaffold(body: HideNumbersCard()),
      ),
    ));
    await tester.pump();
    expect(container.read(hideNumbersProvider), isFalse);
    await tester.tap(find.byType(Switch));
    await tester.pump();
    expect(container.read(hideNumbersProvider), isTrue);
    expect(find.textContaining('only the digits step aside'), findsOneWidget);
  });

  test('ar+en labels exist', () {
    for (final k in ['hideNumbersTitle', 'hideNumbersSub', 'hideNumbersSwitch', 'hideNumbersNote']) {
      expect(AppLocalizations(const Locale('en')).get(k), isNot(k), reason: 'en $k');
      expect(AppLocalizations(const Locale('ar')).get(k), isNot(k), reason: 'ar $k');
    }
  });
}
