import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/recovery_provider.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/recovery/recovery_sheet.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await openTestBoxes();
  });

  setUp(() async {
    await Hive.box('settings').clear();
  });

  tearDownAll(() async {
    await Hive.close();
  });

  Widget host({String lang = 'en'}) => ProviderScope(
        child: MaterialApp(
          theme: AppThemes.getTheme(UserRole.adultFemale, lang: lang),
          locale: Locale(lang),
          localizationsDelegates: const [
            AppLocalizations.delegate,
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          supportedLocales: const [Locale('en'), Locale('ar')],
          home: const Scaffold(
            body: SingleChildScrollView(child: RecoverySheet()),
          ),
        ),
      );

  Future<void> tap(WidgetTester tester, String text) async {
    final finder = find.text(text);
    expect(finder, findsOneWidget, reason: 'expected one visible “$text”');
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pump();
  }

  test('recovery storage is excluded from cloud backup', () {
    // This is an architectural guarantee, not a hope: the local private log is
    // absent from the explicit settings allowlist used by CloudBackup.
    expect(CloudBackup.isBackedUp(recoveryStorageKey), isFalse);
  });

  testWidgets('the three steps finish with one private local event', (tester) async {
    await tester.pumpWidget(host());
    await tester.pump();

    await tap(tester, "I'm ready");
    expect(find.text('What made it harder this time?'), findsOneWidget);

    await tap(tester, 'Tired');
    await tap(tester, "I'm ready");
    expect(find.text('One small next step'), findsOneWidget);
    expect(find.text('Take a short rest, then choose the smallest step.'), findsOneWidget);

    await tap(tester, 'I’ll take this step');
    expect(find.text('A small step is enough for now.'), findsOneWidget);

    final raw = Hive.box('settings').get(recoveryStorageKey);
    expect(raw, isA<Map>());
    final saved = Map<String, dynamic>.from(raw as Map);
    expect(saved['private'], isTrue);
    final events = saved['events'] as List;
    expect(events, hasLength(1));
    final event = Map<String, dynamic>.from(events.single as Map);
    expect(event['private'], isTrue);
    expect(event['actionKey'], 'recoveryActionRest');
    expect(event.containsKey('note'), isFalse);
    expect(event.containsKey('reflection'), isFalse);
  });

  testWidgets('a person can go back and choose a different step', (tester) async {
    await tester.pumpWidget(host(lang: 'ar'));
    await tester.pump();

    await tap(tester, 'كمّلي');
    await tap(tester, 'تعب');
    await tap(tester, 'كمّلي');
    expect(find.text('خطوة صغيرة واحدة'), findsOneWidget);

    await tap(tester, 'مش دي الخطوة');
    expect(find.text('إيه اللي صعّب الموضوع المرة دي؟'), findsOneWidget);
    // The chosen cause remains available for correction, not as a verdict.
    expect(find.text('تعب'), findsWidgets);
  });

  testWidgets('the private history opens from the recovery flow', (tester) async {
    await tester.pumpWidget(host());
    await tester.pump();

    await tap(tester, 'View private history');
    await tester.pumpAndSettle();

    expect(find.text('Private recovery history'), findsOneWidget);
    expect(find.text('No recovery steps saved yet.'), findsOneWidget);
  });
}
