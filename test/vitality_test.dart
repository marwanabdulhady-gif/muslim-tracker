import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/logic/vitality.dart';
import 'package:muslim_leader/providers/vitality_provider.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/vitality_card.dart';
import 'package:muslim_leader/widgets/ui/inputs.dart';
import 'package:muslim_leader/widgets/ui/motion.dart';

import 'helpers/test_helper.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async => null);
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
            body: SingleChildScrollView(child: VitalityCard()),
          ),
        ),
      );

  test('the first version never claims an OS health value', () {
    expect(vitalitySuggestion(VitalityDay.unavailable).available, isFalse);
    expect(vitalitySuggestion(const VitalityDay()).activity, VitalityActivity.walking);
    expect(CloudBackup.isBackedUp('vitalityDay'), isFalse);
  });

  test('fasting and short known sleep offer a smaller optional step', () {
    final fasting = vitalitySuggestion(const VitalityDay(fasting: true));
    final shortSleep = vitalitySuggestion(const VitalityDay(sleepMinutes: 300));
    expect(fasting.activity, VitalityActivity.stretching);
    expect(fasting.minutes, 3);
    expect(shortSleep.activity, VitalityActivity.stretching);
    expect(vitalityStrengthSuggestion.activity, VitalityActivity.strength);
    expect(vitalityStrengthSuggestion.minutes, 20);
  });

  test('corrupt or negative saved values are not trusted', () {
    expect(VitalityDay.fromMap({'steps': -1, 'sleepMinutes': 0, 'exerciseMinutes': 0, 'fasting': false, 'source': 'manual'}), isNull);
    expect(VitalityDay.fromMap({'steps': 10, 'sleepMinutes': 0, 'exerciseMinutes': 0, 'fasting': false}), isNull);
    expect(VitalityDay.fromMap({'steps': 10, 'sleepMinutes': 0, 'exerciseMinutes': 0, 'fasting': false, 'source': 'health'}), isNull);
  });

  test('manual values and clearing stay in the local settings box', () async {
    final controller = VitalityController(Hive.box('settings'));
    await controller.saveManual(steps: 1200, sleepMinutes: 420, exerciseMinutes: 20, fasting: false);
    expect(controller.state.steps, 1200);
    expect(Hive.box('settings').get('vitalityDay'), isA<Map>());
    await controller.clear();
    expect(controller.state.source, VitalityInputSource.unavailable);
    expect(Hive.box('settings').containsKey('vitalityDay'), isFalse);
    controller.dispose();
  });

  testWidgets('the dashboard explains that values are manual', (tester) async {
    await tester.pumpWidget(host());
    await tester.pump();
    expect(find.text('A calm view of your energy'), findsOneWidget);
    expect(find.text('Add values manually'), findsOneWidget);
    expect(find.text('No values yet'), findsNothing);
  });

  testWidgets('manual entry saves one value and returns to the dashboard', (tester) async {
    await tester.pumpWidget(host());
    await tester.pump();
    await tester.tap(find.text('Add values manually'));
    await tester.pumpAndSettle();
    expect(find.text('Your body, in your own words'), findsOneWidget);

    // The +1 button by its label — the stepper now also carries +500/+1000
    // quick-add chips, so position no longer identifies it.
    final add = find.descendant(
      of: find.byType(NumberStepper).first,
      matching: find.bySemanticsLabel('Increase'),
    );
    await tester.tap(add);
    await tester.pump();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final saved = Hive.box('settings').get('vitalityDay') as Map;
    expect(saved['steps'], 1);
    expect(saved['source'], 'manual');
  });

  testWidgets('a saved suggestion is shown in Arabic without a health-score claim', (tester) async {
    await Hive.box('settings').put('vitalityDay', const VitalityDay(
      steps: 800,
      sleepMinutes: 300,
      exerciseMinutes: 10,
      fasting: false,
    ).toMap());
    await tester.pumpWidget(host(lang: 'ar'));
    await tester.pump();
    expect(find.text('لمحة هادئة عن طاقتك'), findsOneWidget);
    expect(find.text('إطالة خفيفة'), findsOneWidget);
    expect(find.text('3 دقايق إطالة لطيفة كفاية للنهارده.'), findsOneWidget);
  });
}
