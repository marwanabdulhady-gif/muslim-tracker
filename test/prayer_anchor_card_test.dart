import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

import 'package:muslim_leader/l10n/app_localizations.dart';
import 'package:muslim_leader/models/user_role.dart';
import 'package:muslim_leader/providers/prayer_anchor_provider.dart';
import 'package:muslim_leader/services/cloud_backup.dart';
import 'package:muslim_leader/theme/app_themes.dart';
import 'package:muslim_leader/widgets/dashboard/prayer_anchor_card.dart';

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
            body: SingleChildScrollView(child: PrayerAnchorCard()),
          ),
        ),
      );

  test('the routine preference stays out of cloud backup', () {
    expect(CloudBackup.isBackedUp(prayerAnchorRoutinesKey), isFalse);
  });

  test('the saved routine map rejects unknown prayers and ids', () {
    final notifier = PrayerAnchorNotifier();
    expect(notifier.state['fajr'], 'intention');
    notifier.selectRoutine('fajr', 'quran');
    expect(notifier.state['fajr'], 'quran');
    notifier.selectRoutine('fajr', 'invented');
    notifier.selectRoutine('invented', 'quran');
    expect(notifier.state['fajr'], 'quran');
    expect(notifier.state.containsKey('invented'), isFalse);
    final saved = Hive.box('settings').get(prayerAnchorRoutinesKey) as Map;
    expect(saved['fajr'], 'quran');
    notifier.dispose();
  });

  test('a corrupt saved map falls back without hiding valid choices', () async {
    await Hive.box('settings').put(prayerAnchorRoutinesKey, <String, String>{
      'fajr': 'invented',
      'asr': 'family',
      'unknown': 'quran',
    });
    final notifier = PrayerAnchorNotifier();
    expect(notifier.state['fajr'], 'intention');
    expect(notifier.state['asr'], 'family');
    expect(notifier.state.containsKey('unknown'), isFalse);
    notifier.dispose();
  });

  testWidgets('a prayer routine can be chosen and persists locally', (tester) async {
    await tester.pumpWidget(host());
    await tester.pump();
    expect(find.text('Small steps for every prayer'), findsOneWidget);

    await tester.tap(find.text('Fajr'));
    await tester.pumpAndSettle();
    expect(find.text('Quran'), findsOneWidget);
    await tester.tap(find.text('Quran'));
    await tester.pump();

    expect(find.text('Read a few verses before prayer if it is easy.'), findsOneWidget);
    final saved = Hive.box('settings').get(prayerAnchorRoutinesKey) as Map;
    expect(saved['fajr'], 'quran');
  });

  testWidgets('the same choices are available in Arabic', (tester) async {
    await tester.pumpWidget(host(lang: 'ar'));
    await tester.pump();
    expect(find.text('خطوات صغيرة مع كل صلاة'), findsOneWidget);
    await tester.tap(find.text('الفجر'));
    await tester.pumpAndSettle();
    expect(find.text('قرآن'), findsOneWidget);
  });
}
